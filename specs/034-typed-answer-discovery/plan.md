# Plan: Evaluate typed answer discovery with immutable correctness relations for value questions

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing statement producer workflow `spec-kit/workflows/research-plan.yml` and `opencode/skills/mathematics/research/research.md` / references `statement-fidelity.md`.
- Existing proof workflow `spec-kit/workflows/research-task.yml`, `scripts/lean_actions.py` and independent review; existing publication/delivery.
- Research report: `docs/research/typed-answer-discovery.md`.

## Design decisions

- Prefer the existing existential-P assembly when source-faithful; do not create a new language extension.
- Accept only a complete source-faithful answer and certificate; existence alone is not determination.

## Test boundary

Future focused checks use existing statement/proof/review checks and exact #1044 replay only as calibration; acceptance is real source-faithful complete answers with native proof and independent review, not workflow tests.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
