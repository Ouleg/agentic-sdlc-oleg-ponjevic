#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

invalid_file=$(mktemp /tmp/opencode/nav_infra_001_1_s5_invalid.XXXXXX.json)
valid_file=$(mktemp /tmp/opencode/nav_infra_001_1_s5_valid.XXXXXX.json)

cleanup() {
  docker compose down >/dev/null 2>&1 || true
  rm -f "$invalid_file" "$valid_file"
}
trap cleanup EXIT

docker compose up -d --build
container_id=$(docker compose ps -q rover)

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

after_container_id=$(docker compose ps -q rover)
running=$(docker inspect --format '{{.State.Running}}' "$after_container_id")

python3 - "$container_id" "$after_container_id" "$running" "$invalid_status" "$invalid_file" "$valid_status" "$valid_file" "$expected" <<'PY'
import json
import sys

(
    container_id,
    after_container_id,
    running,
    invalid_status,
    invalid_file,
    valid_status,
    valid_file,
    expected,
) = sys.argv[1:9]

with open(invalid_file) as stream:
    invalid = json.load(stream)
with open(valid_file) as stream:
    valid = json.load(stream)

assert invalid_status == "400", invalid_status
assert set(invalid.keys()) == {"error"}, invalid
assert isinstance(invalid["error"], str) and "X" in invalid["error"], invalid

assert valid_status == "200", valid_status
assert valid == json.loads(expected), valid

assert container_id == after_container_id, (container_id, after_container_id)
assert running == "true", running
print("NAV-INFRA-001.1-S5 OK")
PY
