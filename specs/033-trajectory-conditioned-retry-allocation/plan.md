# Plan: Evaluate trajectory-conditioned retry allocation within a fixed proof assignment

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `spec-kit/workflows/research-task.yml` (`solve-mathematical-task`, `diagnose-attempt`) and `opencode/skills/mathematics/research/research.md`.
- Existing candidate/scout/attempt artifacts and upstream maintained replay tools for any experiment; no new scheduler/database.
- Research report: `docs/research/trajectory-conditioned-retry-allocation.md`.

## Design decisions

- Start with instruction-level diagnosis-driven allocation before any fitted statistical model.
- Treat information-gathering as distinct from resampling; never use scores as acceptance.

## Test boundary

Future focused workflow checks apply only to an adopted change; research acceptance is independently verified original P/Not P on real assignments and total resource measurement, not simulator metrics alone.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
