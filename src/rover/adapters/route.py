"""FastAPI Route Adapter: JSON request/response mapping (Ch. 5.2, ADR-007)."""

import time
from dataclasses import replace
from uuid import uuid4

from fastapi import APIRouter
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

from rover.adapters.logger import LoggerAdapter
from rover.domain.executor import CommandExecutor
from rover.domain.model import (
    Command,
    Grid,
    Heading,
    Position,
    SimulationRequest,
    ValidationError,
)
from rover.domain.validator import Validator

router = APIRouter()
_executor = CommandExecutor()
_validator = Validator()
_logger = LoggerAdapter()


class PositionPayload(BaseModel):
    x: int
    y: int


class StartPayload(PositionPayload):
    heading: str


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
    reason: str


class SimulationResultPayload(BaseModel):
    position: PositionPayload
    heading: str
    blocked: list[BlockedMovePayload]


@router.post("/simulate", response_model=SimulationResultPayload)
def simulate(
    payload: SimulationRequestPayload,
) -> SimulationResultPayload | JSONResponse:
    started_at = time.perf_counter()
    request_id = str(uuid4())
    # Validate the raw Command String before it is parsed into Command values, so
    # an unknown character raises ValidationError instead of failing deserialisation.
    request = SimulationRequest(
        start=Position(x=payload.start.x, y=payload.start.y),
        heading=Heading(payload.start.heading),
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
    result = _executor.execute(execution_request)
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
        heading=result.heading.value,
        blocked=[
            BlockedMovePayload(index=move.index, reason=move.reason)
            for move in result.blocked
        ],
    )
