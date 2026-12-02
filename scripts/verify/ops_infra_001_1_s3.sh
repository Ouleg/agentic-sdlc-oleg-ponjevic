#!/usr/bin/env bash
# Verifies OPS-INFRA-001.1-S3: an unpublished tag fails and starts no container.
set -euo pipefail

cd "$(dirname "$0")/../.."

IMAGE="${IMAGE:-ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic}"
BAD_TAG="$IMAGE:does-not-exist"

# Remove any stale local copy so the pull attempt is genuine.
docker rmi "$BAD_TAG" >/dev/null 2>&1 || true

# docker run with a non-existent tag must exit non-zero.
run_exit=0
docker run --rm -p 127.0.0.1:8000:8000 "$BAD_TAG" >/dev/null 2>&1 || run_exit=$?

python3 - "$run_exit" "$BAD_TAG" <<'PY'
import subprocess
import sys

run_exit, bad_tag = sys.argv[1:3]

# docker run must have failed.
assert run_exit != "0", f"Expected non-zero exit for unpublished tag, got {run_exit}"

# No container from the bad tag is running.
result = subprocess.run(
    ["docker", "ps", "--filter", f"ancestor={bad_tag}", "--format", "{{.ID}}"],
    capture_output=True, text=True
)
assert result.stdout.strip() == "", (
    f"Expected no container for {bad_tag}, found: {result.stdout.strip()}"
)

# No local image was built (docker build was not invoked by this script).
result2 = subprocess.run(
    ["docker", "image", "inspect", bad_tag],
    capture_output=True
)
assert result2.returncode != 0, f"Tag {bad_tag} should not exist locally after failed run"

print("OPS-INFRA-001.1-S3 OK")
PY
