---
name: "speckit-clarify"
description: "Use when an existing Spec Kit requirement has a material ambiguity that affects scope, design or acceptance."
compatibility: "Requires the shared Lean speckit command and native workflow."
metadata:
  author: "github-spec-kit"
  source: "spec-kit/workflows/formal/Feature.lean"
---

# Clarify a feature

Apply [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] as mandatory
constraints. Follow [[speckit-specify/records|Spec Kit records]] for the
current assignment, native gate, data sources, extension hooks and report.

## Clarify a requirement

Locate the bound requirement in `FEATURE_SPEC`. Compare the assignment,
recorded scenarios, governing sources and existing decisions. Consider missing
outcomes, data ownership, boundaries, failures, dependencies, scale, privacy
and acceptance. Resolve what the available evidence establishes.

Rank remaining questions by impact on the result. Ask only when an owner
decision is necessary. Ask one concise question at a time, at most five in
this pass. Give a recommendation with a reason and distinct choices when
useful. Respect a request to stop. An unanswered question stays open.

After each decision update the actual requirement, its acceptance and affected
scenarios together. Append `{question, decision, source}` to `clarifications`
in `spec.json`. Retain provenance and remove contradictions. Check the revised
specification with `speckit setup-plan`. Identify dependent records needing
revision, preserving the authority of the current gate.
