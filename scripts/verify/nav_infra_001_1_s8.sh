#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

invalid_file=/tmp/opencode/nav-infra-001-1-s8-invalid.json
valid_file=/tmp/opencode/nav-infra-001-1-s8-valid.json

cleanup() {
  docker rm -f mars-rover-input >/dev/null 2>&1 || true
  rm -f "$invalid_file" "$valid_file"
}
trap cleanup EXIT

docker rmi mars-rover >/dev/null 2>&1 || true

docker build -t mars-rover .
cmd=$(docker image inspect mars-rover --format '{{.Config.Cmd}}')

docker run --rm -d --name mars-rover-input -p 127.0.0.1:8000:8000 mars-rover >/dev/null

invalid_body='{"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 3, "height": 3, "obstacles": []}, "commands": "FFX"}'
valid_body='{"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 5, "height": 5, "obstacles": []}, "commands": "FFRFF"}'
expected='{"position":{"x":2,"y":2},"heading":"E","blocked":[]}'

invalid_status=$(curl --silent --show-error --retry 20 --retry-delay 1 --retry-all-errors \
  --output "$invalid_file" --write-out '%{http_code}' \
  -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  -d "$invalid_body")

valid_status=$(curl --silent --show-error --retry 20 --retry-delay 1 --retry-all-errors \
  --output "$valid_file" --write-out '%{http_code}' \
  -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  -d "$valid_body")

running=$(docker inspect --format '{{.State.Running}}' mars-rover-input)

python3 - "$cmd" "$invalid_status" "$invalid_file" "$valid_status" "$valid_file" "$running" "$expected" <<'PY'
import json
import sys

cmd, invalid_status, invalid_file, valid_status, valid_file, running, expected = sys.argv[1:8]
with open(invalid_file) as stream:
    invalid = json.load(stream)
with open(valid_file) as stream:
    valid = json.load(stream)

assert "uvicorn" in cmd, cmd
assert "pytest" not in cmd, cmd

assert invalid_status == "400", invalid_status
assert set(invalid.keys()) == {"error"}, invalid
assert isinstance(invalid["error"], str) and invalid["error"], invalid
assert "X" in invalid["error"], invalid

assert valid_status == "200", valid_status
assert valid == json.loads(expected), valid

assert running == "true", running
print("NAV-INFRA-001.1-S8 OK")
PY
