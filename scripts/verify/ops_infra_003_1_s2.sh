#!/usr/bin/env bash
# PENDING PART B — requires a real merge to main (GitHub Actions + GHCR).
# Verifies OPS-INFRA-003.1-S2: the merge run pushes both the SHA and latest tags.
set -euo pipefail

cd "$(dirname "$0")/../.."

REPO="${REPO:-Ouleg/agentic-sdlc-oleg-ponjevic}"
IMAGE="${IMAGE:-ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic}"
SHA="${SHA:-$(gh api "repos/$REPO/commits/main" --jq .sha)}"

echo "OPS-INFRA-003.1-S2: push run for merge commit $SHA"
run_id=$(gh run list --repo "$REPO" --workflow CI --commit "$SHA" --event push \
  --json databaseId --jq '.[0].databaseId')
[ -n "$run_id" ] || { echo "no push workflow run for $SHA"; exit 1; }

conclusion=$(gh run view "$run_id" --repo "$REPO" --json conclusion --jq .conclusion)
[ "$conclusion" = "success" ] || { echo "run $run_id conclusion=$conclusion"; exit 1; }

log=$(gh run view "$run_id" --repo "$REPO" --log)
grep -q "$SHA: digest: sha256:" <<<"$log" || { echo "SHA tag not pushed"; exit 1; }
grep -q "latest: digest: sha256:" <<<"$log" || { echo "latest tag not pushed"; exit 1; }
steps_log=$(grep -v "Set up job" <<<"$log" || true)
steps_log=$(grep -v "Set up job" <<<"$log" || true)
! grep -qiE "\b(aws|sam|cloudformation)\b" <<<"$steps_log" || { echo "cloud command in our steps"; exit 1; }

# GHCR holds both tags after the run.
docker pull "$IMAGE:$SHA" >/dev/null
docker pull "$IMAGE:latest" >/dev/null

echo "OPS-INFRA-003.1-S2 OK"
