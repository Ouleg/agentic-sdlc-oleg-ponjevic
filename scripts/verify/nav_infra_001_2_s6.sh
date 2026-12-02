#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

output_file=$(mktemp /tmp/opencode/nav_infra_001_2_s6.XXXXXX.txt)
cleanup() {
  docker rm -f mars-rover-error >/dev/null 2>&1 || true
  rm -f "$output_file"
}
trap cleanup EXIT

docker build -t mars-rover .

run_status=0
docker run --rm -i --name mars-rover-error mars-rover python - >"$output_file" 2>&1 <<'PY' || run_status=$?
from rover.adapters.logger import LoggerAdapter
from rover.domain.model import Grid, Heading, Position

adapter = LoggerAdapter()


class BoomCommandExecutor:
    def execute(self, request):
        raise RuntimeError("boom")


try:
    BoomCommandExecutor().execute(None)
except RuntimeError:
    adapter.log_unhandled_error(
        request_id="ops-story-002-s6",
        grid=Grid(width=3, height=3),
        start=Position(0, 0),
        heading=Heading.N,
        command_count=1,
        error="boom",
        duration_ms=1.0,
    )
PY

python3 - "$output_file" "$run_status" <<'PY'
import json
import sys

output_file, run_status = sys.argv[1:3]
with open(output_file) as stream:
    output = stream.read()

assert run_status == "0", (run_status, output)
lines = [line for line in output.splitlines() if line.startswith("{")]
assert len(lines) == 1, output
entry = json.loads(lines[0])
assert entry["level"] == "ERROR", entry
assert entry["event"] == "unhandled_error", entry
assert entry["result"] is None, entry
assert "Traceback (most recent call last)" in output, output
assert "RuntimeError: boom" in output, output
print("NAV-INFRA-001.2-S6 OK")
PY
