# Plan: Evaluate effective singularity-analysis tail bounds for P-recursive positivity proofs

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `opencode/skills/mathematics/research/research.md`, `references/computation.md`, `computer-algebra-patterns.md`; existing scout/diagnose guidance.
- Existing Sage container/ore_algebra if warranted and native Lean formalization; focused recipe only if repeated use justifies it.
- Research report: `docs/research/precursive-positivity-tail-bounds.md`.

## Design decisions

- Require prove the recurrence, analytic/operator applicability and tail; CAS balls alone are discovery unless bridged/formally certified.
- Keep the method conditional and route-specific; never substitute eventual positivity or a related geometric claim.

## Test boundary

Future focused checks reproduce the applicability/remainder controls in the Sage container and use native Lean/Comparator for the selected statement; acceptance is all indices of the original statement, not a CAS run.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
