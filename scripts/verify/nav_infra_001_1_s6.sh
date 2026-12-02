#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

oversized_file=$(mktemp /tmp/opencode/nav_infra_001_1_s6.XXXXXX.json)
invalid_file=$(mktemp /tmp/opencode/nav_infra_001_1_s6_resp.XXXXXX.json)
valid_file=$(mktemp /tmp/opencode/nav_infra_001_1_s6_valid.XXXXXX.json)

cleanup() {
  docker compose down >/dev/null 2>&1 || true
  rm -f "$oversized_file" "$invalid_file" "$valid_file"
}
trap cleanup EXIT

docker compose up -d --build
container_id=$(docker compose ps -q rover)

python3 - "$oversized_file" <<'PY'
import json
import sys

body = json.dumps(
    {
        "start": {"x": 0, "y": 0, "heading": "N"},
        "grid": {"width": 1, "height": 1, "obstacles": []},
        "commands": "F" * 65441,
    },
    separators=(",", ":"),
).encode("utf-8")
assert len(body) == 65537, len(body)
with open(sys.argv[1], "wb") as stream:
    stream.write(body)
PY

invalid_status=$(curl --silent --show-error --retry 20 --retry-delay 1 --retry-all-errors \
  --output "$invalid_file" --write-out '%{http_code}' \
  -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  --data-binary @"$oversized_file")

valid_body='{"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 5, "height": 5, "obstacles": []}, "commands": "FFRFF"}'
expected='{"position":{"x":2,"y":2},"heading":"E","blocked":[]}'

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

assert invalid_status == "413", invalid_status
assert "error" in invalid, invalid
assert isinstance(invalid["error"], str) and invalid["error"], invalid

assert valid_status == "200", valid_status
assert valid == json.loads(expected), valid

assert container_id == after_container_id, (container_id, after_container_id)
assert running == "true", running
print("NAV-INFRA-001.1-S6 OK")
PY
