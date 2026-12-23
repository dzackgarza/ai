# Plan: Evaluate blind candidate-only Lean statement read-back before source-aware fidelity review

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing statement review workflow and policies: `spec-kit/workflows/research-plan.yml`, `spec-kit/workflows/review.yml`, `spec-kit/workflows/review-policies/registry.json`.
- Existing Lean inspection/extraction tooling and skills; a focused recipe only if current tools cannot extract type and definitions while stripping intent comments.
- Research notes/report: `docs/research/blind-statement-readback.md`.

## Design decisions

- Keep candidate-only read-back inside the existing independent review boundary, not as a separate approval chain.
- Do not manufacture a failure rate or reward disagreement; independent semantic fidelity judgment is required.

## Test boundary

No implementation is required before the research comparison. Any future workflow/tool change uses existing focused checks (`just pin-research-blobs`, `just test-research-task-workflow <case>`) and real statement evidence; no broad suite.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
