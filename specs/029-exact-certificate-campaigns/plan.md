# Plan: Evaluate exact certificate campaigns with localized hard-case repair and speculative routes

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing computation guidance: `opencode/skills/mathematics/research/references/computation.md` and applicable solver/Lean skills.
- Run-owned mathematical case artifacts and existing job-array mechanisms; a focused Just recipe only if a real project needs the maintained checker/overlay merger.
- Research report: `docs/research/exact-certificate-campaigns.md`.

## Design decisions

- Local hard-case repair does not invalidate independent cases; only covered cases are retired.
- Speculative simplification has no authority to retire cases and is evaluated separately.

## Test boundary

Future focused checks may use a real campaign's independent checker and existing workflow tests; acceptance is mathematical coverage and certificates for the original theorem, not scheduler smoke tests or a broad suite.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
