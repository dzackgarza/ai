---
name: "speckit-checklist"
description: "Use when a Spec Kit feature needs a structured assessment of requirement quality and outstanding findings."
compatibility: "Requires the shared Lean speckit command and native workflow."
metadata:
  author: "github-spec-kit"
  source: "spec-kit/workflows/formal/Feature.lean"
---

# Review the requirements

Apply [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] as mandatory
constraints. Follow [[speckit-specify/records|Spec Kit records]] for the
current assignment, native gate, data sources, extension hooks and report.

## Requirement quality

Run `speckit prerequisites --require-spec --template review-template`.
Use `TEMPLATE` to create `REVIEW`, or revise the existing record.
Keep the feature and complete current requirements. Preserve earlier findings
and their resolutions where still applicable.

Assess each requirement exactly once. Check the actor and outcome, precision,
source, consistency, observability, edge cases and dependencies. Call out
assumptions and scope gaps. This gate concerns the quality of the requirements.
A working implementation alone cannot resolve missing acceptance criteria.

For each `assessments` entry give its `requirement` ID, `status`
(`met`, `gap` or `open`) and specific `evidence`. For each finding supply
`requirement`, `severity` (`critical`, `high`, `medium` or `low`),
`description` and `resolution`. Leave the resolution empty while outstanding.
Send gaps to their owning gate. Require every assessment to be met and every
finding resolved before reporting `checked`. Confirm with
`speckit prerequisites --require-spec --require-review`.
