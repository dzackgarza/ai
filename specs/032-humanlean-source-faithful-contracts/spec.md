# Feature Specification: Incorporate source-faithful contracts and restricted proof integration into native workflows

**Feature Directory**: `specs/032-humanlean-source-faithful-contracts`

**Issue**: [dzackgarza/ai#72](https://github.com/dzackgarza/ai/issues/72)

**Status**: Draft

**Input**: Issue #72 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

HumanLean's empirically useful mechanisms are source-faithful mathematical contracts, independently reviewed shared definitions/elaborated statements, and mechanically restricted proof authoring/integration. The native research programme already separates reviewed statement runs from fixed-proposition proof runs and owns state/transitions. The required outcome is a working enhancement of existing workflows, not a parallel orchestration system, new task ledger or policy prose. The investigation must derive one task-scoped contract from existing source/canonical statement records, enforce definition/scaffold fidelity, harden proof immutability against changed propositions/hidden dependencies/imports, make write scopes and trusted integration real, distinguish theorem realization from source-proof review, and publish checked correspondence through existing Literature Links/native evidence.

## User Scenarios & Testing

### User Story 1 - Derive and review the source-faithful contract before proof work (Priority: P1)

**Independent Test**: Use the native statement workflow and existing source records to freeze source meaning, definitions and premises before proof construction.

**Acceptance Scenarios**:

1. Given an authorized task and pinned source block(s), When the statement workflow runs, Then the task-scoped contract retains defining clauses, ambient objects, quantifiers, choices, hypotheses, results, source anchors, declaration identities and dependencies without a separately authored duplicate spec.
2. Given source-faithful definitions and a candidate statement, Then definition fidelity/scaffold acceptance and blind read-back (#55) enforce actual meaning and dependency boundaries; a missing definition returns to its owner and a changed proposition requires fresh review.
3. Given a genuine external premise, Then its quantified hypotheses correspond to a permitted external result and are bound in native reviewed artifacts; a source-internal step cannot become an assumption.

### User Story 2 - Enforce proof immutability, restricted write scope and trustworthy integration (Priority: P1)

**Independent Test**: Exercise the existing proof workflow and Lean/Comparator boundary against adversarial changes while preserving allowed local proof work.

**Acceptance Scenarios**:

1. Given a fixed approved elaborated proposition and canonical environment, When a proof worker runs, Then the approved proposition, hidden typeclass parameters, universes, shared definitions, imports and checker/config are read-only; only the assigned proof and legitimate technical helper outputs are writable and validated before integration.
2. Given a candidate that changes a hypothesis/conclusion, an imported definition under an unchanged name, adds a custom axiom through a helper, adds an unapproved definition, edits the checker or proves a different theorem, Then trusted integration rejects it; a valid canonical reuse/generalization and a sound alternate theorem-realization proof are accepted where appropriate.
3. Given a source-proof-mode assignment, Then the checked original substantive argument is reviewed independently before publication; a valid alternate proof of the same statement does not verify the assigned source proof, while an exact theorem-realization task needs no redundant route review.

### User Story 3 - Encode operative mathematical instructions at existing skill owners (Priority: P1)

**Independent Test**: Put durable A–F methodology in existing shared skills/references and have native workflows invoke it; keep detailed procedure out of duplicated YAML prose.

**Acceptance Scenarios**:

1. Given source analysis, definition selection, statement/premise construction, proof construction, independent review and correction, When roles execute, Then they receive the relevant source/mathematics without producer verdicts or hidden benchmark expectations and produce the actual source-faithful obligations.
2. Given a source correction, Then the actual false clause is established mathematically, repaired at its canonical owner and re-reviewed through the authorized statement workflow, not silently rewritten by the proof worker or reduced to a weaker target.

### Edge Cases

- No installable HumanLean orchestration release/license was verified; artifacts are evidence/reference, not a mandatory dependency.
- A parameterization or external axiom count is not a proof of source fidelity; a single assumption may encode the hardest mathematics.
- An ordinary Git worktree or chmod 0444 is not sufficient isolation under the same UID; enforce permissions/validation at the existing runner boundary.
- A proof worker's lemma-only helper restriction is for proof work; genuinely required constructions belong to their mathematical owner/definition task.
- Unresolved external dependencies cannot become assumptions; an exact theorem-realization proof does not verify the original proof chain.

## Requirements

- **FR-001**: Inspect actual HumanLean released artifacts/source/licenses and existing native workflow/Lean/extension mechanisms; reuse compatible components rather than reimplementing or requiring an unavailable release.
- **FR-002**: Derive one task-scoped source-faithful contract from existing source/canonical statement/source correspondence/dependencies (view-generated, not a duplicate manual spec), retaining complete original obligations and distinguishing theorem realization, source-proof verification and definition/construction work.
- **FR-003**: Enforce definition fidelity and scaffold acceptance before dependents; allow correct canonical generalizations/equivalents with mathematical comparison; do not encode a theorem about supplied data instead of constructing it; keep definition/statement owners authoritative.
- **FR-004**: Harden the proof/disproof immutability boundary (elaborated declarations, hidden typeclass params, universes, shared definition bodies, imports, dependencies, checker/config) and enforce restricted write scope/trusted integration using existing runner/Lean/Comparator tooling; reject unauthorized declarations/axioms/sorry/changed imports/checker; accept valid reuse/generalization.
- **FR-005**: Distinguish theorem realization from source-proof review; register source-proof review through existing review phases/policies and bind it to the exact checked candidate/source; preserve source dependencies as explicit reviewed external clauses where not formalized, with no unresolved internal step assumption and no custom axiom relaxation.
- **FR-006**: Route source defects/corrections through existing owner/review loop; publish checked correspondence via existing Literature Links/native evidence and reviewer-facing views without importing flat HumanLean layout or new database; do not add a parallel HumanLean workflow, ledger, stage, role or semantic hook.
- **FR-007**: Encode operative mathematical instructions A–F at existing skill/reference owners, invoked by existing workflow gates/roles; avoid duplicating long prose across YAML/registry/skills.
- **FR-008**: Exercise adversarial positive/negative fixtures and genuine companion specimens (`lean-categories#258`, `research#937`) comparing existing and changed workflow on same original obligations/pins/resources; verify fixed population, discharged obligations, native proof/refutation, correspondence review, duplicates, helpers, transitive assumptions, costs and attempts. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The native statement/proof/extension boundaries reject every listed adversarial mutation and accept valid reuse/generalization and sound theorem-realization proofs.
- **SC-002**: A genuine source-faithful demonstration on companion specimens records actual full mathematical outcomes, correspondence review, costs and attempts, not just policy checks or compilation.
- **SC-003**: All changes live in existing workflow/skill/tool owners and preserve immutable runs, P, Comparator restricted axioms and publication; no parallel HumanLean flow or new ledger is introduced.

## Assumptions

- Existing `research-plan.yml`, `research-task.yml`, mathematical-research extension, review policies and Literature Links are the integration owners.
- The initial HumanLean public website artifacts do not establish an installable orchestration release or license; inspect permissions before importing.
