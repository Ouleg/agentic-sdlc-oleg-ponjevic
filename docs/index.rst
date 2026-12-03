Mars Rover Simulator Documentation
==================================

A stateless HTTP service that simulates a Mars rover on a rectangular grid with
obstacles: it takes a start position, a grid and a command string, and returns
the final position, heading and every blocked move. Built with an AI-assisted,
test-driven workflow (Agentic SDLC course).

.. toctree::
   :maxdepth: 2
   :caption: Overview:

   README

.. toctree::
   :maxdepth: 2
   :caption: Architecture:

   architecture/01-introduction-and-goals
   architecture/02-constraints
   architecture/03-context-and-scope
   architecture/04-solution-strategy
   architecture/05-building-block-view
   architecture/06-runtime-view
   architecture/07-deployment-view
   architecture/08-cross-cutting-concepts
   architecture/09-architecture-decisions
   architecture/10-quality-requirements
   architecture/11-risks-and-technical-debts
   architecture/12-glossary

.. toctree::
   :maxdepth: 2
   :caption: User Stories:

   user-stories/README
   user-stories/navigation
   user-stories/mission-input
   user-stories/operations

.. toctree::
   :maxdepth: 2
   :caption: Process:

   process/orchestrator-run-log

Indices and tables
==================

* :ref:`genindex`
* :ref:`search`
