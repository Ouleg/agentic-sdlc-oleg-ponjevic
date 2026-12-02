#!/usr/bin/env bash
# PENDING PART B — requires a real pull-request run (GitHub Actions + GHCR).
# Verifies OPS-STORY-003-S2: a pull request runs the checks but does not publish.
set -euo pipefail

cd "$(dirname "$0")/../.."

REPO="${REPO:-Ouleg/agentic-sdlc-oleg-ponjevic}"
IMAGE="${IMAGE:-ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic}"
PR="${PR:?set PR to the pull request number}"
SHA="${SHA:-$(gh pr view "$PR" --repo "$REPO" --json headRefOid --jq .headRefOid)}"

echo "OPS-STORY-003-S2: pull-request run for PR #$PR ($SHA)"
run_id=$(gh run list --repo "$REPO" --workflow CI --commit "$SHA" --event pull_request \
  --json databaseId --jq '.[0].databaseId')
[ -n "$run_id" ] || { echo "no pull_request workflow run for $SHA"; exit 1; }

conclusion=$(gh run view "$run_id" --repo "$REPO" --json conclusion --jq .conclusion)
[ "$conclusion" = "success" ] || { echo "run $run_id conclusion=$conclusion"; exit 1; }

# A PR never logs in, pushes or runs the publish job.
log=$(gh run view "$run_id" --repo "$REPO" --log)
! grep -q "docker push" <<<"$log" || { echo "PR run contains docker push"; exit 1; }
! grep -q "Log in to GHCR" <<<"$log" || { echo "PR run logged in to GHCR"; exit 1; }

# GHCR has no tag for the PR commit.
if docker manifest inspect "$IMAGE:$SHA" >/dev/null 2>&1; then
  echo "GHCR unexpectedly contains $IMAGE:$SHA"
  exit 1
fi

echo "OPS-STORY-003-S2 OK"
