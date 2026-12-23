# Plan: Evaluate decomposed Farkas interpolants as reusable exact mathematical proof interfaces

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `opencode/skills/mathematics/research/research.md` proof-discovery guidance and `references/computation.md`; existing solver skill/tooling.
- Existing OpenSMT/interpolation tooling and Lean/native proof acceptance; focused recipe only if warranted.
- Research report: `docs/research/farkas-interpolant-interfaces.md`.

## Design decisions

- Compare same-refutation extracted interfaces separately from end-to-end solver proof search.
- Keep decomposition optional and reusable-interface oriented; never require strongest projection.

## Test boundary

Future focused checks use the small exact illustration/upstream regression and native Lean/native proof on a real assignment; solver success or inequality count is not acceptance.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
