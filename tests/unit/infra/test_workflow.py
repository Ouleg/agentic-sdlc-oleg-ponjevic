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
