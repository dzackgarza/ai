# Plan: Evaluate adaptive constraint and PSD-direction generation for global exact certificates

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing computation guidance and applicable certificate/solver skills; existing Sage/Lean exact arithmetic and LP backend.
- Focused project-native recipe only for the chosen real solver/checker if needed.
- Research report: `docs/research/adaptive-global-certificates.md`.

## Design decisions

- Require a proved certificate criterion and complete separation/global-max proof before any numerical candidate becomes evidence.
- No universal claim that the combined scheme beats every method; compare specific solver experiments.

## Test boundary

Future focused checks use exact arithmetic/checker recipes and native Comparator on the exact target; solver statistics alone are secondary evidence, not acceptance.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
