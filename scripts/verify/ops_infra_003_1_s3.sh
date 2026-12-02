#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

route_file=src/rover/adapters/route.py
backup=$(mktemp /tmp/opencode/ops_infra_003_1_s3_route.XXXXXX.py)
cp "$route_file" "$backup"
output_file=$(mktemp /tmp/opencode/ops_infra_003_1_s3_log.XXXXXX.txt)

cleanup() {
  cp "$backup" "$route_file"
  docker rmi mars-rover-contract >/dev/null 2>&1 || true
  rm -f "$backup" "$output_file"
}
trap cleanup EXIT

# Inject the RISK-02 divergence: rename the response field heading -> direction.
python3 - "$route_file" <<'PY'
import sys
from pathlib import Path

path = Path(sys.argv[1])
source = path.read_text()
marker = "class SimulationResultPayload(BaseModel):"
head, sep, tail = source.partition(marker)
assert sep, marker
tail = tail.replace("    heading: Heading", "    direction: Heading", 1)
tail = tail.replace("heading=result.heading,", "direction=result.heading,", 1)
assert "direction: Heading" in tail, tail
assert "direction=result.heading" in tail, tail
path.write_text(head + sep + tail)
PY

# The test target must fail the contract check on the diverged route model.
docker build --target test -t mars-rover-contract .

run_status=0
docker run --rm mars-rover-contract pytest tests/unit/adapters/test_contract.py -v \
  >"$output_file" 2>&1 || run_status=$?

# Publication must be blocked: the workflow has no push or GHCR stage.
if grep -qE "docker[[:space:]]+push|ghcr\.io" .github/workflows/ci.yml; then
  echo "workflow publishes an image; a diverged contract must block it" >&2
  cat .github/workflows/ci.yml >&2
  exit 1
fi

python3 - "$run_status" "$output_file" <<'PY'
import sys

run_status, output_file = sys.argv[1:3]
with open(output_file) as stream:
    output = stream.read()

assert run_status != "0", ("the contract check must fail on a diverged route model", output)
assert "FAILED" in output, output
assert "heading" in output, output
assert "direction" in output, output
print("OPS-INFRA-003.1-S3 OK")
PY
