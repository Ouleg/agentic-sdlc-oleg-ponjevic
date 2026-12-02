#!/usr/bin/env bash
# PENDING PART B — requires a published image tag (GHCR).
# Verifies OPS-INFRA-003.2-S2: the smoke test exercises the pushed image.
set -euo pipefail

cd "$(dirname "$0")/../.."

REPO="${REPO:-Ouleg/agentic-sdlc-oleg-ponjevic}"
IMAGE="${IMAGE:-ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic}"
SHA="${SHA:-$(gh api "repos/$REPO/commits/main" --jq .sha)}"

echo "OPS-INFRA-003.2-S2: smoke test for $IMAGE:$SHA"
run_id=$(gh run list --repo "$REPO" --workflow CI --commit "$SHA" --event push \
  --json databaseId --jq '.[0].databaseId')
log=$(gh run view "$run_id" --repo "$REPO" --log)
grep -q "Smoke test published image" <<<"$log" || { echo "no smoke-test step"; exit 1; }

# Pull the published tag and reproduce the smoke request locally.
docker pull "$IMAGE:$SHA" >/dev/null
docker run -d --rm --name ops-smoke-003-2-2 -p 127.0.0.1:8000:8000 "$IMAGE:$SHA" >/dev/null
cleanup() { docker stop ops-smoke-003-2-2 >/dev/null 2>&1 || true; }
trap cleanup EXIT

for _ in $(seq 1 30); do
  curl -sf http://127.0.0.1:8000/openapi.json >/dev/null && break
  sleep 1
done

response=$(curl -sf -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  -d '{"start":{"x":0,"y":0,"heading":"N"},"grid":{"width":5,"height":5,"obstacles":[]},"commands":"FFRFF"}')
[ "$response" = '{"position":{"x":2,"y":2},"heading":"E","blocked":[]}' ] || {
  echo "unexpected smoke response: $response"; exit 1; }

echo "OPS-INFRA-003.2-S2 OK"
