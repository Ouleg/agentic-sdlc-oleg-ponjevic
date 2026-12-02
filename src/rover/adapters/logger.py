"""Logger Adapter: one structured JSON entry per request (Ch. 5.2, ADR-005)."""

import json
import logging
import sys

from rover.domain.model import Grid, Heading, Position, SimulationResult


def _grid_summary(grid: Grid) -> dict[str, int]:
    return {
        "width": grid.width,
        "height": grid.height,
        "obstacle_count": len(grid.obstacles),
    }


def _start_summary(start: Position, heading: Heading) -> dict[str, int | str]:
    return {"x": start.x, "y": start.y, "heading": heading.value}


class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        payload = record.msg
        if record.exc_info:
            payload = {**payload, "traceback": self.formatException(record.exc_info)}
        return json.dumps(payload)


class LoggerAdapter:
    def __init__(self) -> None:
        self._logger = logging.getLogger("rover")
        self._logger.setLevel(logging.INFO)
        handler = logging.StreamHandler(sys.stdout)
        handler.setFormatter(JsonFormatter())
        self._logger.handlers = [handler]
        self._logger.propagate = False

    def log_simulation_complete(
        self,
        request_id: str,
        grid: Grid,
        start: Position,
        heading: Heading,
        command_count: int,
        result: SimulationResult,
        duration_ms: float,
    ) -> None:
        self._logger.info(
            {
                "level": "INFO",
                "event": "simulation_complete",
                "request_id": request_id,
                "grid": _grid_summary(grid),
                "start": _start_summary(start, heading),
                "command_count": command_count,
                "result": {
                    "x": result.position.x,
                    "y": result.position.y,
                    "heading": result.heading.value,
                    "blocked_count": len(result.blocked),
                },
                "error": None,
                "duration_ms": duration_ms,
            }
        )

    def log_validation_error(
        self,
        request_id: str,
        grid: Grid,
        start: Position,
        heading: Heading,
        command_count: int,
        error: str,
        duration_ms: float,
    ) -> None:
        self._logger.warning(
            {
                "level": "WARNING",
                "event": "validation_error",
                "request_id": request_id,
                "grid": _grid_summary(grid),
                "start": _start_summary(start, heading),
                "command_count": command_count,
                "result": None,
                "error": error,
                "duration_ms": duration_ms,
            }
        )

    def log_unhandled_error(
        self,
        request_id: str,
        grid: Grid,
        start: Position,
        heading: Heading,
        command_count: int,
        error: str,
        duration_ms: float,
    ) -> None:
        self._logger.error(
            {
                "level": "ERROR",
                "event": "unhandled_error",
                "request_id": request_id,
                "grid": _grid_summary(grid),
                "start": _start_summary(start, heading),
                "command_count": command_count,
                "result": None,
                "error": error,
                "duration_ms": duration_ms,
            },
            exc_info=True,
        )

    def log_payload_too_large(
        self,
        request_id: str,
        error: str,
        duration_ms: float,
    ) -> None:
        # The body is rejected before deserialisation, so grid, start and
        # command_count cannot be known and are omitted (Ch. 8.1, ADR-010).
        self._logger.warning(
            {
                "level": "WARNING",
                "event": "payload_too_large",
                "request_id": request_id,
                "result": None,
                "error": error,
                "duration_ms": duration_ms,
            }
        )
