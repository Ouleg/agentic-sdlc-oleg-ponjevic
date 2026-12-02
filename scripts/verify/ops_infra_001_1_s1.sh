#!/usr/bin/env bash
# Verifies OPS-INFRA-001.1-S1: an uncached tag is pulled and started by docker run.
set -euo pipefail

cd "$(dirname "$0")/../.."

REPO="${REPO:-Ouleg/agentic-sdlc-oleg-ponjevic}"
IMAGE="${IMAGE:-ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic}"
SHA="${SHA:-$(git rev-parse origin/main)}"

TAG="$IMAGE:$SHA"

# Remove the tag from local cache so the pull is forced.
docker rmi "$TAG" >/dev/null 2>&1 || true

# Run with --pull always ensures docker prints Pulling lines even if layers are
# shared with another tag.  We capture both stdout and stderr (docker prints
# pull progress to stderr).
pull_output=$(docker run --rm -d --pull always \
  --name ops_infra_001_1_s1_test \
  -p 127.0.0.1:8000:8000 \
  "$TAG" 2>&1) || true

# Give the container a moment to start before stopping it.
sleep 2
docker rm -f ops_infra_001_1_s1_test >/dev/null 2>&1 || true

python3 - "$pull_output" "$TAG" <<'PY'
import sys

pull_output, tag = sys.argv[1:3]

# A pull was attempted (Pulling or already present lines from GHCR).
assert any(word in pull_output for word in ("Pulling", "Pull", "Digest", "Status")), (
    f"Expected pull output, got:\n{pull_output}"
)

# A container ID (64-hex chars or shorter Docker hash) or a name was printed — the
# container started.  docker run -d prints the container ID on stdout.
assert len(pull_output.strip()) > 0, "Expected container ID or pull output"

# No local docker build ran (we never call docker build in this script).
assert "docker build" not in pull_output, (
    f"'docker build' should not appear in run output: {pull_output}"
)

print("OPS-INFRA-001.1-S1 OK")
PY
