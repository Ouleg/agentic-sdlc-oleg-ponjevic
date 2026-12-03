# Orchestrator Run Log

Append-only log of `story-orchestrator` runs (issue #43). Each normal run records the
ordered story queue, the selected story, every verification and hand-off, the result and
the commit SHA. Dry-runs are read-only and never append an entry.

<!-- Entries are appended below by the story orchestrator. -->
