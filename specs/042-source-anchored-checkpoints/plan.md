# Plan: Evaluate source-anchored mathematical checkpoint extraction against scope and status drift

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing mathematical-research protocol `spec-kit/extensions/mathematical-research/references/protocol.md`, research skills and native `spec-kit/workflows/research-task.yml`/`openmath-orchestrator.yml` checkpoint/resume boundaries.
- Frozen run-owned artifacts and authorized existing retrieval; optional offline checker/recipe only if actual failures warrant.
- Research report: `docs/research/source-anchored-checkpoints.md`.

## Design decisions

- Use checkpoints as indexes to actual artifacts; source overlap is a lead, not implication.
- Keep new conjectures as proposals rather than deleting them or promoting them to facts.

## Test boundary

Future focused checks validate objective reference identity/completeness only; mathematical acceptance is independently verified unchanged P/Not P or substantive checkpoint obligations on real assignments, not summary metrics or plumbing tests.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
