"""E2E: the generated OpenAPI contract matches the domain types (OPS-STORY-004)."""

from dataclasses import fields
from pathlib import Path
from typing import get_args

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from pydantic import BaseModel
from pytest_bdd import given, scenarios, then, when

from rover.adapters.route import (
    BlockedMovePayload,
    PositionPayload,
    SimulationRequestPayload,
)
from rover.domain.model import (
    BlockedMove,
    Command,
    Grid,
    Heading,
    Position,
    SimulationRequest,
    SimulationResult,
)
from rover.main import app

scenarios("features/contract.feature")


def _resolve(document, node):
    while isinstance(node, dict) and "$ref" in node:
        name = node["$ref"].rsplit("/", 1)[-1]
        node = document["components"]["schemas"][name]
    return node


def _fields(schema):
    return set(schema["properties"].keys())


def _enum_values(document, node):
    return set(_resolve(document, node).get("enum", []))


def _domain_reason_values():
    reason_field = next(
        field for field in fields(BlockedMove) if field.name == "reason"
    )
    return set(get_args(reason_field.type))


def _contract_mismatches(document):
    operation = document["paths"]["/simulate"]["post"]
    response_schema = _resolve(
        document, operation["responses"]["200"]["content"]["application/json"]["schema"]
    )
    expected = {field.name for field in fields(SimulationResult)}
    actual = _fields(response_schema)
    if actual == expected:
        return []
    return [
        f"response fields differ: missing {sorted(expected - actual)}, "
        f"unexpected {sorted(actual - expected)}"
    ]


class _DirectionResultPayload(BaseModel):
    """Test-only route response model that renames `heading` to `direction`."""

    position: PositionPayload
    direction: str
    blocked: list[BlockedMovePayload]


def _diverged_app() -> FastAPI:
    variant = FastAPI()

    @variant.post("/simulate", response_model=_DirectionResultPayload)
    def _simulate(payload: SimulationRequestPayload) -> _DirectionResultPayload:
        raise NotImplementedError

    return variant


@pytest.fixture
def client():
    return TestClient(app)


@pytest.fixture
def context():
    return {}


@given("the Rover Service publishes a generated OpenAPI contract")
def rover_serves_contract(client):
    assert client is not None


@when("I fetch and resolve the OpenAPI contract for simulation")
def fetch_and_resolve(client, context):
    response = client.get("/openapi.json")
    context["contract_response"] = response
    document = response.json()
    context["document"] = document
    operation = document["paths"]["/simulate"]["post"]
    context["operation"] = operation
    request = _resolve(
        document, operation["requestBody"]["content"]["application/json"]["schema"]
    )
    response_schema = _resolve(
        document, operation["responses"]["200"]["content"]["application/json"]["schema"]
    )
    context["request_schema"] = request
    context["response_schema"] = response_schema
    context["start_schema"] = _resolve(document, request["properties"]["start"])
    blocked = _resolve(document, response_schema["properties"]["blocked"])
    context["blocked_item_schema"] = _resolve(document, blocked["items"])


@then("the OpenAPI request returns status 200")
def openapi_returns_200(context):
    assert context["contract_response"].status_code == 200


@then("the contract describes a post operation on /simulate")
def contract_describes_post(context):
    assert "post" in context["document"]["paths"]["/simulate"]
    assert context["operation"]["operationId"]


@then("the contract request fields are exactly start, grid and commands")
def contract_request_fields(context):
    expected = {field.name for field in fields(SimulationRequest)} - {"heading"}
    assert _fields(context["request_schema"]) == expected


@then("the contract response fields are exactly position, heading and blocked")
def contract_response_fields(context):
    expected = {field.name for field in fields(SimulationResult)}
    assert _fields(context["response_schema"]) == expected


@then("the contract blocked move fields are exactly index and reason")
def contract_blocked_fields(context):
    expected = {field.name for field in fields(BlockedMove)}
    assert _fields(context["blocked_item_schema"]) == expected


@then("the contract heading values equal the domain heading values")
def contract_heading_values(context):
    expected = {heading.value for heading in Heading}
    document = context["document"]
    start_heading = context["start_schema"]["properties"]["heading"]
    response_heading = context["response_schema"]["properties"]["heading"]
    assert _enum_values(document, start_heading) == expected
    assert _enum_values(document, response_heading) == expected


@then("the contract reason values equal the domain blocked reason values")
def contract_reason_values(context):
    reason = context["blocked_item_schema"]["properties"]["reason"]
    assert _enum_values(context["document"], reason) == _domain_reason_values()


@then("a client built from the contract computes the NAV-STORY-001-S1 result")
def client_from_contract_runs(client, context):
    request_fields = _fields(context["request_schema"])
    grid = Grid(width=5, height=5)
    start = Position(x=0, y=0)
    body = {
        "start": {"x": start.x, "y": start.y, "heading": Heading.N.value},
        "grid": {"width": grid.width, "height": grid.height, "obstacles": []},
        "commands": "".join(
            command.value
            for command in (Command.F, Command.F, Command.R, Command.F, Command.F)
        ),
    }
    assert set(body) == request_fields

    response = client.post("/simulate", json=body)

    assert response.status_code == 200
    assert response.json() == {
        "position": {"x": 2, "y": 2},
        "heading": Heading.E.value,
        "blocked": [],
    }


@given(
    "a test-only route adapter variant renames the response field heading to direction"
)
def a_diverged_route_variant(context):
    context["variant_app"] = _diverged_app()


@when("the contract check runs against that variant")
def run_contract_check_against_variant(context):
    document = TestClient(context["variant_app"]).get("/openapi.json").json()
    context["check_failures"] = _contract_mismatches(document)


@then("the contract check exits with a non-zero result")
def contract_check_exits_non_zero(context):
    assert context["check_failures"]


@then("the contract check failure names both heading and direction")
def contract_check_names_both(context):
    failures = context["check_failures"]
    assert any("heading" in message and "direction" in message for message in failures)


@then(
    "the workflow runs the contract check before the full test stage and gates "
    "publication behind a main-only job"
)
def workflow_runs_contract_check_before_publication():
    workflow_path = Path(__file__).resolve().parents[2] / ".github/workflows/ci.yml"
    workflow = workflow_path.read_text()
    assert workflow.index("name: contract-check") < workflow.index(
        "name: Run tests in container"
    )

    # Publication is a separate job, only on a push to main, after the checks pass.
    assert (
        "if: github.event_name == 'push' && github.ref == 'refs/heads/main'" in workflow
    )
    assert "needs: build-and-test" in workflow

    # The checks and tests job itself never pushes an image.
    build_and_test_job = workflow.split("publish:", 1)[0]
    assert "docker push" not in build_and_test_job
