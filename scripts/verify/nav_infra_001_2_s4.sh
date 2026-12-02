#!/usr/bin/env bash
# Verifies NAV-INFRA-001.2-S4: a request to the published GHCR image logs one JSON line.
set -euo pipefail

cd "$(dirname "$0")/../.."

REPO="${REPO:-Ouleg/agentic-sdlc-oleg-ponjevic}"
IMAGE="${IMAGE:-ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic}"
SHA="${SHA:-$(git rev-parse origin/main)}"

TAG="$IMAGE:$SHA"

# Ensure image is available locally.
docker pull "$TAG" >/dev/null

trap 'docker rm -f nav_infra_001_2_s4_test >/dev/null 2>&1 || true' EXIT

docker run --rm -d \
  --name nav_infra_001_2_s4_test \
  -p 127.0.0.1:8000:8000 \
  "$TAG" >/dev/null

# Wait for readiness.
curl --silent --show-error --retry 20 --retry-delay 1 --retry-all-errors \
  --output /dev/null --write-out '%{http_code}' \
  http://127.0.0.1:8000/openapi.json >/dev/null

# Record current log line count.
before=$(docker logs nav_infra_001_2_s4_test 2>&1 | grep -c '^{' || true)

body='{"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 5, "height": 5, "obstacles": []}, "commands": "FFRFF"}'
curl --silent --show-error \
  --output /dev/null \
  -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  -d "$body"

sleep 1
after=$(docker logs nav_infra_001_2_s4_test 2>&1 | grep -c '^{' || true)
entry=$(docker logs nav_infra_001_2_s4_test 2>&1 | grep '^{' | tail -1)

python3 - "$before" "$after" "$entry" <<'PY'
import json
import sys

before, after, entry_line = sys.argv[1:4]
entry = json.loads(entry_line)

assert int(after) - int(before) == 1, f"Expected 1 new log line, before={before} after={after}"
assert entry["level"] == "INFO", entry
assert entry["event"] == "simulation_complete", entry
assert entry["request_id"], entry
assert entry["grid"] == {"width": 5, "height": 5, "obstacle_count": 0}, entry
assert entry["start"] == {"x": 0, "y": 0, "heading": "N"}, entry
assert entry["command_count"] == 5, entry
assert entry["result"] == {"x": 2, "y": 2, "heading": "E", "blocked_count": 0}, entry
assert entry["error"] is None, entry
assert isinstance(entry["duration_ms"], (int, float)), entry
print("NAV-INFRA-001.2-S4 OK")
PY
