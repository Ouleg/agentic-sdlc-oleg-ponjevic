#!/usr/bin/env bash
# Verifies OPS-STORY-001-S1: one command pulls and starts a published tag.
# The published image is public — no docker login, IAM or cloud account needed.
set -euo pipefail

cd "$(dirname "$0")/../.."

REPO="${REPO:-Ouleg/agentic-sdlc-oleg-ponjevic}"
IMAGE="${IMAGE:-ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic}"
SHA="${SHA:-$(git rev-parse origin/main)}"

TAG="$IMAGE:$SHA"

# Remove local copy so we prove the pull comes from GHCR.
docker rmi "$TAG" >/dev/null 2>&1 || true

body_file=$(mktemp /tmp/opencode/ops_story_001_s1.XXXXXX.json)
trap 'docker rm -f ops_story_001_s1_test >/dev/null 2>&1 || true; rm -f "$body_file"' EXIT

# The scenario command: one docker run pulls and starts the service.
# We add -d and --name so the shell can send the request while the container runs.
pull_output=$(docker run --rm -d --pull always \
  --name ops_story_001_s1_test \
  -p 127.0.0.1:8000:8000 \
  "$TAG" 2>&1)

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

python3 - "$pull_output" "$status" "$body_file" "$expected" "$TAG" <<'PY'
import json
import sys

pull_output, status, body_file, expected, tag = sys.argv[1:6]
with open(body_file) as stream:
    actual = json.load(stream)

# The command output shows the image being pulled from GHCR.
assert any(w in pull_output for w in ("Pulling", "Pull", "Digest", "Status", "Downloaded")), (
    f"Expected pull output from GHCR, got:\n{pull_output}"
)

# No docker login, IAM or cloud credentials in this script.
for forbidden in ("docker login", "aws", "iam"):
    assert forbidden not in pull_output.lower(), (
        f"'{forbidden}' should not appear in run output: {pull_output}"
    )

# Service answers with the expected result.
assert status == "200", f"Expected 200, got {status}"
assert actual == json.loads(expected), f"Expected {expected}, got {actual}"
print("OPS-STORY-001-S1 OK")
PY
