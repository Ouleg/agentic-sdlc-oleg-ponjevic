#!/usr/bin/env bash
# PENDING PART B — requires a real merge to main (GitHub Actions + GHCR).
# Verifies OPS-STORY-003-S1: a merge publishes both tags within 10 minutes with no
# manual approval, and latest resolves to the image built from the merge commit.
set -euo pipefail

cd "$(dirname "$0")/../.."

REPO="${REPO:-Ouleg/agentic-sdlc-oleg-ponjevic}"
IMAGE="${IMAGE:-ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic}"
SHA="${SHA:-$(gh api "repos/$REPO/commits/main" --jq .sha)}"

echo "OPS-STORY-003-S1: merge run for $SHA"
run_id=$(gh run list --repo "$REPO" --workflow CI --commit "$SHA" --event push \
  --json databaseId --jq '.[0].databaseId')
[ -n "$run_id" ] || { echo "no push workflow run for $SHA"; exit 1; }

run=$(gh run view "$run_id" --repo "$REPO" \
  --json conclusion,createdAt,updatedAt --jq '.')
[ "$(gh run view "$run_id" --repo "$REPO" --json conclusion --jq .conclusion)" = "success" ] || {
  echo "run $run_id did not succeed"; exit 1; }

# Both tags are available within 10 minutes of the merge run starting.
python3 - "$run" <<'PY'
import json
import sys
from datetime import datetime

run = json.loads(sys.argv[1])
fmt = "%Y-%m-%dT%H:%M:%SZ"
elapsed = datetime.strptime(run["updatedAt"], fmt) - datetime.strptime(
    run["createdAt"], fmt
)
assert elapsed.total_seconds() <= 600, f"run took {elapsed}"
print(f"run completed in {elapsed}")
PY

docker pull "$IMAGE:$SHA" >/dev/null
docker pull "$IMAGE:latest" >/dev/null
sha_digest=$(docker image inspect "$IMAGE:$SHA" --format '{{index .RepoDigests 0}}')
latest_digest=$(docker image inspect "$IMAGE:latest" --format '{{index .RepoDigests 0}}')
[ "${sha_digest#*@}" = "${latest_digest#*@}" ] || {
  echo "latest does not resolve to $SHA ($sha_digest vs $latest_digest)"; exit 1; }

# No manual approval step anywhere in the run log.
log=$(gh run view "$run_id" --repo "$REPO" --log)
! grep -qiE "waiting for approval|required reviewers|manual approval|environment approval" \
  <<<"$log" || { echo "run contains a manual approval step"; exit 1; }

echo "OPS-STORY-003-S1 OK"
