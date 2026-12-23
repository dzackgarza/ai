# Plan: Execute the episodic proof-search comparison with a supported arm-binding interface

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Experimental instructions and report: `docs/episodic-proof-search.md` (the path named by `specs/010`), existing proof run scratch directories, and the native statement/proof bindings.
- Conditional adoption only: `spec-kit/workflows/research-task.yml` (`solve-mathematical-task`, `diagnose-attempt`) and existing proof execution skill(s), with `just pin-research-blobs`.
- Reuse existing Lean/Comparator tooling and focused checks; no new scheduler, database, hook, or production queue.

## Design decisions

- Define and validate the concrete arm-binding/resource-accounting interface before running the comparison; do not assume the native loop can host two counters.
- Keep the basic mechanism first; population selection remains conditional.
- Comments about route context, dependency profiles, shared witnesses, replay and case-split normalization are candidate evidence within FR-002/FR-006, not new closure conditions.

## Test boundary

Future execution runs existing focused proof/workflow tests only for any implementation change (`just test-research-task-workflow <case>`, `just pin-research-blobs`); research acceptance is real Comparator results and independent examination, not broad suites or synthetic workflow tests.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
