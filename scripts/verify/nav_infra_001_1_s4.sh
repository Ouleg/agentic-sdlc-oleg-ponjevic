#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

invalid_file=/tmp/opencode/nav-infra-001-1-s4-invalid.json
valid_file=/tmp/opencode/nav-infra-001-1-s4-valid.json

cleanup() {
  docker compose down >/dev/null 2>&1 || true
  rm -f "$invalid_file" "$valid_file"
}
trap cleanup EXIT

docker compose up -d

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

python3 - "$invalid_status" "$invalid_file" "$valid_status" "$valid_file" "$expected" <<'PY'
import json
import sys

invalid_status, invalid_file, valid_status, valid_file, expected = sys.argv[1:6]
with open(invalid_file) as stream:
    invalid = json.load(stream)
with open(valid_file) as stream:
    valid = json.load(stream)

assert invalid_status == "400", invalid_status
assert set(invalid.keys()) == {"error"}, invalid
assert isinstance(invalid["error"], str) and invalid["error"], invalid
assert "X" in invalid["error"], invalid

assert valid_status == "200", valid_status
assert valid == json.loads(expected), valid
print("NAV-INFRA-001.1-S4 OK")
PY
