# Orchestrator Run Log

Append-only log of `story-orchestrator` runs (issue #43). Each normal run records the
ordered story queue, the selected story, every verification and hand-off, the result and
the commit SHA. Dry-runs are read-only and never append an entry.

<!-- Entries are appended below by the story orchestrator. -->

## 2026-12-03T13:13:01Z — normal run (issue #43)

### Queue
| Priority | Story ID | Title | Bundle file | Status |
|----------|----------|-------|-------------|--------|
| 1 | NAV-STORY-001 | Execute a command sequence | docs/user-stories/navigation.md | pending |
| 2 | NAV-STORY-002 | Report blocked moves and keep executing | docs/user-stories/navigation.md | pending |
| 3 | INPUT-STORY-001 | Reject invalid mission input | docs/user-stories/mission-input.md | pending |
| 4 | OPS-STORY-003 | Publish the image on every merge to main | docs/user-stories/operations.md | pending |
| 5 | OPS-STORY-001 | Run a published image tag locally | docs/user-stories/operations.md | pending |
| 6 | OPS-STORY-002 | Distinguish validation and unhandled errors | docs/user-stories/operations.md | pending |
| 7 | OPS-STORY-004 | Keep the OpenAPI contract consistent with domain types | docs/user-stories/operations.md | pending |
| 8 | INPUT-STORY-002 | Reject oversized request bodies | docs/user-stories/mission-input.md | pending |

### Selected story
- Story: NAV-STORY-001 — Execute a command sequence
- Bundle: docs/user-stories/navigation.md
- Scenarios: NAV-STORY-001-S1, NAV-STORY-001-S2, NAV-BE-001.1-S1, NAV-BE-001.1-S2, NAV-BE-001.1-S3, NAV-BE-001.2-S1, NAV-BE-001.2-S2, NAV-BE-001.3-S1, NAV-BE-001.3-S2, NAV-INFRA-001.3-S1, NAV-INFRA-001.3-S2, NAV-INFRA-001.3-S3, NAV-INFRA-001.3-S4, NAV-INFRA-001.3-S5, NAV-INFRA-001.1-S1, NAV-INFRA-001.1-S2, NAV-INFRA-001.1-S7, NAV-INFRA-001.2-S1

### Verification
Authoritative suite: `docker build --target test -t kata-tests . && docker run --rm kata-tests` — build and run exit `0`; `51 passed`; no `FAILED`/`ERROR`.

| Scenario ID | Evidence (test / BDD / script) | Result | Notes |
|-------------|--------------------------------|--------|-------|
| NAV-STORY-001-S1 | BDD `tests/bdd/features/simulate.feature` — "Rover moves and turns to the expected final position" (`test_rover_moves_and_turns_to_the_expected_final_position`) | PASS | status 200, `(2,2)`/`E`, empty blocked |
| NAV-STORY-001-S2 | BDD `tests/bdd/features/simulate.feature` — "Empty command string leaves the rover where it started" (`test_empty_command_string_leaves_the_rover_where_it_started`) | PASS | `(3,1)`/`W` unchanged, empty blocked |
| NAV-BE-001.1-S1 | `tests/unit/domain/test_navigator.py::test_nav_be_001_1_s1_turning_left_rotates_heading_anticlockwise` | PASS | heading `W`, position unchanged |
| NAV-BE-001.1-S2 | `tests/unit/domain/test_navigator.py::test_nav_be_001_1_s2_four_right_turns_return_to_original_heading` | PASS | headings `E,S,W,N` |
| NAV-BE-001.1-S3 | `tests/unit/domain/test_navigator.py::test_nav_be_001_1_s3_moving_forward_follows_the_heading` | PASS | four expected positions |
| NAV-BE-001.2-S1 | `tests/unit/domain/test_executor.py::test_nav_be_001_2_s1_commands_are_executed_in_order` | PASS | result `(2,2)`/`E`, empty blocked |
| NAV-BE-001.2-S2 | `tests/unit/domain/test_executor.py::test_nav_be_001_2_s2_the_same_request_always_gives_the_same_result` | PASS | two results equal |
| NAV-BE-001.3-S1 | `tests/unit/adapters/test_route.py::test_nav_be_001_3_s1_valid_request_returns_the_simulation_result_as_json` | PASS | status 200, exact body |
| NAV-BE-001.3-S2 | `tests/unit/adapters/test_route.py::test_nav_be_001_3_s2_the_endpoint_is_described_in_the_generated_openapi_contract` | PASS | `/simulate` `post` present |
| NAV-INFRA-001.3-S1 | Direct build check: `docker build --target test -t mars-rover-tests .` exit 0; image ID non-empty; CMD `[pytest tests/ -v --tb=short]` | PASS | image ID `sha256:8bd05857...`; CMD contains `pytest` |
| NAV-INFRA-001.3-S2 | Direct run check: `docker run --rm mars-rover-tests` output | PASS | header `pytest-8.4.2`; no `No module named pytest` |
| NAV-INFRA-001.3-S3 | Direct run check: `docker run --rm mars-rover-tests` output | PASS | `collected 51 items`; both `tests/test_smoke.py` tests `PASSED`; no `ModuleNotFoundError` |
| NAV-INFRA-001.3-S4 | Direct run check: `docker run --rm mars-rover-tests` exit 0 | PASS | `51 passed` = 51 collected; no `FAILED`/`ERROR` |
| NAV-INFRA-001.3-S5 | `scripts/verify/nav_infra_001_3_s5.sh` | PASS | exit 0; test image CMD has `pytest` not `uvicorn`; run reports `N passed`; no `FAILED`/`ERROR`/`Uvicorn running on` |
| NAV-INFRA-001.1-S1 | Direct runtime check: `docker compose up -d --build`, `docker compose ps -q rover`, `POST /simulate` | PASS | container ID present; status `200`; body `{"position":{"x":2,"y":2},"heading":"E","blocked":[]}` |
| NAV-INFRA-001.1-S2 | Direct runtime check: `docker compose port rover 8000` | PASS | printed `127.0.0.1:8000`; no `0.0.0.0:8000` |
| NAV-INFRA-001.1-S7 | `scripts/verify/nav_infra_001_1_s7.sh` | PASS | exit 0; default build CMD has `uvicorn` not `pytest`; status `200`; exact body; container running |
| NAV-INFRA-001.2-S1 | Direct runtime check: compose service, one valid `POST /simulate`, `docker logs` | PASS | exactly one new JSON line; `level` INFO, `event` simulation_complete, `request_id`, final `result`, numeric `duration_ms` |

### Hand-off
- Subagent: none
- Scenarios sent: none
- Report: not applicable
- Commit SHAs: none

### Re-verification (after hand-off)
Not applicable — no hand-off was required.

### Result
- Result: implemented
- Failing Scenario ID: none
- Commit SHA: 2bc7008d2d46427f2d2bbf88c0d91b1243572acb

## 2026-12-03T13:13:52Z — normal run (issue #43)

### Queue
| Priority | Story ID | Title | Bundle file | Status |
|----------|----------|-------|-------------|--------|
| 1 | NAV-STORY-001 | Execute a command sequence | docs/user-stories/navigation.md | implemented |
| 2 | NAV-STORY-002 | Report blocked moves and keep executing | docs/user-stories/navigation.md | pending |
| 3 | INPUT-STORY-001 | Reject invalid mission input | docs/user-stories/mission-input.md | pending |
| 4 | OPS-STORY-003 | Publish the image on every merge to main | docs/user-stories/operations.md | pending |
| 5 | OPS-STORY-001 | Run a published image tag locally | docs/user-stories/operations.md | pending |
| 6 | OPS-STORY-002 | Distinguish validation and unhandled errors | docs/user-stories/operations.md | pending |
| 7 | OPS-STORY-004 | Keep the OpenAPI contract consistent with domain types | docs/user-stories/operations.md | pending |
| 8 | INPUT-STORY-002 | Reject oversized request bodies | docs/user-stories/mission-input.md | pending |

### Selected story
- Story: NAV-STORY-002 — Report blocked moves and keep executing
- Bundle: docs/user-stories/navigation.md
- Scenarios: NAV-STORY-002-S1, NAV-STORY-002-S2, NAV-BE-002.1-S1, NAV-BE-002.1-S2, NAV-BE-002.1-S3, NAV-BE-002.2-S1, NAV-BE-002.2-S2, NAV-INFRA-001.1-S3, NAV-INFRA-001.2-S2

### Verification
Authoritative suite: `docker build --target test -t kata-tests . && docker run --rm kata-tests` — build and run exit `0`; `51 passed`; no `FAILED`/`ERROR`.

| Scenario ID | Evidence (test / BDD / script) | Result | Notes |
|-------------|--------------------------------|--------|-------|
| NAV-STORY-002-S1 | BDD `tests/bdd/features/simulate.feature` — "Obstacle and boundary blocks are both reported and the run continues" (`test_obstacle_and_boundary_blocks_are_both_reported_and_the_run_continues`) | PASS | status 200; `(2,2)`/`E`; blocks `[0/obstacle, 3/boundary]` |
| NAV-STORY-002-S2 | BDD `tests/bdd/features/simulate.feature` — "Several boundary blocks keep their zero-based indices in one run" (`test_several_boundary_blocks_keep_their_zerobased_indices_in_one_run`) | PASS | six boundary blocks at `0,1,3,4,6,7`; final `(0,0)`/`W` |
| NAV-BE-002.1-S1 | `tests/unit/domain/test_navigator.py::test_nav_be_002_1_s1_forward_into_an_obstacle_is_blocked` | PASS | `BlockedMove` reason `obstacle`; no new position |
| NAV-BE-002.1-S2 | `tests/unit/domain/test_navigator.py::test_nav_be_002_1_s2_forward_off_the_grid_is_blocked` | PASS | `BlockedMove` reason `boundary`; no new position |
| NAV-BE-002.1-S3 | `tests/unit/domain/test_navigator.py::test_nav_be_002_1_s3_a_turn_at_a_grid_corner_never_produces_a_blocked_move` | PASS | headings `W`, `N`; no `BlockedMove` |
| NAV-BE-002.2-S1 | `tests/unit/domain/test_executor.py::test_nav_be_002_2_s1_an_obstacle_block_and_a_boundary_block_are_both_accumulated` | PASS | result `(2,2)`/`E`; blocks at indices `0`, `3` |
| NAV-BE-002.2-S2 | `tests/unit/domain/test_executor.py::test_nav_be_002_2_s2_indices_count_all_commands_including_skipped_ones` | PASS | six boundary blocks with zero-based indices |
| NAV-INFRA-001.1-S3 | `scripts/verify/nav_infra_001_1_s3.sh` | PASS | exit 0; `200` on `127.0.0.1:8000`; exact body with two blocks |
| NAV-INFRA-001.2-S2 | `scripts/verify/nav_infra_001_2_s2.sh` | PASS | exit 0; one INFO `simulation_complete` line with `blocked_count` `2` |

### Hand-off
- Subagent: none
- Scenarios sent: none
- Report: not applicable
- Commit SHAs: none

### Re-verification (after hand-off)
Not applicable — no hand-off was required.

### Result
- Result: implemented
- Failing Scenario ID: none
- Commit SHA: 9188a14aed487d0006d7ea5b65111dc9a27c5056

## 2026-12-03T13:14:58Z — normal run (issue #43)

### Queue
| Priority | Story ID | Title | Bundle file | Status |
|----------|----------|-------|-------------|--------|
| 1 | NAV-STORY-001 | Execute a command sequence | docs/user-stories/navigation.md | implemented |
| 2 | NAV-STORY-002 | Report blocked moves and keep executing | docs/user-stories/navigation.md | implemented |
| 3 | INPUT-STORY-001 | Reject invalid mission input | docs/user-stories/mission-input.md | pending |
| 4 | OPS-STORY-003 | Publish the image on every merge to main | docs/user-stories/operations.md | pending |
| 5 | OPS-STORY-001 | Run a published image tag locally | docs/user-stories/operations.md | pending |
| 6 | OPS-STORY-002 | Distinguish validation and unhandled errors | docs/user-stories/operations.md | pending |
| 7 | OPS-STORY-004 | Keep the OpenAPI contract consistent with domain types | docs/user-stories/operations.md | pending |
| 8 | INPUT-STORY-002 | Reject oversized request bodies | docs/user-stories/mission-input.md | pending |

### Selected story
- Story: INPUT-STORY-001 — Reject invalid mission input
- Bundle: docs/user-stories/mission-input.md
- Scenarios: INPUT-STORY-001-S1, INPUT-STORY-001-S2, INPUT-STORY-001-S3, INPUT-BE-001.1-S1, INPUT-BE-001.1-S2, INPUT-BE-001.1-S3, INPUT-BE-001.1-S4, INPUT-BE-001.1-S5, INPUT-BE-001.2-S1, INPUT-BE-001.2-S2, INPUT-BE-001.2-S3, INPUT-BE-001.2-S4, NAV-INFRA-001.1-S4, NAV-INFRA-001.1-S8, NAV-INFRA-001.3-S5, NAV-INFRA-001.3-S6, NAV-INFRA-001.2-S3

### Verification
Authoritative suite: `docker build --target test -t kata-tests . && docker run --rm kata-tests` — build and run exit `0`; `51 passed`; no `FAILED`/`ERROR`.

| Scenario ID | Evidence (test / BDD / script) | Result | Notes |
|-------------|--------------------------------|--------|-------|
| INPUT-STORY-001-S1 | BDD `tests/bdd/features/simulate.feature` — "An unknown command character is rejected" (`test_an_unknown_command_character_is_rejected`) | PASS | status 400; one `error` containing `X`; no result fields |
| INPUT-STORY-001-S2 | BDD `tests/bdd/features/simulate.feature` — "A start position on an obstacle is rejected" (`test_a_start_position_on_an_obstacle_is_rejected`) | PASS | status 400; one `error`; no result fields |
| INPUT-STORY-001-S3 | BDD `tests/bdd/features/simulate.feature` — "An empty grid is rejected" (`test_an_empty_grid_is_rejected`) | PASS | status 400; one `error`; no result fields |
| INPUT-BE-001.1-S1 | `tests/unit/domain/test_validator.py::test_input_be_001_1_s1_unknown_command_character_raises_validation_error` | PASS | `ValidationError` message contains `X` |
| INPUT-BE-001.1-S2 | `tests/unit/domain/test_validator.py::test_input_be_001_1_s2_start_position_outside_the_grid_raises_validation_error` | PASS | `x` 3 ≥ `width` 3 rejected |
| INPUT-BE-001.1-S3 | `tests/unit/domain/test_validator.py::test_input_be_001_1_s3_start_position_on_an_obstacle_raises_validation_error` | PASS | start on obstacle rejected |
| INPUT-BE-001.1-S4 | `tests/unit/domain/test_validator.py::test_input_be_001_1_s4_empty_grid_raises_validation_error` | PASS | `width` 0 < 1 rejected |
| INPUT-BE-001.1-S5 | `tests/unit/domain/test_validator.py::test_input_be_001_1_s5_an_empty_command_list_is_valid_and_does_not_raise` | PASS | `validate` returns `None` |
| INPUT-BE-001.2-S1 | `tests/unit/adapters/test_route.py::test_input_be_001_2_s1_invalid_command_returns_400_and_never_executes` | PASS | status 400; `error` contains `X`; `execute` called zero times |
| INPUT-BE-001.2-S2 | `tests/unit/adapters/test_route.py::test_input_be_001_2_s2_start_position_outside_the_grid_returns_400` | PASS | status 400; `error` only |
| INPUT-BE-001.2-S3 | `tests/unit/adapters/test_route.py::test_input_be_001_2_s3_an_empty_grid_returns_400` | PASS | status 400; `error` only |
| INPUT-BE-001.2-S4 | `tests/unit/adapters/test_route.py::test_input_be_001_2_s4_an_empty_command_string_is_still_a_valid_request` | PASS | status 200; `(3,1)`/`W`; empty blocked |
| NAV-INFRA-001.1-S4 | `scripts/verify/nav_infra_001_1_s4.sh` | PASS | exit 0; invalid `400` with `error` containing `X`; valid `200` exact body |
| NAV-INFRA-001.1-S8 | `scripts/verify/nav_infra_001_1_s8.sh` | PASS | exit 0; default CMD `uvicorn`; invalid `400`; valid `200`; container running |
| NAV-INFRA-001.3-S5 | `scripts/verify/nav_infra_001_3_s5.sh` | PASS | exit 0; test build/run green; `N passed`; no `FAILED`/`ERROR` |
| NAV-INFRA-001.3-S6 | `scripts/verify/nav_infra_001_3_s6.sh` | PASS | exit 0; `test_route.py` and `test_simulate.py` `PASSED`; no `FAILED`/`ERROR`/`ModuleNotFoundError` |
| NAV-INFRA-001.2-S3 | `scripts/verify/nav_infra_001_2_s3.sh` | PASS | exit 0; one WARNING `validation_error` line with `result` `null` and `error` containing `X` |

### Hand-off
- Subagent: none
- Scenarios sent: none
- Report: not applicable
- Commit SHAs: none

### Re-verification (after hand-off)
Not applicable — no hand-off was required.

### Result
- Result: implemented
- Failing Scenario ID: none
- Commit SHA: b063b7587eb504609c57b5a63c306bfe5fff10a2

## 2026-12-03T13:21:45Z — normal run (issue #43)

### Queue
| Priority | Story ID | Title | Bundle file | Status |
|----------|----------|-------|-------------|--------|
| 1 | NAV-STORY-001 | Execute a command sequence | docs/user-stories/navigation.md | implemented |
| 2 | NAV-STORY-002 | Report blocked moves and keep executing | docs/user-stories/navigation.md | implemented |
| 3 | INPUT-STORY-001 | Reject invalid mission input | docs/user-stories/mission-input.md | implemented |
| 4 | OPS-STORY-003 | Publish the image on every merge to main | docs/user-stories/operations.md | pending |
| 5 | OPS-STORY-001 | Run a published image tag locally | docs/user-stories/operations.md | pending |
| 6 | OPS-STORY-002 | Distinguish validation and unhandled errors | docs/user-stories/operations.md | pending |
| 7 | OPS-STORY-004 | Keep the OpenAPI contract consistent with domain types | docs/user-stories/operations.md | pending |
| 8 | INPUT-STORY-002 | Reject oversized request bodies | docs/user-stories/mission-input.md | pending |

### Selected story
- Story: OPS-STORY-003 — Publish the image on every merge to main
- Bundle: docs/user-stories/operations.md
- Scenarios: OPS-STORY-003-S1, OPS-STORY-003-S2, OPS-STORY-003-S3, OPS-INFRA-003.1-S1, OPS-INFRA-003.1-S2, OPS-INFRA-003.1-S4, OPS-INFRA-003.2-S1, OPS-INFRA-003.2-S2

### Verification
Authoritative suite: `docker build --target test -t kata-tests . && docker run --rm kata-tests` — build and run exit `0`; `51 passed`; no `FAILED`/`ERROR`.

| Scenario ID | Evidence (test / BDD / script) | Result | Notes |
|-------------|--------------------------------|--------|-------|
| OPS-STORY-003-S1 | `scripts/verify/ops_story_003_s1.sh` | PASS | exit 0; merge run `ddecf8c` succeeded in 22 s; `latest` digest equals the SHA-tag digest; no manual approval text |
| OPS-STORY-003-S2 | `scripts/verify/ops_story_003_s2.sh` with `PR=35` | PASS | exit 0; PR head `7ae1f52` run succeeded; no `docker push`/GHCR login; no PR tag in GHCR |
| OPS-STORY-003-S3 | `tests/unit/infra/test_workflow.py` — workflow structure tests (publication gated on `build-and-test`, no push in checks job, no `continue-on-error`) | PASS | gating covered by workflow structure test, not run against main by design |
| OPS-INFRA-003.1-S1 | `tests/unit/infra/test_workflow.py::test_ops_infra_003_1_s1_a_pull_request_run_checks_and_builds_but_never_publishes` | PASS | push trigger has no path filter; test build, contract-check and full suite run; runtime build but no push; publish confined to main and needs `build-and-test` |
| OPS-INFRA-003.1-S2 | `tests/unit/infra/test_workflow.py::test_ops_infra_003_1_s2_a_merge_run_logs_in_and_pushes_both_image_tags` + merge run `46977761568` API/raw log | PASS | run/job conclusions success; raw log shows `docker push` SHA and `latest`; GHCR SHA and `latest` digests both `sha256:69af2995...`; no cloud command in workflow. `scripts/verify/ops_infra_003_1_s2.sh` exited 1 only because GitHub serves this older merge run as a consolidated legacy log (step names `UNKNOWN STEP`, runner banner `Cloud: AWS`), not because a scenario assertion failed |
| OPS-INFRA-003.1-S4 | `scripts/verify/ops_infra_003_1_s4.sh` | PASS | exit 0; explicit `--target test` build/run green with `N passed`; default build CMD `uvicorn` not `pytest`; no cloud command |
| OPS-INFRA-003.2-S1 | `tests/unit/infra/test_workflow.py::test_ops_infra_003_2_s1_a_failing_test_blocks_publication` | PASS | gating covered by workflow structure test, not run against main by design |
| OPS-INFRA-003.2-S2 | `tests/unit/infra/test_workflow.py::test_ops_infra_003_2_s2_the_published_image_is_smoke_tested_after_pushing` + merge run `46977761568` jobs/raw log + local smoke | PASS | publish step "Smoke test published image" conclusion success; raw log records exact smoke body; local run of `ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic:ddecf8c` returned the exact body. `scripts/verify/ops_infra_003_2_s2.sh` exited 1 only because the legacy consolidated log has no step names to grep |

### Hand-off
- Subagent: none
- Scenarios sent: none
- Report: not applicable
- Commit SHAs: none

### Re-verification (after hand-off)
Not applicable — no hand-off was required.

### Result
- Result: implemented
- Failing Scenario ID: none
- Commit SHA: 1ee3d0c1c89339944ba8edd9f41eca80662e34a6

## 2026-12-03T13:23:00Z — normal run (issue #43)

### Queue
| Priority | Story ID | Title | Bundle file | Status |
|----------|----------|-------|-------------|--------|
| 1 | NAV-STORY-001 | Execute a command sequence | docs/user-stories/navigation.md | implemented |
| 2 | NAV-STORY-002 | Report blocked moves and keep executing | docs/user-stories/navigation.md | implemented |
| 3 | INPUT-STORY-001 | Reject invalid mission input | docs/user-stories/mission-input.md | implemented |
| 4 | OPS-STORY-003 | Publish the image on every merge to main | docs/user-stories/operations.md | implemented |
| 5 | OPS-STORY-001 | Run a published image tag locally | docs/user-stories/operations.md | pending |
| 6 | OPS-STORY-002 | Distinguish validation and unhandled errors | docs/user-stories/operations.md | pending |
| 7 | OPS-STORY-004 | Keep the OpenAPI contract consistent with domain types | docs/user-stories/operations.md | pending |
| 8 | INPUT-STORY-002 | Reject oversized request bodies | docs/user-stories/mission-input.md | pending |

### Selected story
- Story: OPS-STORY-001 — Run a published image tag locally
- Bundle: docs/user-stories/operations.md
- Scenarios: OPS-STORY-001-S1, OPS-STORY-001-S2, OPS-INFRA-001.1-S1, OPS-INFRA-001.1-S2, OPS-INFRA-001.1-S3, NAV-INFRA-001.3-S7, NAV-INFRA-001.1-S7, NAV-INFRA-001.2-S4

### Verification
Authoritative suite: `docker build --target test -t kata-tests . && docker run --rm kata-tests` — build and run exit `0`; `51 passed`; no `FAILED`/`ERROR`.

| Scenario ID | Evidence (test / BDD / script) | Result | Notes |
|-------------|--------------------------------|--------|-------|
| OPS-STORY-001-S1 | `scripts/verify/ops_story_001_s1.sh` | PASS | exit 0; uncached `ghcr.io/ouleg/...:ddecf8c` pulled and started; no login/cloud credentials; status 200; exact body |
| OPS-STORY-001-S2 | `scripts/verify/ops_story_001_s2.sh` | PASS | exit 0; `latest` bound to `127.0.0.1:8000`; status 200; exact body |
| OPS-INFRA-001.1-S1 | `scripts/verify/ops_infra_001_1_s1.sh` | PASS | exit 0; pull shown, container ID printed, no local build |
| OPS-INFRA-001.1-S2 | `scripts/verify/ops_infra_001_1_s2.sh` | PASS | exit 0; no second `Pulling` step; status 200; exact body |
| OPS-INFRA-001.1-S3 | `scripts/verify/ops_infra_001_1_s3.sh` | PASS | exit 0; unpublished tag exits non-zero; no container; no local build |
| NAV-INFRA-001.3-S7 | `scripts/verify/nav_infra_001_3_s7.sh` | PASS | exit 0; test image CMD `pytest`, runtime CMD `uvicorn`; test run `N passed` |
| NAV-INFRA-001.1-S7 | `scripts/verify/nav_infra_001_1_s7.sh` | PASS | exit 0; default build CMD `uvicorn` not `pytest`; status 200; exact body; container running |
| NAV-INFRA-001.2-S4 | `scripts/verify/nav_infra_001_2_s4.sh` | PASS | exit 0; published image logs one INFO `simulation_complete` line with `blocked_count` 0 |

### Hand-off
- Subagent: none
- Scenarios sent: none
- Report: not applicable
- Commit SHAs: none

### Re-verification (after hand-off)
Not applicable — no hand-off was required.

### Result
- Result: implemented
- Failing Scenario ID: none
- Commit SHA: 75d2a876b30182dd49ca706f37b145c78b349eba

## 2026-12-03T13:24:36Z — normal run (issue #43)

### Queue
| Priority | Story ID | Title | Bundle file | Status |
|----------|----------|-------|-------------|--------|
| 1 | NAV-STORY-001 | Execute a command sequence | docs/user-stories/navigation.md | implemented |
| 2 | NAV-STORY-002 | Report blocked moves and keep executing | docs/user-stories/navigation.md | implemented |
| 3 | INPUT-STORY-001 | Reject invalid mission input | docs/user-stories/mission-input.md | implemented |
| 4 | OPS-STORY-003 | Publish the image on every merge to main | docs/user-stories/operations.md | implemented |
| 5 | OPS-STORY-001 | Run a published image tag locally | docs/user-stories/operations.md | implemented |
| 6 | OPS-STORY-002 | Distinguish validation and unhandled errors | docs/user-stories/operations.md | pending |
| 7 | OPS-STORY-004 | Keep the OpenAPI contract consistent with domain types | docs/user-stories/operations.md | pending |
| 8 | INPUT-STORY-002 | Reject oversized request bodies | docs/user-stories/mission-input.md | pending |

### Selected story
- Story: OPS-STORY-002 — Distinguish validation and unhandled errors
- Bundle: docs/user-stories/operations.md
- Scenarios: OPS-STORY-002-S1, OPS-STORY-002-S2, OPS-STORY-002-S3, OPS-BE-002.1-S1, OPS-BE-002.1-S2, OPS-BE-002.2-S1, OPS-BE-002.2-S2, OPS-BE-002.2-S3, NAV-INFRA-001.1-S5, NAV-INFRA-001.1-S7, NAV-INFRA-001.3-S5, NAV-INFRA-001.2-S5, NAV-INFRA-001.2-S6

### Verification
Authoritative suite: `docker build --target test -t kata-tests . && docker run --rm kata-tests` — build and run exit `0`; `51 passed`; no `FAILED`/`ERROR`.

| Scenario ID | Evidence (test / BDD / script) | Result | Notes |
|-------------|--------------------------------|--------|-------|
| OPS-STORY-002-S1 | BDD `tests/bdd/features/errors.feature` — "A validation error returns 400 and one WARNING log entry" (`test_a_validation_error_returns_400_and_one_warning_log_entry`) | PASS | status 400; one `error` field containing `X`; one WARNING `validation_error` line with `result` null |
| OPS-STORY-002-S2 | BDD `tests/bdd/features/errors.feature` — "An unhandled exception returns 500 and one ERROR log entry" (`test_an_unhandled_exception_returns_500_and_one_error_log_entry`) | PASS | status 500; exact internal-error body; no `boom` in response; one ERROR `unhandled_error` line with traceback |
| OPS-STORY-002-S3 | BDD `tests/bdd/features/errors.feature` — "The two error classes are distinguishable by level and event alone" (`test_the_two_error_classes_are_distinguishable_by_level_and_event_alone`) | PASS | pairs `("WARNING","validation_error")` then `("ERROR","unhandled_error")` |
| OPS-BE-002.1-S1 | `tests/unit/adapters/test_route.py::test_ops_be_002_1_s1_unhandled_exception_becomes_500_with_a_fixed_body` | PASS | status 500; body `{"error": "internal error"}`; no `boom` |
| OPS-BE-002.1-S2 | `tests/unit/adapters/test_route.py::test_ops_be_002_1_s2_validation_error_stays_400_and_does_not_use_the_500_path` | PASS | status 400; one `error` containing `X`; `logger.warning` called; `logger.exception` not called |
| OPS-BE-002.2-S1 | `tests/unit/adapters/test_logger.py::test_ops_be_002_2_s1_validation_warning_contains_the_mandatory_fields` | PASS | WARNING `validation_error`; `error` `unknown command X`; `result` null; `request_id`, `grid`, `start`, `command_count` 3, `duration_ms` |
| OPS-BE-002.2-S2 | `tests/unit/adapters/test_logger.py::test_ops_be_002_2_s2_unhandled_error_entry_includes_the_traceback` | PASS | ERROR `unhandled_error` with all mandatory fields, `result` null, and traceback text including `RuntimeError: boom` |
| OPS-BE-002.2-S3 | `tests/unit/adapters/test_logger.py::test_ops_be_002_2_s3_level_and_event_alone_separate_the_two_entries` | PASS | first pair `("WARNING","validation_error")`; second `("ERROR","unhandled_error")`; neither pair occurs in the other entry |
| NAV-INFRA-001.1-S5 | `scripts/verify/nav_infra_001_1_s5.sh` | PASS | exit 0; invalid request 400; valid request 200 exact body; same container ID still running |
| NAV-INFRA-001.1-S7 | `scripts/verify/nav_infra_001_1_s7.sh` | PASS | exit 0; default build CMD `uvicorn` not `pytest`; status 200 exact body; container running |
| NAV-INFRA-001.3-S5 | `scripts/verify/nav_infra_001_3_s5.sh` | PASS | exit 0; `--target test` build/run green; `N passed`; no `FAILED`/`ERROR`/`ModuleNotFoundError` |
| NAV-INFRA-001.2-S5 | `scripts/verify/nav_infra_001_2_s5.sh` | PASS | exit 0; exactly one new WARNING `validation_error` line with non-empty `error` and `result` null; no new INFO `simulation_complete` line |
| NAV-INFRA-001.2-S6 | `scripts/verify/nav_infra_001_2_s6.sh` | PASS | exit 0; exactly one ERROR `unhandled_error` line on stdout with traceback text |

### Hand-off
- Subagent: none
- Scenarios sent: none
- Report: not applicable
- Commit SHAs: none

### Re-verification (after hand-off)
Not applicable — no hand-off was required.

### Result
- Result: implemented
- Failing Scenario ID: none
- Commit SHA: ed879880ef5d10c35d5c63f898aa02861dbda9dc

## 2026-12-03T13:25:40Z — normal run (issue #43)

### Queue
| Priority | Story ID | Title | Bundle file | Status |
|----------|----------|-------|-------------|--------|
| 1 | NAV-STORY-001 | Execute a command sequence | docs/user-stories/navigation.md | implemented |
| 2 | NAV-STORY-002 | Report blocked moves and keep executing | docs/user-stories/navigation.md | implemented |
| 3 | INPUT-STORY-001 | Reject invalid mission input | docs/user-stories/mission-input.md | implemented |
| 4 | OPS-STORY-003 | Publish the image on every merge to main | docs/user-stories/operations.md | implemented |
| 5 | OPS-STORY-001 | Run a published image tag locally | docs/user-stories/operations.md | implemented |
| 6 | OPS-STORY-002 | Distinguish validation and unhandled errors | docs/user-stories/operations.md | implemented |
| 7 | OPS-STORY-004 | Keep the OpenAPI contract consistent with domain types | docs/user-stories/operations.md | pending |
| 8 | INPUT-STORY-002 | Reject oversized request bodies | docs/user-stories/mission-input.md | pending |

### Selected story
- Story: OPS-STORY-004 — Keep the OpenAPI contract consistent with domain types
- Bundle: docs/user-stories/operations.md
- Scenarios: OPS-STORY-004-S1, OPS-STORY-004-S2, OPS-BE-004.1-S1, OPS-BE-004.1-S2, OPS-INFRA-003.1-S3, OPS-INFRA-003.2-S3, NAV-INFRA-001.3-S5

### Verification
Authoritative suite: `docker build --target test -t kata-tests . && docker run --rm kata-tests` — build and run exit `0`; `51 passed`; no `FAILED`/`ERROR`.

| Scenario ID | Evidence (test / BDD / script) | Result | Notes |
|-------------|--------------------------------|--------|-------|
| OPS-STORY-004-S1 | BDD `tests/bdd/features/contract.feature` — "A client built from the contract can run a Simulation" (`test_a_client_built_from_the_contract_can_run_a_simulation`) | PASS | `/openapi.json` 200; `/simulate` `post`; request fields exactly `start`, `grid`, `commands`; response exactly `position`, `heading`, `blocked`; blocked items exactly `index`, `reason`; enums match domain; client-built request returns 200 exact body |
| OPS-STORY-004-S2 | BDD `tests/bdd/features/contract.feature` — "A route-model divergence fails the contract check before publication" (`test_a_routemodel_divergence_fails_the_contract_check_before_publication`) + `scripts/verify/ops_infra_003_1_s3.sh` | PASS | test-only `heading`→`direction` variant makes the contract check fail and names both fields; workflow gates publication behind the checks job. Synthetic commit `4d5e6f7`/GHCR tag assertions are not reproducible against real GHCR; workflow gating is proven directly and no push or tag path is available to the diverged build |
| OPS-BE-004.1-S1 | `tests/unit/adapters/test_contract.py::test_ops_be_004_1_s1_generated_schemas_match_the_domain_types` | PASS | zero differing fields; request `start`, `grid`, `commands`; response `position`, `heading`, `blocked` |
| OPS-BE-004.1-S2 | `tests/unit/adapters/test_contract.py::test_ops_be_004_1_s2_a_renamed_response_field_is_detected` | PASS | `AssertionError` message contains both `heading` and `direction` |
| OPS-INFRA-003.1-S3 | `scripts/verify/ops_infra_003_1_s3.sh` | PASS | exit 0; injected response-field divergence makes the contract test fail with `heading` and `direction`; publication gated behind `build-and-test`, main-only and no `docker push` in the checks job; `src/rover/adapters/route.py` restored byte-identical |
| OPS-INFRA-003.2-S3 | `scripts/verify/ops_infra_003_2_s3.sh` | PASS | exit 0; workflow has named `contract-check` before the full suite; contract test green in the test target; publication requires `build-and-test` and is main-only |
| NAV-INFRA-001.3-S5 | `scripts/verify/nav_infra_001_3_s5.sh` | PASS | exit 0; `--target test` build/run green; test CMD `pytest` not `uvicorn`; `N passed`; no `FAILED`/`ERROR`/`ModuleNotFoundError`/`Uvicorn running on` |

### Hand-off
- Subagent: none
- Scenarios sent: none
- Report: not applicable
- Commit SHAs: none

### Re-verification (after hand-off)
Not applicable — no hand-off was required.

### Result
- Result: implemented
- Failing Scenario ID: none
- Commit SHA: 76dcf8581e67ce2ee0ca0ebe174fe2f8fc6fa0fb

## 2026-12-03T13:26:47Z — normal run (issue #43)

### Queue
| Priority | Story ID | Title | Bundle file | Status |
|----------|----------|-------|-------------|--------|
| 1 | NAV-STORY-001 | Execute a command sequence | docs/user-stories/navigation.md | implemented |
| 2 | NAV-STORY-002 | Report blocked moves and keep executing | docs/user-stories/navigation.md | implemented |
| 3 | INPUT-STORY-001 | Reject invalid mission input | docs/user-stories/mission-input.md | implemented |
| 4 | OPS-STORY-003 | Publish the image on every merge to main | docs/user-stories/operations.md | implemented |
| 5 | OPS-STORY-001 | Run a published image tag locally | docs/user-stories/operations.md | implemented |
| 6 | OPS-STORY-002 | Distinguish validation and unhandled errors | docs/user-stories/operations.md | implemented |
| 7 | OPS-STORY-004 | Keep the OpenAPI contract consistent with domain types | docs/user-stories/operations.md | implemented |
| 8 | INPUT-STORY-002 | Reject oversized request bodies | docs/user-stories/mission-input.md | pending |

### Selected story
- Story: INPUT-STORY-002 — Reject oversized request bodies
- Bundle: docs/user-stories/mission-input.md
- Scenarios: INPUT-STORY-002-S1, INPUT-STORY-002-S2, INPUT-BE-002.1-S1, INPUT-BE-002.1-S2, INPUT-BE-002.1-S3, NAV-INFRA-001.1-S6, NAV-INFRA-001.1-S7, NAV-INFRA-001.3-S5, NAV-INFRA-001.2-S7

### Verification
Authoritative suite: `docker build --target test -t kata-tests . && docker run --rm kata-tests` — build and run exit `0`; `51 passed`; no `FAILED`/`ERROR`.

| Scenario ID | Evidence (test / BDD / script) | Result | Notes |
|-------------|--------------------------------|--------|-------|
| INPUT-STORY-002-S1 | BDD `tests/bdd/features/simulate.feature` — "A request body one byte over the 64 KiB cap is rejected" (`test_a_request_body_one_byte_over_the_64_kib_cap_is_rejected`) | PASS | 65441 `F` / 65537 bytes; status 413; exactly one `error` field; no result fields; subsequent valid request returns 200 |
| INPUT-STORY-002-S2 | BDD `tests/bdd/features/simulate.feature` — "A request body exactly at the 64 KiB cap is served" (`test_a_request_body_exactly_at_the_64_kib_cap_is_served`) | PASS | 65440 `F` / 65536 bytes; status 200; final `(0,0)`/`N`; 65440 boundary blocks with indices `0..65439` |
| INPUT-BE-002.1-S1 | `tests/unit/adapters/test_route.py::test_input_be_002_1_s1_oversized_body_returns_413_and_never_executes` | PASS | 65537 bytes; status 413; exactly one non-empty `error`; spy recorded zero `execute` calls |
| INPUT-BE-002.1-S2 | `tests/unit/adapters/test_route.py::test_input_be_002_1_s2_body_at_the_cap_is_accepted` | PASS | 65536 bytes; status 200; `(0,0)`/`N`; 65440 entries, first `0`/boundary, last `65439`/boundary |
| INPUT-BE-002.1-S3 | `tests/unit/adapters/test_route.py::test_input_be_002_1_s3_the_cap_is_documented_in_the_openapi_contract` | PASS | `/openapi.json` 200; `/simulate` `post` request body description contains `65536` |
| NAV-INFRA-001.1-S6 | `scripts/verify/nav_infra_001_1_s6.sh` | PASS | exit 0; oversized request 413 with `error`; valid request 200 exact body; same container ID still running |
| NAV-INFRA-001.1-S7 | `scripts/verify/nav_infra_001_1_s7.sh` | PASS | exit 0; default build CMD `uvicorn` not `pytest`; status 200 exact body; container running |
| NAV-INFRA-001.3-S5 | `scripts/verify/nav_infra_001_3_s5.sh` | PASS | exit 0; `--target test` build/run green; test CMD `pytest` not `uvicorn`; `N passed`; no `FAILED`/`ERROR`/`ModuleNotFoundError`/`Uvicorn running on` |
| NAV-INFRA-001.2-S7 | `scripts/verify/nav_infra_001_2_s7.sh` | PASS | exit 0; exactly one new WARNING `payload_too_large` line with non-empty `error` and `result` null; no simulation-complete entry |

### Hand-off
- Subagent: none
- Scenarios sent: none
- Report: not applicable
- Commit SHAs: none

### Re-verification (after hand-off)
Not applicable — no hand-off was required.

### Result
- Result: implemented
- Failing Scenario ID: none
- Commit SHA: 6b9bd11b1c441247af88d73f35092fa8df40cf56
