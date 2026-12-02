"""Contract check: route models mirror the domain types (OPS-BE-004.1, RISK-02)."""

from dataclasses import fields
from typing import get_args

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from pydantic import BaseModel

from rover.adapters.route import (
    BlockedMovePayload,
    PositionPayload,
    SimulationRequestPayload,
)
from rover.domain.model import (
    BlockedMove,
    Grid,
    Heading,
    Position,
    SimulationRequest,
    SimulationResult,
)
from rover.main import app


def _resolve(document, node):
    while isinstance(node, dict) and "$ref" in node:
        name = node["$ref"].rsplit("/", 1)[-1]
        node = document["components"]["schemas"][name]
    return node


def _fields(schema):
    return set(schema["properties"].keys())


def _enum_values(document, node):
    return set(_resolve(document, node).get("enum", []))


def _simulate_schemas(document):
    operation = document["paths"]["/simulate"]["post"]
    request = _resolve(
        document, operation["requestBody"]["content"]["application/json"]["schema"]
    )
    response = _resolve(
        document, operation["responses"]["200"]["content"]["application/json"]["schema"]
    )
    return request, response


def _domain_reason_values():
    reason_field = next(
        field for field in fields(BlockedMove) if field.name == "reason"
    )
    return set(get_args(reason_field.type))


def _differing_fields(label, actual, expected):
    return (
        f"{label} fields differ: missing {sorted(expected - actual)}, "
        f"unexpected {sorted(actual - expected)}"
    )


def assert_contract_matches(document):
    """Assert the generated schemas mirror SimulationRequest and SimulationResult."""
    request, response = _simulate_schemas(document)

    # The wire request nests the Heading inside `start`, so `heading` is not top-level.
    expected_request = {field.name for field in fields(SimulationRequest)} - {"heading"}
    expected_response = {field.name for field in fields(SimulationResult)}
    assert _fields(request) == expected_request, _differing_fields(
        "request", _fields(request), expected_request
    )
    assert _fields(response) == expected_response, _differing_fields(
        "response", _fields(response), expected_response
    )

    start = _resolve(document, request["properties"]["start"])
    grid = _resolve(document, request["properties"]["grid"])
    position = _resolve(document, response["properties"]["position"])
    blocked = _resolve(document, response["properties"]["blocked"])
    blocked_item = _resolve(document, blocked["items"])

    assert _fields(start) == {field.name for field in fields(Position)} | {"heading"}
    assert _fields(grid) == {field.name for field in fields(Grid)}
    assert _fields(position) == {field.name for field in fields(Position)}
    assert _fields(blocked_item) == {field.name for field in fields(BlockedMove)}

    heading_values = {heading.value for heading in Heading}
    assert (
        _enum_values(document, start["properties"]["heading"]) == heading_values
    ), "request start.heading enum must equal the Heading enum values"
    assert (
        _enum_values(document, response["properties"]["heading"]) == heading_values
    ), "response heading enum must equal the Heading enum values"
    assert (
        _enum_values(document, blocked_item["properties"]["reason"])
        == _domain_reason_values()
    ), "blocked reason enum must equal the BlockedMove reason values"


def test_ops_be_004_1_s1_generated_schemas_match_the_domain_types():
    """OPS-BE-004.1-S1"""
    # GIVEN
    client = TestClient(app)

    # WHEN
    document = client.get("/openapi.json").json()
    assert_contract_matches(document)

    # THEN
    request, response = _simulate_schemas(document)
    assert _fields(request) == {"start", "grid", "commands"}
    assert _fields(response) == {"position", "heading", "blocked"}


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


def test_ops_be_004_1_s2_a_renamed_response_field_is_detected():
    """OPS-BE-004.1-S2"""
    # GIVEN
    document = TestClient(_diverged_app()).get("/openapi.json").json()

    # WHEN
    with pytest.raises(AssertionError) as excinfo:
        assert_contract_matches(document)

    # THEN
    message = str(excinfo.value)
    assert "heading" in message
    assert "direction" in message
