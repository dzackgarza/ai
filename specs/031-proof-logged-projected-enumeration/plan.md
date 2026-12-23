# Plan: Evaluate proof-logged projected enumeration for exact finite mathematical classifications

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing solver/computation guidance: `opencode/skills/mathematics/research/references/computation.md` and applicable solver skill.
- Existing Sage/Z3/Lean workflow and pinned proof-logging checker; focused recipe only if needed.
- Research report: `docs/research/proof-logged-projected-enumeration.md`.

## Design decisions

- Preserve the mathematical object set, not encoding/auxiliary multiplicity.
- Separate existence-preserving symmetry pruning from certified orbit/count arguments.

## Test boundary

Future focused checks use the pinned checker on small and real OPB/PBP artifacts and existing workflow checks; acceptance is the original classification/count and implication, not a partial enumeration or checker smoke test.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
