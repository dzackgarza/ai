# Plan: Evaluate counter-witness learning for quantified mathematical searches

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `opencode/skills/mathematics/research/references/computation.md` and `computer-algebra-patterns.md`; applicable solver skills/tools.
- Maintained SMS/PySAT/SMT incremental solver and existing proof checker/native Lean workflow; focused recipe only if needed.
- Research report: `docs/research/counter-witness-learning.md`.

## Design decisions

- Distinguish learned necessary constraints for all solutions from complete-encoding blockers and symmetry breaking.
- Master UNSAT requires certificate replay over original formula plus justified advice and cube coverage.

## Test boundary

Future focused checks use a tractable instance and existing solver/proof checker; acceptance is the original theorem/classification with complete coverage and native verification, not witness counts or unit tests.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
