# Plan: Evaluate certified dynamic-programming frontiers and backward support propagation

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `opencode/skills/mathematics/research/references/computation.md`, `.specify/extensions/mathematical-research/skills/research-explore/SKILL.md`, `research-controls/SKILL.md` and exploration workflow.
- Existing CSLib/VeriPB/DP solver and native Lean/Comparator; focused recipe only if reusable operation requires it.
- Research report: `docs/research/certified-dp-frontiers.md`.

## Design decisions

- Use exact states for support queries; dominance/relaxed states only when consumer target permits.
- Certify the original PB/mathematical problem, not just a DP program or checker on a different formula.

## Test boundary

Future focused checks use the pinned checker on the original formula and the negative controls, plus native Lean/Comparator for the real target; proof-log volume alone is not evidence.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
