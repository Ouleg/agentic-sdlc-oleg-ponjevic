#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

output_file=$(mktemp /tmp/opencode/ops_infra_003_1_s4.XXXXXX.txt)
runtime_image=mars-rover-s4
cleanup() {
  docker rmi "$runtime_image" >/dev/null 2>&1 || true
  rm -f "$output_file"
}
trap cleanup EXIT

# The explicit test target builds, runs and reports a green suite.
docker build --target test -t mars-rover-tests .
test_cmd=$(docker image inspect mars-rover-tests --format '{{.Config.Cmd}}')
run_status=0
docker run --rm mars-rover-tests >"$output_file" 2>&1 || run_status=$?

# The default (last) stage is the runtime image, started with uvicorn.
docker build -t "$runtime_image" .
runtime_cmd=$(docker image inspect "$runtime_image" --format '{{.Config.Cmd}}')

python3 - "$test_cmd" "$runtime_cmd" "$run_status" "$output_file" <<'PY'
import re
import sys
from pathlib import Path

test_cmd, runtime_cmd, run_status, output_file = sys.argv[1:5]
with open(output_file) as stream:
    output = stream.read()

# The test target runs pytest; the default target runs uvicorn.
assert "pytest" in test_cmd, test_cmd
assert "uvicorn" not in test_cmd, test_cmd
assert "uvicorn" in runtime_cmd, runtime_cmd
assert "pytest" not in runtime_cmd, runtime_cmd

# The test run is green: every collected test passed, nothing failed.
assert run_status == "0", run_status
collected = re.search(r"collected (\d+) items", output)
assert collected and int(collected.group(1)) >= 1, output
passed = re.search(r"(\d+) passed", output)
assert passed and int(passed.group(1)) == int(collected.group(1)), output
assert "FAILED" not in output, output
assert "ERROR" not in output, output

# The pipeline never invokes a cloud command.
workflow = Path(".github/workflows/ci.yml").read_text().lower()
for forbidden in ("aws", "sam", "cloudformation"):
    assert not re.search(rf"\b{forbidden}\b", workflow), forbidden

print("OPS-INFRA-003.1-S4 OK")
PY
