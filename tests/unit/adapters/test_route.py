import json

from fastapi.testclient import TestClient

from rover.adapters import route as route_module
from rover.main import app

MAX_BODY_BYTES = 65536
_COMMANDS_AT_CAP = 65440
_COMMANDS_OVER_CAP = 65441


def _canonical_body(commands, width=1, height=1):
    return json.dumps(
        {
            "start": {"x": 0, "y": 0, "heading": "N"},
            "grid": {"width": width, "height": height, "obstacles": []},
            "commands": commands,
        },
        separators=(",", ":"),
    ).encode("utf-8")


def test_ops_be_002_1_s2_validation_error_stays_400_and_does_not_use_the_500_path(
    monkeypatch,
):
    """OPS-BE-002.1-S2"""
    # GIVEN
    client = TestClient(app, raise_server_exceptions=False)

    class SpyLogger:
        def __init__(self):
            self.warnings = []
            self.exceptions = []

        def log_validation_error(self, **fields):
            self.warnings.append(fields)

        def log_unhandled_error(self, **fields):
            self.exceptions.append(fields)

    spy = SpyLogger()
    monkeypatch.setattr(route_module, "_logger", spy)

    # WHEN
    response = client.post(
        "/simulate",
        json={
            "start": {"x": 0, "y": 0, "heading": "N"},
            "grid": {"width": 3, "height": 3, "obstacles": []},
            "commands": "FFX",
        },
    )

    # THEN
    assert response.status_code == 400
    body = response.json()
    assert set(body.keys()) == {"error"}
    assert "X" in body["error"]
    assert len(spy.warnings) == 1
    assert "X" in spy.warnings[0]["error"]
    assert spy.exceptions == []


def test_ops_be_002_1_s1_unhandled_exception_becomes_500_with_a_fixed_body(monkeypatch):
    """OPS-BE-002.1-S1"""
    # GIVEN
    client = TestClient(app, raise_server_exceptions=False)

    class BoomExecutor:
        def execute(self, request):
            raise RuntimeError("boom")

    monkeypatch.setattr(route_module, "_executor", BoomExecutor())

    # WHEN
    response = client.post(
        "/simulate",
        json={
            "start": {"x": 0, "y": 0, "heading": "N"},
            "grid": {"width": 3, "height": 3, "obstacles": []},
            "commands": "F",
        },
    )

    # THEN
    assert response.status_code == 500
    assert response.json() == {"error": "internal error"}
    assert "boom" not in response.text


def test_input_be_002_1_s1_oversized_body_returns_413_and_never_executes(monkeypatch):
    """INPUT-BE-002.1-S1"""
    # GIVEN
    client = TestClient(app, raise_server_exceptions=False)

    class SpyExecutor:
        def __init__(self):
            self.calls = 0

        def execute(self, request):
            self.calls += 1
            raise AssertionError("execute must not be called for an oversized body")

    spy = SpyExecutor()
    monkeypatch.setattr(route_module, "_executor", spy)
    body = _canonical_body("F" * _COMMANDS_OVER_CAP)
    assert len(body) == MAX_BODY_BYTES + 1

    # WHEN
    response = client.post(
        "/simulate",
        content=body,
        headers={"Content-Type": "application/json"},
    )

    # THEN
    assert response.status_code == 413
    payload = response.json()
    assert set(payload.keys()) == {"error"}
    assert isinstance(payload["error"], str) and payload["error"]
    assert spy.calls == 0


def test_input_be_002_1_s2_body_at_the_cap_is_accepted():
    """INPUT-BE-002.1-S2"""
    # GIVEN
    client = TestClient(app)
    body = _canonical_body("F" * _COMMANDS_AT_CAP)
    assert len(body) == MAX_BODY_BYTES

    # WHEN
    response = client.post(
        "/simulate",
        content=body,
        headers={"Content-Type": "application/json"},
    )

    # THEN
    assert response.status_code == 200
    payload = response.json()
    assert payload["position"] == {"x": 0, "y": 0}
    assert payload["heading"] == "N"
    blocked = payload["blocked"]
    assert len(blocked) == _COMMANDS_AT_CAP
    assert blocked[0] == {"index": 0, "reason": "boundary"}
    assert blocked[-1] == {"index": _COMMANDS_AT_CAP - 1, "reason": "boundary"}
    assert [entry["index"] for entry in blocked] == list(range(_COMMANDS_AT_CAP))
    assert all(entry["reason"] == "boundary" for entry in blocked)


def test_input_be_002_1_s3_the_cap_is_documented_in_the_openapi_contract():
    """INPUT-BE-002.1-S3"""
    # GIVEN
    client = TestClient(app)

    # WHEN
    response = client.get("/openapi.json")

    # THEN
    assert response.status_code == 200
    document = response.json()
    post_operation = document["paths"]["/simulate"]["post"]
    assert "requestBody" in post_operation
    assert "65536" in json.dumps(post_operation["requestBody"])


def test_input_be_001_2_s1_invalid_command_returns_400_and_never_executes(monkeypatch):
    """INPUT-BE-001.2-S1"""
    # GIVEN
    client = TestClient(app, raise_server_exceptions=False)

    class SpyExecutor:
        def __init__(self):
            self.calls = 0

        def execute(self, request):
            self.calls += 1
            raise AssertionError("execute must not be called on invalid input")

    spy = SpyExecutor()
    monkeypatch.setattr(route_module, "_executor", spy)

    # WHEN
    response = client.post(
        "/simulate",
        json={
            "start": {"x": 0, "y": 0, "heading": "N"},
            "grid": {"width": 3, "height": 3, "obstacles": []},
            "commands": "FFX",
        },
    )

    # THEN
    assert response.status_code == 400
    body = response.json()
    assert set(body.keys()) == {"error"}
    assert isinstance(body["error"], str) and body["error"]
    assert "X" in body["error"]
    assert spy.calls == 0


def test_input_be_001_2_s2_start_position_outside_the_grid_returns_400():
    """INPUT-BE-001.2-S2"""
    # GIVEN
    client = TestClient(app)

    # WHEN
    response = client.post(
        "/simulate",
        json={
            "start": {"x": 3, "y": 0, "heading": "N"},
            "grid": {"width": 3, "height": 3, "obstacles": []},
            "commands": "F",
        },
    )

    # THEN
    assert response.status_code == 400
    body = response.json()
    assert set(body.keys()) == {"error"}
    assert isinstance(body["error"], str) and body["error"]


def test_input_be_001_2_s3_an_empty_grid_returns_400():
    """INPUT-BE-001.2-S3"""
    # GIVEN
    client = TestClient(app)

    # WHEN
    response = client.post(
        "/simulate",
        json={
            "start": {"x": 0, "y": 0, "heading": "N"},
            "grid": {"width": 0, "height": 5, "obstacles": []},
            "commands": "F",
        },
    )

    # THEN
    assert response.status_code == 400
    body = response.json()
    assert set(body.keys()) == {"error"}
    assert isinstance(body["error"], str) and body["error"]


def test_input_be_001_2_s4_an_empty_command_string_is_still_a_valid_request():
    """INPUT-BE-001.2-S4"""
    # GIVEN
    client = TestClient(app)

    # WHEN
    response = client.post(
        "/simulate",
        json={
            "start": {"x": 3, "y": 1, "heading": "W"},
            "grid": {"width": 5, "height": 5, "obstacles": []},
            "commands": "",
        },
    )

    # THEN
    assert response.status_code == 200
    assert response.json() == {
        "position": {"x": 3, "y": 1},
        "heading": "W",
        "blocked": [],
    }


def test_nav_be_001_3_s1_valid_request_returns_the_simulation_result_as_json():
    """NAV-BE-001.3-S1"""
    # GIVEN
    client = TestClient(app)

    # WHEN
    response = client.post(
        "/simulate",
        json={
            "start": {"x": 0, "y": 0, "heading": "N"},
            "grid": {"width": 5, "height": 5, "obstacles": []},
            "commands": "FFRFF",
        },
    )

    # THEN
    assert response.status_code == 200
    assert response.json() == {
        "position": {"x": 2, "y": 2},
        "heading": "E",
        "blocked": [],
    }


def test_nav_be_001_3_s2_the_endpoint_is_described_in_the_generated_openapi_contract():
    """NAV-BE-001.3-S2"""
    # GIVEN
    client = TestClient(app)

    # WHEN
    response = client.get("/openapi.json")

    # THEN
    assert response.status_code == 200
    assert "post" in response.json()["paths"]["/simulate"]
