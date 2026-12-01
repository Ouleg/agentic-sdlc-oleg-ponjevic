from fastapi.testclient import TestClient

from rover.adapters import route as route_module
from rover.main import app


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
