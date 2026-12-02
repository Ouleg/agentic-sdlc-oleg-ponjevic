"""FastAPI Route Adapter: JSON request/response mapping (Ch. 5.2, ADR-007)."""

import time
from collections.abc import Callable
from dataclasses import replace
from typing import Annotated, Any
from uuid import uuid4

from fastapi import APIRouter, Body, Request
from fastapi.responses import JSONResponse, Response
from fastapi.routing import APIRoute
from pydantic import BaseModel, Field

from rover.adapters.logger import LoggerAdapter
from rover.domain.executor import CommandExecutor
from rover.domain.model import (
    BlockedReason,
    Command,
    Grid,
    Heading,
    Position,
    SimulationRequest,
    ValidationError,
)
from rover.domain.validator import Validator

MAX_BODY_BYTES = 65536

_executor = CommandExecutor()
_validator = Validator()
_logger = LoggerAdapter()


class BodySizeLimitedRoute(APIRoute):
    """Reject oversized bodies before FastAPI deserialises the JSON (ADR-010)."""

    def get_route_handler(self) -> Callable[[Request], Any]:
        original_handler = super().get_route_handler()

        async def body_size_limited_handler(request: Request) -> Response:
            started_at = time.perf_counter()
            raw_body = await request.body()
            if len(raw_body) > MAX_BODY_BYTES:
                request_id = str(uuid4())
                message = f"request body exceeds {MAX_BODY_BYTES} bytes"
                _logger.log_payload_too_large(
                    request_id=request_id,
                    error=message,
                    duration_ms=(time.perf_counter() - started_at) * 1000,
                )
                return JSONResponse(status_code=413, content={"error": message})
            return await original_handler(request)

        return body_size_limited_handler


router = APIRouter(route_class=BodySizeLimitedRoute)


class PositionPayload(BaseModel):
    x: int
    y: int


class StartPayload(PositionPayload):
    heading: Heading


class GridPayload(BaseModel):
    width: int
    height: int
    obstacles: list[PositionPayload] = Field(default_factory=list)


class SimulationRequestPayload(BaseModel):
    start: StartPayload
    grid: GridPayload
    commands: str


class BlockedMovePayload(BaseModel):
    index: int
    reason: BlockedReason


class SimulationResultPayload(BaseModel):
    position: PositionPayload
    heading: Heading
    blocked: list[BlockedMovePayload]


@router.post("/simulate", response_model=SimulationResultPayload)
def simulate(
    payload: Annotated[
        SimulationRequestPayload,
        Body(
            description=(
                "Simulation Request. The request body is limited to "
                f"{MAX_BODY_BYTES} bytes (64 KiB, MAX_BODY_BYTES); larger "
                "bodies are rejected with HTTP 413."
            ),
        ),
    ],
) -> SimulationResultPayload | JSONResponse:
    started_at = time.perf_counter()
    request_id = str(uuid4())
    # Validate the raw Command String before it is parsed into Command values, so
    # an unknown character raises ValidationError instead of failing deserialisation.
    request = SimulationRequest(
        start=Position(x=payload.start.x, y=payload.start.y),
        heading=payload.start.heading,
        grid=Grid(
            width=payload.grid.width,
            height=payload.grid.height,
            obstacles=frozenset(
                Position(x=obstacle.x, y=obstacle.y)
                for obstacle in payload.grid.obstacles
            ),
        ),
        commands=payload.commands,
    )
    try:
        _validator.validate(request)
    except ValidationError as exc:
        _logger.log_validation_error(
            request_id=request_id,
            grid=request.grid,
            start=request.start,
            heading=request.heading,
            command_count=len(payload.commands),
            error=exc.message,
            duration_ms=(time.perf_counter() - started_at) * 1000,
        )
        return JSONResponse(status_code=400, content={"error": exc.message})

    execution_request = replace(
        request, commands=[Command(character) for character in payload.commands]
    )
    try:
        result = _executor.execute(execution_request)
    except Exception as exc:
        _logger.log_unhandled_error(
            request_id=request_id,
            grid=request.grid,
            start=request.start,
            heading=request.heading,
            command_count=len(execution_request.commands),
            error=str(exc),
            duration_ms=(time.perf_counter() - started_at) * 1000,
        )
        return JSONResponse(status_code=500, content={"error": "internal error"})
    _logger.log_simulation_complete(
        request_id=request_id,
        grid=execution_request.grid,
        start=execution_request.start,
        heading=execution_request.heading,
        command_count=len(execution_request.commands),
        result=result,
        duration_ms=(time.perf_counter() - started_at) * 1000,
    )
    return SimulationResultPayload(
        position=PositionPayload(x=result.position.x, y=result.position.y),
        heading=result.heading,
        blocked=[
            BlockedMovePayload(index=move.index, reason=move.reason)
            for move in result.blocked
        ],
    )
