# Plan: Evaluate error-tolerant modular reconstruction of exact rational certificate data

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `opencode/skills/mathematics/research/references/computation.md` and `computer-algebra-patterns.md`; Sage/Singular/Hecke/Nemo existing interfaces.
- Existing formalization workflow and certificate export; no new CRT library.
- Research report: `docs/research/modular-rational-reconstruction.md`.

## Design decisions

- Treat modular reconstruction as discovery followed by mandatory characteristic-zero verification.
- Require ambient-ring map checks for normalization and non-starvation in retry selection.

## Test boundary

Future focused checks use Example 5.12/injected-prime controls and exact verification recipes; acceptance is the complete original mathematical result and certificate, not modular agreement or CAS success.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
