#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

output_file=$(mktemp /tmp/opencode/nav_infra_001_3_s6.XXXXXX.txt)
trap 'rm -f "$output_file"' EXIT

docker build --target test -t mars-rover-tests .

run_status=0
docker run --rm mars-rover-tests >"$output_file" 2>&1 || run_status=$?

python3 - "$run_status" "$output_file" <<'PY'
import sys

run_status, output_file = sys.argv[1:3]
with open(output_file) as stream:
    output = stream.read()

assert run_status == "0", run_status
for required in (
    "tests/unit/adapters/test_route.py",
    "tests/bdd/test_simulate.py",
):
    assert required in output, required
    assert any(
        required in line and "PASSED" in line for line in output.splitlines()
    ), required
assert "FAILED" not in output, output
assert "ERROR" not in output, output
assert "ModuleNotFoundError" not in output, output
print("NAV-INFRA-001.3-S6 OK")
PY
