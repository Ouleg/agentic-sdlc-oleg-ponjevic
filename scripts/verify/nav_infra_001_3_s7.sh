#!/usr/bin/env bash
# Verifies NAV-INFRA-001.3-S7: test and runtime images are distinct.
set -euo pipefail

cd "$(dirname "$0")/../.."

docker build --target test -t mars-rover-tests .
docker build -t mars-rover .

test_cmd=$(docker image inspect mars-rover-tests --format '{{.Config.Cmd}}')
runtime_cmd=$(docker image inspect mars-rover --format '{{.Config.Cmd}}')

output_file=$(mktemp /tmp/opencode/nav_infra_001_3_s7.XXXXXX.txt)
run_status=0
docker run --rm mars-rover-tests >"$output_file" 2>&1 || run_status=$?

python3 - "$test_cmd" "$runtime_cmd" "$run_status" "$output_file" <<'PY'
import re
import sys

test_cmd, runtime_cmd, run_status, output_file = sys.argv[1:5]
with open(output_file) as stream:
    output = stream.read()

assert "pytest" in test_cmd, f"test image CMD should contain pytest: {test_cmd}"
assert "uvicorn" not in test_cmd, f"test image CMD should not contain uvicorn: {test_cmd}"
assert "uvicorn" in runtime_cmd, f"runtime image CMD should contain uvicorn: {runtime_cmd}"
assert "pytest" not in runtime_cmd, f"runtime image CMD should not contain pytest: {runtime_cmd}"
assert run_status == "0", f"test run exited {run_status}; output:\n{output}"
collected = re.search(r"collected (\d+) items", output)
assert collected and int(collected.group(1)) >= 1, output
passed = re.search(r"(\d+) passed", output)
assert passed and int(passed.group(1)) >= 1, output
print("NAV-INFRA-001.3-S7 OK")
PY
