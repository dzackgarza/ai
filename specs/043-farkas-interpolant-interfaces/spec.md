# Feature Specification: Evaluate decomposed Farkas interpolants as reusable exact mathematical proof interfaces

**Feature Directory**: `specs/043-farkas-interpolant-interfaces`

**Issue**: [dzackgarza/ai#95](https://github.com/dzackgarza/ai/issues/95)

**Status**: Draft

**Input**: Issue #95 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

When a linear-arithmetic contradiction has private auxiliary variables and consumers depend only on shared parameters, a Farkas certificate can be decomposed into independently justified shared-variable bounds instead of an opaque solver success or guessed intermediate inequality. The decomposed conjunction is implied by the producer hypotheses and contradicts the downstream premises, and may be stronger or different from the aggregate interpolant. The audit notes that different orderings of the same refutation can yield incomparable decomposed interfaces (paper Example 3), so comparing decomposition must distinguish same-refutation effects from end-to-end solver-choice effects. This is an optional proof-discovery technique in existing guidance, not a new decomposition policy, scheduler, stage, role, hook or solver service.

## User Scenarios & Testing

### User Story 1 - Extract and prove shared-variable interface consequences from a checked linear contradiction (Priority: P1)

**Independent Test**: Use maintained OpenSMT or existing solver tooling on a faithful linear-arithmetic encoding and prove the resulting bounds natively.

**Acceptance Scenarios**:

1. Given established producer hypotheses A and downstream premises B with a fixed required conclusion, When A∧B is inconsistent in linear arithmetic, Then the worker verifies domains/quantifiers/witness dependencies, extracts shared-variable inequalities via decomposed Farkas, and proves A implies each and their conjunction with B implies the original conclusion using native mathematical proofs and the kernel/Comparator boundary.
2. Given A∧B satisfiable, Then the model locates the missing estimate; no interpolant is produced to fix a false implication. Strict inequalities use appropriate strictness handling.

### User Story 2 - Compare decomposition without confounding refutation ordering (Priority: P1)

**Independent Test**: Evaluate aggregate versus decomposed interfaces from the same ordered refutation and separately end-to-end proof search on a real hard assignment.

**Acceptance Scenarios**:

1. Given a same ordered refutation, When comparing interfaces, Then the report records the particular derived consequences and whether they enable a blocked downstream argument/reusable consumer; the paper's incomparable Example 3 triples are not conflated with an unconditional benefit.
2. Given a real quantitative mathematical/formalization assignment with faithful linear reduction, Then acceptance is establishment of the original result with independent review/native proof where required, not solver UNSAT, number of inequalities or reduced context.

### Edge Cases

- A non-strict certificate cannot silently replace strict inequalities; use the solver's strictness treatment.
- The decomposed interface need not be the strongest projection and supports need not be disjoint; do not mechanically require decomposition of every proof.
- Different ordered refutations can yield incomparable interfaces (D vs D' separating assignments in the audit).
- Solver certification is not a substitute for the native proof/Comparator requirement.

## Requirements

- **FR-001**: Read the complete primary paper/related interpolation literature and inspect OpenSMT's implementation/regression/tests; verify the algebraic illustration and the Example 3 incomparable-interface control.
- **FR-002**: Add an optional proof-discovery/computation guidance pattern triggered by a real obstruction with estimates/auxiliary construction: identify consumer/shared variables, encode A/B preserving domains/quantifiers/witness dependencies, check A∧B consistency, and compare ordinary/decomposed Farkas using maintained solver tooling.
- **FR-003**: Prove A implies each extracted shared-variable inequality and their conjunction with downstream premises implies the unchanged conclusion in the native mathematical proof workflow (e.g. Lean linarith/explicit nonnegative rational combinations) under kernel/Comparator trust; do not take solver UNSAT/certification as the proof.
- **FR-004**: On a real hard quantitative mathematical/formalization assignment, compare aggregate versus decomposed versus ordinary proof search from the same refutation where isolating decomposition, and separately realistic end-to-end runs, with fixed original statement/premises/resources; report applicable consequences, blocked-consumer enablement and total costs.
- **FR-005**: Reuse existing OpenSMT/solver and native proof tools; no new interpolation service, scheduler, mandatory stage, role, hook or ledger. Implement only the simplest evidence-supported guidance/tool integration; if no benefit, do not mandate it. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The algebraic/Example 3 incomparable-interface controls and strictness behavior are verified from pinned sources.
- **SC-002**: A real assignment records whether decomposed shared-variable interfaces enable the blocked downstream argument and establishes the original result with native/independent proof and costs.
- **SC-003**: Any integration is optional existing guidance/tooling with no new service/scheduler/stage/role/hook/ledger.

## Assumptions

- Existing mathematical research guidance and native proof acceptance remain authority.
- Author-reported model-checking benefits are not evidence of autonomous mathematical research efficacy.
