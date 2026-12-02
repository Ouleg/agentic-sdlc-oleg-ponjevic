#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

output_file=$(mktemp /tmp/opencode/ops_infra_003_2_s3.XXXXXX.txt)
trap 'rm -f "$output_file"' EXIT

# The run history must surface a dedicated, named contract-check step.
python3 - <<'PY'
from pathlib import Path

workflow = Path(".github/workflows/ci.yml").read_text()

assert "name: contract-check" in workflow, (
    "workflow must define a step named contract-check"
)
assert "tests/unit/adapters/test_contract.py" in workflow, (
    "the contract-check step must run the contract test"
)

check_index = workflow.index("name: contract-check")
full_index = workflow.index("name: Run tests in container")
assert check_index < full_index, (
    "contract-check must run before the full test stage so later stages are skipped"
)

# Publication is gated: a main-only job that needs the checks, and the checks
# job itself never pushes.
assert "github.event_name == 'push' && github.ref == 'refs/heads/main'" in workflow, (
    "publication must run only for a push to main"
)
assert "needs: build-and-test" in workflow, (
    "publication must wait for the checks and tests job"
)
build_and_test_job = workflow.split("publish:", 1)[0]
assert "docker push" not in build_and_test_job, (
    "the checks and tests job must never push an image"
)

print("workflow contract-check OK")
PY

# The contract test itself must run green inside the test target.
docker build --target test -t mars-rover-tests .

run_status=0
docker run --rm mars-rover-tests pytest tests/unit/adapters/test_contract.py -q \
  >"$output_file" 2>&1 || run_status=$?

python3 - "$run_status" "$output_file" <<'PY'
import sys

run_status, output_file = sys.argv[1:3]
with open(output_file) as stream:
    output = stream.read()

assert run_status == "0", (run_status, output)
assert " passed" in output, output
assert "failed" not in output, output
print("OPS-INFRA-003.2-S3 OK")
PY
