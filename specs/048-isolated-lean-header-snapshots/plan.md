# Plan: Evaluate isolated Lean header snapshots for repeated proof attempts

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `.specify/extensions/mathematical-research/skills/research-formalize/SKILL.md`, `formalization.yml`, `opencode/skills/lean4/skills/lean4/references/lean-lsp-server.md`, `scripts/lean_actions.py`.
- Stock Lean header snapshot flags and existing wrapper only with the safety corrections; focused optional Just recipe if warranted; no new scheduler/stage.
- Research report: `docs/research/isolated-lean-header-snapshots.md`.

## Design decisions

- Share only immutable header environment under one trusted producer; never share proof state or accept cached final proof evidence.
- Reject unsafe option/key/dependency/concurrency behavior and fall back to ordinary Lean on uncertainty.

## Test boundary

Future focused checks use the pinned Lean environment, adversarial option/dependency/concurrency controls and native Comparator on the completed result; no broad suite or timing-only success.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
