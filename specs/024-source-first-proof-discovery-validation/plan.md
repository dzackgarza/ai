# Plan: Validate source-first proof discovery on real mathematical assignments

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Inspection evidence: real native `research-plan` statement run directories and native `research-task` proof run directories with their `scout.md`, `attempts.md`, source context and receipts; no new artifact format is required beyond a concise report.
- If the inspection warrants change: `opencode/skills/mathematics/research/research.md` and existing gates in `spec-kit/workflows/research-plan.yml` or `research-task.yml`, with `just pin-research-blobs` and existing focused workflow checks.
- Report owner: `docs/research/source-first-proof-discovery-validation.md` (or the owning issue record) summarizing the two real runs and the decision; link actual run artifacts rather than copying logs.

## Design decisions

- The old `specs/003` FR-007/T004 evidence contract is corrected: statement evidence uses statement artifacts; proof evidence requires an actual obstruction run.
- Candidate methods in the comments are not converted into an experiment backlog; any observed need becomes a separate authorized work unit.
- No new workflow stage or search service is introduced.

## Test boundary

Future execution runs the existing focused workflow checks only if a change is made (`just test-research-task-workflow <case>` and `just pin-research-blobs`); acceptance for #51 is the real-assignment inspection and mathematical evidence, not a broad suite or new synthetic apparatus.

## Order

T001 grounds the source/transcript evidence and inspects or selects the fixed real mathematical assignment/run with baseline controls. T002 applies the minimal change only if the evidence warrants it and records the real mathematical outcome; no code is implemented now.
