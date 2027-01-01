---
name: "speckit-analyze"
description: "Use when reviewing an existing Spec Kit specification, design, requirements review and task plan for consistency before execution."
compatibility: "Requires the shared Lean speckit command and native workflow."
metadata:
  author: "github-spec-kit"
  source: "spec-kit/workflows/formal/Feature.lean"
---

# Analyze the plan

Apply [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] as mandatory
constraints. Follow [[speckit-specify/records|Spec Kit records]] for the
current assignment, native gate, data sources, extension hooks and report.

## Independent consistency review

Run `speckit prerequisites --require-spec --require-tasks --include-tasks`
for the exact feature. Require the requirements review when its gate applies.
Check `speckit validate PATH_TO_PLAN`. If the bundle is invalid, use
`--paths-only` to locate the affected fields and report the conflict.
Keep the subject and every source read-only.

Compare the whole assignment and governing constraints with the requirements,
scenarios, design, decisions, milestones, assessments and tasks. Trace every
requested result to an observable outcome, owning unit, prerequisites and
evidence. Flag missing coverage, duplicate or conflicting ownership, invented
scope, circular dependencies, vague acceptance and inconsistent budgets.
Check real data, comparable baselines, user-visible journeys, reusable
solutions and the order of delivered outcomes. A proxy that can succeed while
the actual outcome fails is insufficient.

Identify each finding by the relevant record, field and stable ID. Include
severity, concrete evidence, violated rule, consequence and the smallest
correction at the owning gate. Use the native review form and its exact
subject revision. Return an explicit clean disposition only with full coverage.
An independent reader cannot edit records or start a new review.
