import pytest

from rover.domain.model import (
    Grid,
    Heading,
    Position,
    SimulationRequest,
    ValidationError,
)
from rover.domain.validator import Validator


def test_input_be_001_1_s1_unknown_command_character_raises_validation_error():
    """INPUT-BE-001.1-S1"""
    # GIVEN
    request = SimulationRequest(
        start=Position(0, 0),
        heading=Heading.N,
        grid=Grid(width=3, height=3),
        commands="FLX",
    )
    validator = Validator()

    # WHEN
    with pytest.raises(ValidationError) as exc_info:
        validator.validate(request)

    # THEN
    assert exc_info.value.message
    assert "X" in exc_info.value.message


def test_input_be_001_1_s2_start_position_outside_the_grid_raises_validation_error():
    """INPUT-BE-001.1-S2"""
    # GIVEN
    request = SimulationRequest(
        start=Position(3, 0),
        heading=Heading.N,
        grid=Grid(width=3, height=3),
        commands="",
    )
    validator = Validator()

    # WHEN
    with pytest.raises(ValidationError) as exc_info:
        validator.validate(request)

    # THEN
    assert exc_info.value.message
