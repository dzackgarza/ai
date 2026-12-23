# Plan: Evaluate symbolic quantitative parameters and proved feasibility constraints for long arguments

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `opencode/skills/mathematics/research/research.md` proof-discovery/statement guidance and `references/computation.md`; applicable native mathematical research prompt.
- Existing Lean/Sage tools; no new solver or parameter database.
- Research report: `docs/research/symbolic-quantitative-parameters.md`.

## Design decisions

- Parameterize auxiliary choices only; keep original problem parameters immutable.
- Keep the technique conditional in existing guidance without adding a stage.

## Test boundary

Future lightweight check uses existing Lean replay/statement check on the exact Carleson or selected target and focused workflow checks for any prose change; mathematical acceptance is complete original result with kernel/Comparator, not auxiliary constraint satisfaction.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
