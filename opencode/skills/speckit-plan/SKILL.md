---
name: "speckit-plan"
description: "Use when a Spec Kit feature needs design decisions and milestones before task allocation."
compatibility: "Requires the shared Lean speckit command and native workflow."
metadata:
  author: "github-spec-kit"
  source: "spec-kit/workflows/formal/Feature.lean"
---

# Plan delivery

Apply [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] as mandatory
constraints. Follow [[speckit-specify/records|Spec Kit records]] for the
current assignment, native gate, data sources, extension hooks and report.

## Mathematical planning

Use this skill for mathematics only within the native `research-plan`
statement-definition workflow. Load the full source and formal declarations required
by [[speckit-specify/SKILL#mathematical-specifications|speckit-specify]].

- Plan and complete the source reading, library reuse, semantic definitions and
  statement compilation needed to output literal `P`. Discover the actual upstream
  tools and native checker commands here. Record their concrete invocations in the
  existing plan or validation guide. Do not invent unavailable commands or wrappers.
- Keep owned Lean in `~/gitclones/lean-categories`. Other repositories reference its
  exact statement commit, modules and declarations. Reference these in the structured
  plan and keep the definitions in Lean.
- Resolve missing definitions and failed statement checks before the statement
  workflow completes. Preserve every obligation in the assigned source. Bind the
  completed `P`, its semantic definitions and dependencies as the immutable input
  to the separate `research-task` proof/disproof workflow.
- Proof/disproof does not invoke this skill, revise this plan's statement authority
  or return to statement formalization. Its checked output must have type `P` or
  `¬ P` for the exact input. A different proposition does not resolve that task.
- Retain the original assignment's applicable editorial, consumer and external
  delivery requirements after the native proof check. Keep independent kernel
  replay in that check. Use native Lake's `--paranoid` option.

## Software planning

Use `speckit setup-plan` and its `TEMPLATE`. Write `speckit.design.v1` to
`IMPL_PLAN`. Follow [Software planning decisions](../../../spec-kit/workflows/README.md#software-planning-decisions).
Cover retained plans and reuse the accepted product design and specification.

1. Map each journey from the actor and real inputs through trigger, steps and
   friction to a visible result. Explain which step motivates each feature.
2. Look first for a complete solution in the owner's tools, platform and
   comparable products. Identify reusable parts, unnecessary work, sources
   and comparable measurements. For visual work inspect relevant premium iOS
   screens and record captures or links, states, hierarchy and feedback.
3. For each decision give the `issue`, `choice` and `evidence`. Check actual
   data against its schema. Assign parsing, state, persistence and presentation
   to owners. Record types, units, identifiers, nullability, contracts and
   the cost of any new dependencies. Resolve decisions that block real inputs.
4. Order milestones from the smallest working path with real data to full
   coverage. Give each an `id`, `title`, `deliverable`, `inspect`,
   `acceptance_cmd` and numeric `budget_hours`. Deliver within two days per
   milestone. Schedule tuning against measured need. Give each acceptance
   claim evidence that would fail if the real user journey failed.

Use `speckit setup-tasks` to check the design before the next planning gate.
