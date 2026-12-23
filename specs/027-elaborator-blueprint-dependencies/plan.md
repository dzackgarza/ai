# Plan: Evaluate elaborator-derived blueprint dependencies for source-proof formalization

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing Lean skills/tooling and run-owned scratch; a focused public Just recipe only if needed to expose LeanArchitect JSON or existing elaborator queries.
- Research report: `docs/research/elaborator-blueprint-dependencies.md`.
- Conditional implementation: existing Lean skill/recipe and workflow instructions only if evidence warrants, with `just pin-research-blobs`.

## Design decisions

- Treat the upstream graph as a projection to be measured, not a complete dependency graph.
- Keep proposed edges for unfinished sketches separate from verified proof dependencies.

## Test boundary

Future focused checks are the pinned Lean replay/extraction command and any added recipe plus `just pin-research-blobs`; mathematical acceptance is native Comparator on the exact targets and independent statement review, not a broad suite.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
