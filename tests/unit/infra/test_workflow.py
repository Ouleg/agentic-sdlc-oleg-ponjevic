"""Workflow contract: publication is gated behind the checks/tests (OPS-STORY-003)."""

from pathlib import Path

import yaml

WORKFLOW_PATH = Path(__file__).resolve().parents[3] / ".github/workflows/ci.yml"


def load_workflow(path=WORKFLOW_PATH):
    document = yaml.safe_load(path.read_text())
    # PyYAML resolves the YAML 1.1 boolean `on` to True; normalise the key.
    if True in document and "on" not in document:
        document["on"] = document.pop(True)
    return document


def _runs(job):
    return "\n".join(step.get("run", "") for step in job.get("steps", []))


def _names(job):
    return [step.get("name", "") for step in job.get("steps", [])]


def _needs(job):
    needs = job.get("needs", [])
    return [needs] if isinstance(needs, str) else list(needs)


def test_ops_infra_003_1_s1_a_pull_request_run_checks_and_builds_but_never_publishes():
    """OPS-INFRA-003.1-S1"""
    # GIVEN
    workflow = load_workflow()

    # WHEN
    push_trigger = workflow["on"]["push"]
    build_job = workflow["jobs"]["build-and-test"]
    build_commands = _runs(build_job)
    build_steps = _names(build_job)

    # THEN
    # Every merge to main starts the pipeline, so the push trigger has no path filter.
    assert "paths" not in push_trigger

    # Stages 1-4: the contract check and the full suite run in the test image.
    assert "docker build --target test" in build_commands
    assert "contract-check" in build_steps
    assert "Run tests in container" in build_steps

    # Stage 5 build check: the runtime image is built, but never pushed on a PR.
    assert "docker build" in build_commands
    assert "github.sha" in build_commands
    assert "docker push" not in build_commands

    # Publication is a separate job, restricted to a push to main and gated on the
    # checks and tests job.
    assert "publish" in workflow["jobs"]
    publish_job = workflow["jobs"]["publish"]
    assert publish_job["if"] == (
        "github.event_name == 'push' && github.ref == 'refs/heads/main'"
    )
    assert "build-and-test" in _needs(publish_job)


def test_ops_infra_003_1_s2_a_merge_run_logs_in_and_pushes_both_image_tags():
    """OPS-INFRA-003.1-S2"""
    # GIVEN
    workflow = load_workflow()

    # WHEN
    publish_job = workflow["jobs"]["publish"]
    commands = _runs(publish_job)

    # THEN
    # The image lives in the lowercase GHCR path for this repository.
    assert workflow["env"]["IMAGE_NAME"] == "ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic"

    # It logs in with the automatic GITHUB_TOKEN, never a long-lived credential.
    assert "docker login ghcr.io" in commands
    assert "secrets.GITHUB_TOKEN" in commands

    # Both the immutable commit tag and latest are pushed.
    assert "docker push" in commands
    assert "github.sha" in commands
    assert ":latest" in commands

    # Only the publish job may write packages; the default stays read-only.
    assert workflow["permissions"] == {"contents": "read"}
    assert publish_job["permissions"]["packages"] == "write"

    # No cloud credentials, SAM or IAM configuration anywhere in the publish step.
    for forbidden in ("aws", "sam", "cloudformation", "iam"):
        assert forbidden not in commands.lower()


def test_ops_infra_003_2_s2_the_published_image_is_smoke_tested_after_pushing():
    """OPS-INFRA-003.2-S2"""
    # GIVEN
    workflow = load_workflow()

    # WHEN
    publish_job = workflow["jobs"]["publish"]
    steps = publish_job["steps"]
    step_names = [step.get("name", "") for step in steps]
    commands = _runs(publish_job)

    # THEN
    # The smoke test runs after the push and starts the freshly pushed commit tag.
    assert step_names.index("Push image tags") < step_names.index(
        "Smoke test published image"
    )
    assert "docker run" in commands
    assert "github.sha" in commands

    # It posts the NAV-STORY-001-S1 request and asserts the exact response body.
    assert "-X POST" in commands
    assert "/simulate" in commands
    assert '{"position":{"x":2,"y":2},"heading":"E","blocked":[]}' in commands


def test_ops_infra_003_2_s1_a_failing_test_blocks_publication():
    """OPS-INFRA-003.2-S1"""
    # GIVEN
    workflow = load_workflow()

    # WHEN
    publish_job = workflow["jobs"]["publish"]
    build_job = workflow["jobs"]["build-and-test"]
    build_commands = _runs(build_job)

    # THEN
    # Publication depends on the unit/contract test job, so a failure there means
    # the publish job is skipped and no tag is pushed.
    assert "build-and-test" in _needs(publish_job)
    assert "always()" not in publish_job.get("if", "")

    # No step can swallow a failure or force publication anyway.
    for step in build_job["steps"]:
        assert step.get("continue-on-error") is not True
        assert not step.get("if")

    # The commit tag is pushed only by the gated publish job, never here.
    assert "docker push" not in build_commands
