# Plan: Evaluate solver-derived theory hints reconstructed as native proof source

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `.specify/extensions/mathematical-research/skills/research-formalize/SKILL.md`, `.specify/extensions/mathematical-research/workflows/formalization.yml`, `research-repair/SKILL.md` and native `scripts/lean_actions.py`/Comparator.
- Maintained hint-producing solver/QuerySMT only as discovery if compatible with exact pinned version; no new translation/reconstruction engine.
- Research report: `docs/research/solver-hint-reconstruction.md`.

## Design decisions

- Keep solver/hint machinery strictly on the discovery side; final proof source must be fully reconstructed native proof.
- Prefer existing native tactics when they already solve the goal; do not adopt an instrumented fork just to follow the method.

## Test boundary

Future focused checks use the pinned Lean/Comparator and axiom inspection on reconstructed source plus real assignment outcomes; an admitted tactic or workflow test is not acceptance.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
