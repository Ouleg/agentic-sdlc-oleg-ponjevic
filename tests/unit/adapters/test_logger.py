import io
import json
import sys

from rover.adapters.logger import LoggerAdapter
from rover.domain.model import Grid, Heading, Position


def _json_lines(stream):
    return [
        json.loads(line)
        for line in stream.getvalue().splitlines()
        if line.strip().startswith("{")
    ]


def test_ops_be_002_2_s1_validation_warning_contains_the_mandatory_fields(monkeypatch):
    """OPS-BE-002.2-S1"""
    # GIVEN
    stream = io.StringIO()
    monkeypatch.setattr(sys, "stdout", stream)
    adapter = LoggerAdapter()

    # WHEN
    adapter.log_validation_error(
        request_id="request-1",
        grid=Grid(width=3, height=3),
        start=Position(0, 0),
        heading=Heading.N,
        command_count=3,
        error="unknown command X",
        duration_ms=1.5,
    )

    # THEN
    lines = _json_lines(stream)
    assert len(lines) == 1
    entry = lines[0]
    assert entry["level"] == "WARNING"
    assert entry["event"] == "validation_error"
    assert entry["error"] == "unknown command X"
    assert entry["result"] is None
    assert entry["request_id"] == "request-1"
    assert entry["grid"] == {"width": 3, "height": 3, "obstacle_count": 0}
    assert entry["start"] == {"x": 0, "y": 0, "heading": "N"}
    assert entry["command_count"] == 3
    assert isinstance(entry["duration_ms"], int | float)


def test_ops_be_002_2_s2_unhandled_error_entry_includes_the_traceback(monkeypatch):
    """OPS-BE-002.2-S2"""
    # GIVEN
    stream = io.StringIO()
    monkeypatch.setattr(sys, "stdout", stream)
    adapter = LoggerAdapter()

    try:
        raise RuntimeError("boom")
    except RuntimeError:
        # WHEN
        adapter.log_unhandled_error(
            request_id="request-2",
            grid=Grid(width=3, height=3),
            start=Position(0, 0),
            heading=Heading.N,
            command_count=1,
            error="boom",
            duration_ms=2.0,
        )

    # THEN
    lines = _json_lines(stream)
    assert len(lines) == 1
    entry = lines[0]
    assert entry["level"] == "ERROR"
    assert entry["event"] == "unhandled_error"
    assert entry["result"] is None
    assert entry["request_id"] == "request-2"
    assert entry["grid"] == {"width": 3, "height": 3, "obstacle_count": 0}
    assert entry["start"] == {"x": 0, "y": 0, "heading": "N"}
    assert entry["command_count"] == 1
    assert isinstance(entry["duration_ms"], int | float)
    output = stream.getvalue()
    assert "Traceback (most recent call last)" in output
    assert "RuntimeError: boom" in output


def test_ops_be_002_2_s3_level_and_event_alone_separate_the_two_entries(monkeypatch):
    """OPS-BE-002.2-S3"""
    # GIVEN
    stream = io.StringIO()
    monkeypatch.setattr(sys, "stdout", stream)
    adapter = LoggerAdapter()
    adapter.log_validation_error(
        request_id="request-1",
        grid=Grid(width=3, height=3),
        start=Position(0, 0),
        heading=Heading.N,
        command_count=3,
        error="unknown command X",
        duration_ms=1.5,
    )
    try:
        raise RuntimeError("boom")
    except RuntimeError:
        adapter.log_unhandled_error(
            request_id="request-2",
            grid=Grid(width=3, height=3),
            start=Position(0, 0),
            heading=Heading.N,
            command_count=1,
            error="boom",
            duration_ms=2.0,
        )

    # WHEN
    pairs = [(entry["level"], entry["event"]) for entry in _json_lines(stream)]

    # THEN
    assert pairs == [("WARNING", "validation_error"), ("ERROR", "unhandled_error")]
    assert pairs[0] != pairs[1]
