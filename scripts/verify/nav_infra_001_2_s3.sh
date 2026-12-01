#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

cleanup() {
  docker compose down >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker compose up -d

container_id=$(docker compose ps -q rover)
before=$(docker logs "$container_id" | grep -c '^{' || true)

body='{"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 3, "height": 3, "obstacles": []}, "commands": "FFX"}'
curl --silent --show-error --retry 20 --retry-delay 1 --retry-all-errors \
  --output /dev/null \
  -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  -d "$body"

sleep 1
after=$(docker logs "$container_id" | grep -c '^{' || true)
entry=$(docker logs "$container_id" | grep '^{' | tail -1)

python3 - "$before" "$after" "$entry" <<'PY'
import json
import sys

before, after, entry_line = sys.argv[1:4]
entry = json.loads(entry_line)
assert int(after) - int(before) == 1, (before, after)
assert entry["level"] == "WARNING", entry
assert entry["event"] == "validation_error", entry
assert entry["request_id"], entry
assert entry["grid"] == {"width": 3, "height": 3, "obstacle_count": 0}, entry
assert entry["start"] == {"x": 0, "y": 0, "heading": "N"}, entry
assert entry["command_count"] == 3, entry
assert entry["result"] is None, entry
assert isinstance(entry["error"], str) and entry["error"], entry
assert "X" in entry["error"], entry
assert isinstance(entry["duration_ms"], (int, float)), entry
print("NAV-INFRA-001.2-S3 OK")
PY
