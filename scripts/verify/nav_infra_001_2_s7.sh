#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

oversized_file=$(mktemp /tmp/opencode/nav_infra_001_2_s7.XXXXXX.json)

cleanup() {
  docker compose down >/dev/null 2>&1 || true
  rm -f "$oversized_file"
}
trap cleanup EXIT

docker compose up -d --build
container_id=$(docker compose ps -q rover)
before=$(docker logs "$container_id" | grep -c '^{' || true)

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

curl --silent --show-error --retry 20 --retry-delay 1 --retry-all-errors \
  --output /dev/null \
  -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  --data-binary @"$oversized_file"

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
assert entry["event"] == "payload_too_large", entry
assert isinstance(entry["error"], str) and entry["error"], entry
assert entry["result"] is None, entry
assert "simulation_complete" not in str(entry.get("event")), entry
print("NAV-INFRA-001.2-S7 OK")
PY
