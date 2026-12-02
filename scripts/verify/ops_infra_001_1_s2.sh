#!/usr/bin/env bash
# Verifies OPS-INFRA-001.1-S2: a pre-pulled tag starts without a second pull.
set -euo pipefail

cd "$(dirname "$0")/../.."

REPO="${REPO:-Ouleg/agentic-sdlc-oleg-ponjevic}"
IMAGE="${IMAGE:-ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic}"
SHA="${SHA:-$(git rev-parse origin/main)}"

TAG="$IMAGE:$SHA"

# Pre-pull the image (RISK-03 mitigation).
docker pull "$TAG" >/dev/null

body_file=$(mktemp /tmp/opencode/ops_infra_001_1_s2.XXXXXX.json)
trap 'docker rm -f ops_infra_001_1_s2_test >/dev/null 2>&1 || true; rm -f "$body_file"' EXIT

# Start without --pull always so Docker uses the local cache (no Pulling step).
run_output=$(docker run --rm -d \
  --name ops_infra_001_1_s2_test \
  -p 127.0.0.1:8000:8000 \
  "$TAG" 2>&1)

# Wait for the service to be ready.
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

python3 - "$run_output" "$status" "$body_file" "$expected" <<'PY'
import json
import sys

run_output, status, body_file, expected = sys.argv[1:5]
with open(body_file) as stream:
    actual = json.load(stream)

# No Pulling step when image is already in cache.
assert "Pulling" not in run_output, (
    f"'Pulling' should not appear when image is pre-pulled: {run_output}"
)

# Service responds correctly.
assert status == "200", f"Expected 200, got {status}"
assert actual == json.loads(expected), f"Expected {expected}, got {actual}"
print("OPS-INFRA-001.1-S2 OK")
PY
