# Plan: Evaluate paired finite-closure and affine-infinity certificates for exact group presentations

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing exploration/formalization skills (`.specify/extensions/mathematical-research/skills/research-explore/SKILL.md`, `research-formalize/SKILL.md`) and Mathlib/GAP existing APIs.
- Pinned/adapted Lean checker in the relevant research repository; local reproducibility recipe only if needed; native Comparator/restricted-axiom acceptance.
- Research report: `docs/research/group-presentation-certificates.md`.

## Design decisions

- Distinguish finite-image existence, finite presentation closure and infinite-order certificates; no branch failure is a verdict.
- Handle FAb and finite deduction-language limits by different sound mechanisms on the unchanged target.

## Test boundary

Future focused checks use the pinned checkers/GAP or Sage and native Comparator on the exact target; a real mathematical obligation is required, not checker unit tests or replay of solved examples.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
