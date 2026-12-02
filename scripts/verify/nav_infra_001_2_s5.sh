#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

cleanup() {
  docker compose down >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker compose up -d --build
container_id=$(docker compose ps -q rover)
before=$(docker logs "$container_id" | grep -c '^{' || true)
before_info=$(docker logs "$container_id" | grep '^{' | grep -c '"event": "simulation_complete"' || true)

body='{"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 3, "height": 3, "obstacles": []}, "commands": "FFX"}'
curl --silent --show-error --retry 20 --retry-delay 1 --retry-all-errors \
  --output /dev/null \
  -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  -d "$body"

sleep 1
after=$(docker logs "$container_id" | grep -c '^{' || true)
after_info=$(docker logs "$container_id" | grep '^{' | grep -c '"event": "simulation_complete"' || true)
entry=$(docker logs "$container_id" | grep '^{' | tail -1)

python3 - "$before" "$after" "$before_info" "$after_info" "$entry" <<'PY'
import json
import sys

before, after, before_info, after_info, entry_line = sys.argv[1:6]
entry = json.loads(entry_line)

assert int(after) - int(before) == 1, (before, after)
assert entry["level"] == "WARNING", entry
assert entry["event"] == "validation_error", entry
assert entry["result"] is None, entry
assert isinstance(entry["error"], str) and entry["error"], entry

# No new INFO / simulation_complete success entry appeared for the rejected request.
assert int(after_info) == int(before_info), (before_info, after_info)
print("NAV-INFRA-001.2-S5 OK")
PY
