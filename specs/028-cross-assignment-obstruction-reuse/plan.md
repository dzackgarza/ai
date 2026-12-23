# Plan: Evaluate scoped reuse of evidence-backed mathematical obstructions across assignments

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `agent-memory` scope/query boundary, native run artifacts and `opencode/skills/mathematics/research/research.md`; conditional small changes to existing workflow prompts/skills.
- Research report: `docs/research/cross-assignment-obstruction-reuse.md`.

## Design decisions

- Keep transient mathematical state in existing run-owned artifacts; only durable evidence-backed lessons go through existing memory policy.
- Recall is a search aid with no authority over frozen P, checked reductions or Comparator.

## Test boundary

Future implementation checks use existing focused skill/workflow recipes; research acceptance is independent verification of original targets on real assignments, not retrieval counts or synthetic tests.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
