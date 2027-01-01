---
name: "speckit-tasks"
description: "Use when an approved Spec Kit design needs a dependency-ordered plan with explicit acceptance evidence and budgets."
compatibility: "Requires the shared Lean speckit command and native workflow."
metadata:
  author: "github-spec-kit"
  source: "spec-kit/workflows/formal/Feature.lean"
---

# Assign tasks to units

Apply [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] as mandatory
constraints. Follow [[speckit-specify/records|Spec Kit records]] for the
current assignment, native gate, data sources, extension hooks and report.

## Mathematical tasks

Generate mathematical tasks only in the native `research-plan` statement-definition
workflow, using [[speckit-specify/SKILL#mathematical-specifications|speckit-specify]]
and the actual authorized task order.

- Cover the whole assigned result and retain existing task IDs and ownership.
  Complete semantic definitions and compile literal `P` in the statement workflow.
  Reference the exact committed declarations in `~/gitclones/lean-categories` from
  the task record and native binding. Other repositories keep references.
- A proof/disproof task consumes that fixed `P` and its fixed semantic dependencies.
  Its output is a directly checked proof of `P` or `¬ P`. Use the actual native
  checker command discovered in the statement workflow, for the bound result.
  Preserve independent kernel replay with native
  Lake's `--paranoid` option and the original assignment's applicable editorial,
  consumer and external delivery obligations after the mathematical check.
- Keep task order and dependencies in the existing feature artifacts. The proof
  workflow consumes the completed producer's `P` and has no return to planning.
  Auxiliary lemmas and experiments may concern other statements. Task acceptance
  still requires a checked term of `P` or `¬ P`.

## Task plan

Run `speckit setup-tasks`. Fill its `TEMPLATE` at `TASKS` using the
[plan schema](../../../spec-kit/schemas/plan.v1.schema.json). Preserve the
exact feature, workflow, issue, requirements and design milestones.

- Give each task its `id`, `description`, requirement IDs, direct
  `prerequisites`, `acceptance` and `expected_evidence`. Use local task IDs
  or `{issue, task}` references for external prerequisites. Keep existing IDs
  and preserve a commissioned `execution_order`. Order dependencies before
  their consumers. Never encode a dependency in descriptive text.
- For every atomic Git unit supply its `id`, `milestone_id`, declared
  repository-relative `paths`, ordered `task_ids` and numeric `budget_hours`.
  Assign each task once. Keep units within a few hours. Split oversized
  results while preserving acceptance. Declare applicable `agent_class`,
  `focused_preparation`, task `token_budget` and artifact paths explicitly.
- Order by user outcomes and real prerequisites. Connect the first journey to
  real data before optional tuning. Identify who observes each result, which
  inputs and failures it covers, and what would falsify it. Put executable
  acceptance in `checks`, an array of command groups. Each group contains
  ordered `{command, expected}` records with expected output lines and runs
  in its own shell. Keep proof obligations in Lean.
- Record formalization searches and any open unit brief in their typed fields.
  Use `speckit cut` for a structured cut of elaborated declaration inputs.
  Never edit the plan to record a delivery.

Run `speckit validate PATH_TO_PLAN` and
`speckit prerequisites --require-spec --require-tasks` before submitting.
Compare coverage, order, path ownership, budgets and evidence with the whole
assignment. After the planning checkpoint use `speckit next specs/FEATURE`
for committed readiness.
