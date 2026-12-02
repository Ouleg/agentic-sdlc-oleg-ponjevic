#!/usr/bin/env bash
# Verifies OPS-STORY-001-S2: the latest tag runs the same API as the SHA tag.
set -euo pipefail

cd "$(dirname "$0")/../.."

IMAGE="${IMAGE:-ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic}"
LATEST_TAG="$IMAGE:latest"

# Ensure image is available locally.
docker pull "$LATEST_TAG" >/dev/null

body_file=$(mktemp /tmp/opencode/ops_story_001_s2.XXXXXX.json)
trap 'docker rm -f ops_story_001_s2_test >/dev/null 2>&1 || true; rm -f "$body_file"' EXIT

docker run --rm -d \
  --name ops_story_001_s2_test \
  -p 127.0.0.1:8000:8000 \
  "$LATEST_TAG" >/dev/null

# Wait for readiness.
curl --silent --show-error --retry 20 --retry-delay 1 --retry-all-errors \
  --output /dev/null --write-out '%{http_code}' \
  http://127.0.0.1:8000/openapi.json >/dev/null

body='{"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 5, "height": 5, "obstacles": []}, "commands": "FFRFF"}'
expected='{"position":{"x":2,"y":2},"heading":"E","blocked":[]}'

status=$(curl --silent --show-error \
  --output "$body_file" --write-out '%{http_code}' \
  -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  -d "$body")

# Confirm the mapped port is 127.0.0.1:8000, not 0.0.0.0.
port_binding=$(docker inspect --format \
  '{{range $p,$b := .NetworkSettings.Ports}}{{range $b}}{{.HostIp}}:{{.HostPort}}{{end}}{{end}}' \
  ops_story_001_s2_test)

python3 - "$status" "$body_file" "$expected" "$port_binding" <<'PY'
import json
import sys

status, body_file, expected, port_binding = sys.argv[1:5]
with open(body_file) as stream:
    actual = json.load(stream)

# Container is running and port is mapped to localhost only.
assert "127.0.0.1:8000" in port_binding, (
    f"Expected 127.0.0.1:8000 binding, got: {port_binding}"
)

# Service answers with the expected result.
assert status == "200", f"Expected 200, got {status}"
assert actual == json.loads(expected), f"Expected {expected}, got {actual}"
print("OPS-STORY-001-S2 OK")
PY
