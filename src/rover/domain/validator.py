"""Validator: enforces FR-7 input checks (Ch. 5.2, Ch. 8.1, ADR-003)."""

from rover.domain.model import Command, SimulationRequest, ValidationError

_ALLOWED_COMMANDS = {"F", "L", "R"}


class Validator:
    def validate(self, request: SimulationRequest) -> None:
        start = request.start
        grid = request.grid
        if not (0 <= start.x < grid.width and 0 <= start.y < grid.height):
            raise ValidationError(
                f"start position ({start.x}, {start.y}) is outside the grid"
            )
        if start in grid.obstacles:
            raise ValidationError(
                f"start position ({start.x}, {start.y}) is on an obstacle"
            )
        # The commands may be the raw Command String (validated before parsing)
        # or an already-parsed Command List; both carry the F/L/R characters.
        for command in request.commands:
            character = command.value if isinstance(command, Command) else command
            if character not in _ALLOWED_COMMANDS:
                raise ValidationError(f"unknown command character {character!r}")
