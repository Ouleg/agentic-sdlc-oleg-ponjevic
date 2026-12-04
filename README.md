# Mars Rover Simulator

[![CI](https://github.com/Ouleg/agentic-sdlc-oleg-ponjevic/actions/workflows/ci.yml/badge.svg)](https://github.com/Ouleg/agentic-sdlc-oleg-ponjevic/actions/workflows/ci.yml)
[![Deploy Documentation](https://github.com/Ouleg/agentic-sdlc-oleg-ponjevic/actions/workflows/docs-deploy.yml/badge.svg)](https://github.com/Ouleg/agentic-sdlc-oleg-ponjevic/actions/workflows/docs-deploy.yml)

A stateless HTTP service and coding kata for driving a rover across a rectangular
grid with obstacles. Given a start position, a grid and a command string of
`F` (forward), `L` (turn left) and `R` (turn right), the simulator returns the
rover's final position and heading together with every move that was blocked by
an obstacle or the grid boundary.

The service is built with Python 3.12, FastAPI and Uvicorn, runs in Docker, and
is exercised by unit, BDD and container-level tests. The project also demonstrates
an AI-assisted SDLC: the architecture, requirements, CI/CD pipeline and TDD/BDD
implementation are driven by the agents defined in this repository.

## What the kata solves

A simulation request contains:

- a start position `(x, y)` and a heading `N`, `S`, `E` or `W`;
- a rectangular grid with zero or more obstacle positions;
- a command string made of `F`, `L` and `R`.

Commands are executed in order. `F` moves one cell in the current heading unless
the target cell is outside the grid or contains an obstacle. In that case the move
is skipped, recorded in `blocked` with its zero-based command index and the reason
`boundary` or `obstacle`, and the remaining commands still run. The response
contains the final position, final heading and the complete blocked-move list.

Invalid input is rejected before the simulation starts:

| Condition | HTTP response |
|-----------|---------------|
| Valid request | `200` with the simulation result |
| Unknown command character, start outside the grid, start on an obstacle, or empty grid | `400` with `{"error": "..."}` |
| Request body larger than 65,536 bytes (64 KiB) | `413` with `{"error": "..."}` |
| Unhandled server error | `500` with `{"error": "internal error"}` |

## Technology stack

- **Python 3.12** with dataclasses and type hints
- **FastAPI** and **Uvicorn** for the HTTP API
- **pytest** and **pytest-bdd** for unit and executable-specification tests
- **Docker** and **Docker Compose** for the local runtime and test image
- **GitHub Actions** for CI, publishing and documentation deployment
- **GitHub Container Registry (GHCR)** for published images
- **Sphinx** with MyST Markdown for the project documentation

## Architecture overview

The code follows a hexagonal (ports-and-adapters) design:

- The **pure domain core** contains no web, Docker or I/O dependencies:
  - `Validator` enforces the input rules;
  - `Navigator` applies a single `F`, `L` or `R` command and reports blocked moves;
  - `CommandExecutor` runs the full command list and accumulates the result.
- The **FastAPI route adapter** maps `POST /simulate` JSON to domain types, applies
  the 64 KiB body cap before deserialisation, maps validation failures to `400`,
  and serialises the result.
- The **JSON logger adapter** writes one structured entry per request to stdout
  (`INFO` for a completed simulation, `WARNING` for validation or oversized-body
  errors, `ERROR` for unhandled exceptions), readable with `docker logs`.

The application is stateless: every request carries its complete simulation input,
and no database, session or cache is used. The generated OpenAPI document is
available at `/openapi.json`, and a CI contract check keeps it aligned with the
domain types.

See the [arc42 architecture documentation](https://ouleg.github.io/agentic-sdlc-oleg-ponjevic/architecture/01-introduction-and-goals.html)
for requirements, building blocks, runtime scenarios, deployment, ADRs and quality
requirements.

## Quick start

Build the runtime image and start the service:

```bash
docker build -t mars-rover . && docker run --rm -p 127.0.0.1:8000:8000 mars-rover
```

In another terminal, send a simulation request:

```bash
curl -s -X POST http://127.0.0.1:8000/simulate \
  -H 'Content-Type: application/json' \
  -d '{"start":{"x":0,"y":0,"heading":"N"},"grid":{"width":5,"height":5,"obstacles":[]},"commands":"FFRFF"}'
```

The response is:

```json
{"position":{"x":2,"y":2},"heading":"E","blocked":[]}
```

The same service is defined in `docker-compose.yml`:

```bash
docker compose up --build
```

To run the published image instead of a local build:

```bash
docker run --rm -p 127.0.0.1:8000:8000 ghcr.io/ouleg/agentic-sdlc-oleg-ponjevic:latest
```

The API also exposes `GET /openapi.json` and the interactive FastAPI documentation
at `/docs`.

## Running tests

Run the full authoritative suite in the Docker test target:

```bash
docker build --target test -t kata-tests . && docker run --rm kata-tests
```

The test suite includes domain unit tests, adapter tests, BDD feature scenarios
and infrastructure/workflow checks. Scenario-level verification scripts live in
`scripts/verify/` and can be run from the repository root, for example:

```bash
bash scripts/verify/nav_infra_001_3_s5.sh
```

Some verification scripts start Docker Compose services or pull published GHCR
images, so Docker must be available. A few accept environment variables such as
`PR` when they inspect a specific pull-request run.

Install and run the pre-commit hooks:

```bash
pip install pre-commit
pre-commit install
pre-commit install --hook-type commit-msg
pre-commit run --all-files
```

The configured hooks cover formatting, linting, security scanning, secret
detection, commit-message format, PlantUML validation and the Docker test suite.

## CI/CD

The **CI** workflow runs on pushes and pull requests:

1. Build the Docker test image.
2. Run the OpenAPI contract check.
3. Run the full pytest/pytest-bdd suite in the container.
4. Build the runtime image without pushing it.

On a merge to `main`, the publish job waits for those checks and then builds,
pushes and smoke-tests the runtime image. Images are published to GHCR with both
the commit SHA and `latest` tags.

The **Deploy Documentation** workflow builds the Sphinx site and deploys it to
GitHub Pages whenever `README.md` or files under `docs/` change on `main`.

Live documentation: <https://ouleg.github.io/agentic-sdlc-oleg-ponjevic/>

## Project structure

```text
.
├── .github/workflows/   CI, GHCR publishing and Sphinx-to-GitHub-Pages workflows
├── .kiro/agents/        Kiro CLI agents for Git, architecture, requirements, CI/CD and TDD/BDD
├── .opencode/agents/    OpenCode agents, including the story orchestrator and TDD/BDD implementer
├── .pi/prompts/         Pi agent prompt definitions for the module workflows
├── docs/                arc42 chapters, user stories, process log and Sphinx configuration
├── scripts/
│   ├── hooks/           pre-commit hooks for Docker tests, commit messages and PlantUML
│   └── verify/          Scenario-level verification scripts
├── src/rover/
│   ├── domain/          Pure domain model, Validator, Navigator and CommandExecutor
│   └── adapters/        FastAPI route adapter and structured JSON logger adapter
└── tests/
    ├── bdd/             pytest-bdd feature files and step definitions
    ├── unit/            Domain, adapter and workflow unit tests
    └── test_smoke.py    Package smoke tests
```

## Development workflow

The project is developed module by module with specialised AI agents:

- **Git agent** — creates GitHub issues, branches and pull requests.
- **Architecture agent** — writes the arc42 documentation and PlantUML C4 diagrams.
- **Requirements agent** — derives user stories from the architecture using DDD and
  Pareto prioritisation.
- **CI/CD agent** — generates the Dockerfile and GitHub Actions workflows.
- **TDD/BDD agent** — implements each scenario with strict RED-GREEN-REFACTOR
  discipline, one test at a time and one commit per GREEN scenario.
- **Story orchestrator** — builds the prioritised story queue, verifies every
  scenario, hands RED or missing work to the TDD/BDD agent, and records the run in
  `docs/process/orchestrator-run-log.md`.

The resulting user stories and acceptance criteria are in `docs/user-stories/`,
while the executable specifications live in `tests/bdd/features/`.

## Course Progress

- [x] Module 1: Git — workflow agent
- [x] Module 2: Software Architecture — arc42 design agent
- [x] Module 3: Software Requirements — user story derivation agent
- [x] Module 4: CI/CD — deployment pipeline agent
- [x] Module 5: TDD/BDD — multi-agent test system
- [x] Module 6: Final Project — individual kata using all agents

## Author

Oleg Ponjević ([@Ouleg](https://github.com/Ouleg))

## License

Released under the [MIT License](https://github.com/Ouleg/agentic-sdlc-oleg-ponjevic/blob/main/LICENSE).
