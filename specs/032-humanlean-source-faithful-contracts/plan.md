# Plan: Incorporate source-faithful contracts and restricted proof integration into native workflows

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Native statement/proof models and checks: `scripts/lean_actions.py`, `scripts/lean_statement.py`, `scripts/prepare-lean-statement`, `spec-kit/workflows/research-plan.yml`, `spec-kit/workflows/research-task.yml`, `spec-kit/workflows/review.yml`, `spec-kit/workflows/review-policies/registry.json`, `spec-kit/workflows/research-review.py`.
- Extension and shared skills: `.specify/extensions/mathematical-research/workflows/formalization.yml`, `semantics.yml`, `exploration.yml`, `scripts/research.py`, `schemas/stages.json`, skills `research-formalize`, `research-semantics`, `research-reconstruct`, `research-sources`, `research-repair`, and `opencode/skills/mathematics/research/research.md` / references `statement-fidelity.md`.
- Publication via existing Literature Links/native evidence; report: `docs/research/humanlean-source-faithful-contracts.md`.

## Design decisions

- Integrate as a delta to existing native workflows/extension; test existing checks before replacing or strengthening them.
- Bind source-proof receipts only for source-proof objectives; ordinary theorem realization needs no redundant route review.
- Use existing checked exports/native Comparator; do not weaken the restricted axiom policy or add a second kernel/executor.

## Test boundary

Lightweight spec checks now; future implementation is accepted by existing focused parser/review/premise/Lean checks plus explicit adversarial mutation fixtures and the real companion specimens' native Comparator/independent review outcomes, not a JSON schema or broad suite alone.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
