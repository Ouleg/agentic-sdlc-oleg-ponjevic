import io
import json
import logging
import sys

import pytest
from fastapi.testclient import TestClient
from pytest_bdd import given, parsers, scenarios, then, when

from rover.adapters import route as route_module
from rover.adapters.logger import LoggerAdapter
from rover.main import app

scenarios("features/errors.feature")

INVALID_BODY = {
    "start": {"x": 0, "y": 0, "heading": "N"},
    "grid": {"width": 3, "height": 3, "obstacles": []},
    "commands": "FFX",
}
VALID_BODY = {**INVALID_BODY, "commands": "F"}


def _json_lines(stream):
    return [
        json.loads(line)
        for line in stream.getvalue().splitlines()
        if line.strip().startswith("{")
    ]


@pytest.fixture
def client():
    return TestClient(app, raise_server_exceptions=False)


@pytest.fixture
def context():
    return {}


@pytest.fixture
def captured_log(monkeypatch):
    stream = io.StringIO()
    rover_logger = logging.getLogger("rover")
    saved_handlers = rover_logger.handlers[:]
    saved_propagate = rover_logger.propagate
    monkeypatch.setattr(sys, "stdout", stream)
    adapter = LoggerAdapter()
    monkeypatch.setattr(route_module, "_logger", adapter)
    try:
        yield stream
    finally:
        rover_logger.handlers = saved_handlers
        rover_logger.propagate = saved_propagate


@given("the Rover Service runs for error handling with a captured log")
def rover_runs_with_captured_log(client, captured_log, context):
    context["log"] = captured_log


@when("I post an invalid command request and read the captured log")
def post_invalid(client, context):
    context["response"] = client.post("/simulate", json=INVALID_BODY)


@given(
    parsers.parse('the Command Executor is replaced by a stub that raises "{message}"')
)
def executor_raises(monkeypatch, message):
    class BoomExecutor:
        def execute(self, request):
            raise RuntimeError(message)

    monkeypatch.setattr(route_module, "_executor", BoomExecutor())


@when("I post a valid command request")
def post_valid(client, context):
    context["response"] = client.post("/simulate", json=VALID_BODY)


@when("I process one validation-error request and one unhandled-exception request")
def process_both(client, monkeypatch, context):
    context["response"] = client.post("/simulate", json=INVALID_BODY)

    class BoomExecutor:
        def execute(self, request):
            raise RuntimeError("boom")

    monkeypatch.setattr(route_module, "_executor", BoomExecutor())
    context["error_response"] = client.post("/simulate", json=VALID_BODY)


@then(parsers.parse("the error response status is {status:d}"))
def error_response_status(context, status):
    assert context["response"].status_code == status


@then(parsers.parse('the error response has exactly one field containing "{text}"'))
def error_response_has_one_field(context, text):
    body = context["response"].json()
    assert set(body.keys()) == {"error"}
    assert text in body["error"]


@then("the captured log has exactly one JSON line")
def captured_log_has_one_line(context):
    assert len(_json_lines(context["log"])) == 1


@then(
    parsers.parse(
        'the log line has level "{level}" and event "{event}" with result null'
    )
)
def log_line_level_and_event(context, level, event):
    lines = _json_lines(context["log"])
    assert len(lines) == 1
    entry = lines[0]
    assert entry["level"] == level
    assert entry["event"] == event
    assert entry["result"] is None


@then("the error response body is exactly the internal error body")
def error_response_is_fixed_body(context):
    assert context["response"].json() == {"error": "internal error"}


@then(parsers.parse('the error response body does not contain "{text}"'))
def error_response_leaks_nothing(context, text):
    assert text not in context["response"].text


@then(parsers.parse('the log line contains the traceback for "{message}"'))
def log_line_contains_traceback(context, message):
    output = context["log"].getvalue()
    assert "Traceback (most recent call last)" in output
    assert f"RuntimeError: {message}" in output


@then(
    'the level and event pairs are ("WARNING", "validation_error") and '
    '("ERROR", "unhandled_error") in that order'
)
def level_and_event_pairs(context):
    pairs = [(entry["level"], entry["event"]) for entry in _json_lines(context["log"])]
    assert pairs == [("WARNING", "validation_error"), ("ERROR", "unhandled_error")]
