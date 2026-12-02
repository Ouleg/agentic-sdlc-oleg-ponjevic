#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

output_file=$(mktemp /tmp/opencode/nav_infra_001_3_s5.XXXXXX.txt)
trap 'rm -f "$output_file"' EXIT

docker build --target test -t mars-rover-tests .

cmd=$(docker image inspect mars-rover-tests --format '{{.Config.Cmd}}')
run_status=0
docker run --rm mars-rover-tests >"$output_file" 2>&1 || run_status=$?

python3 - "$cmd" "$run_status" "$output_file" <<'PY'
import re
import sys

cmd, run_status, output_file = sys.argv[1:4]
with open(output_file) as stream:
    output = stream.read()

assert "pytest" in cmd, cmd
assert "uvicorn" not in cmd, cmd

assert run_status == "0", run_status
collected = re.search(r"collected (\d+) items", output)
assert collected and int(collected.group(1)) >= 1, output
passed = re.search(r"(\d+) passed", output)
assert passed and int(passed.group(1)) == int(collected.group(1)), output
assert "FAILED" not in output, output
assert "ERROR" not in output, output
assert "ModuleNotFoundError" not in output, output
assert "Uvicorn running on" not in output, output
print("NAV-INFRA-001.3-S5 OK")
PY
