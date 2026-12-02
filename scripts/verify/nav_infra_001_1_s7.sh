#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

body_file=$(mktemp /tmp/opencode/nav_infra_001_1_s7.XXXXXX.json)
trap 'docker rm -f mars-rover-local >/dev/null 2>&1 || true; rm -f "$body_file"' EXIT

docker rmi mars-rover >/dev/null 2>&1 || true
docker build -t mars-rover .

cmd=$(docker image inspect mars-rover --format '{{.Config.Cmd}}')

docker run --rm -d --name mars-rover-local -p 127.0.0.1:8000:8000 mars-rover >/dev/null

curl --silent --show-error --retry 20 --retry-delay 1 --retry-all-errors \
  --output /dev/null --write-out '%{http_code}' \
  http://127.0.0.1:8000/openapi.json >/dev/null

body='{"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 5, "height": 5, "obstacles": []}, "commands": "FFRFF"}'
expected='{"position":{"x":2,"y":2},"heading":"E","blocked":[]}'

status=$(curl --silent --show-error --retry 20 --retry-delay 1 --retry-all-errors \
  --output "$body_file" --write-out '%{http_code}' \
  -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  -d "$body")

running=$(docker inspect --format '{{.State.Running}}' mars-rover-local)

python3 - "$cmd" "$status" "$body_file" "$running" "$expected" <<'PY'
import json
import sys

cmd, status, body_file, running, expected = sys.argv[1:6]
with open(body_file) as stream:
    actual = json.load(stream)

assert "uvicorn" in cmd, cmd
assert "pytest" not in cmd, cmd
assert status == "200", status
assert actual == json.loads(expected), actual
assert running == "true", running
print("NAV-INFRA-001.1-S7 OK")
PY
