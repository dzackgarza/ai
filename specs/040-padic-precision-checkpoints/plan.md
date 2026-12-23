# Plan: Evaluate correlation-preserving p-adic computation checkpoints and precision certificates

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `opencode/skills/mathematics/research/references/computation.md` and `opencode/skills/mathematics/computation/sagemath/sagemath.md`.
- Actual Sage version/lattice_precision APIs and existing exact arithmetic/Lean formalization; focused recipe only if warranted.
- Research report: `docs/research/padic-precision-checkpoints.md`.

## Design decisions

- Preserve joint uncertainty/correlations, not marginal coordinate balls.
- Prefer replay or exact state export with justified enclosure; never assume a printed precision is a mathematical certificate.

## Test boundary

Future focused checks run in the existing reproducible Sage environment on the explicit controls and any selected real obligation; acceptance is the original local arithmetic claim and exact certificate, not a toy round-trip.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
