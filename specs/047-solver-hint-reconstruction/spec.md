# Feature Specification: Evaluate solver-derived theory hints reconstructed as native proof source

**Feature Directory**: `specs/047-solver-hint-reconstruction`

**Issue**: [dzackgarza/ai#107](https://github.com/dzackgarza/ai/issues/107)

**Status**: Draft

**Input**: Issue #107 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

When an external solver finds a route but its raw trace is unsuitable for import, hint-based SMT reconstruction can expose mathematically significant intermediate facts for native proof search. QuerySMT translates the fixed Lean goal refutation to instrumented cvc5, obtains an unsat core and derived theory/preprocessing facts, has Duper search with them and filters unused hints, and suggests explicit `have ... := by grind` obligations plus a final call. The inspected tactic then creates a proof using sorryAx, so it is discovery only, not final proof; the proof-search environment may include the negated target, so hints are not automatically theorems under original hypotheses. The method must reconstruct all used hints from the original premises/refutation context and emit checked native proof source with no solver invocation or unapproved assumptions.

## User Scenarios & Testing

### User Story 1 - Recover hint statements and reconstruct them as native proof obligations (Priority: P1)

**Independent Test**: Use a maintained hint-producing solver/QuerySMT only as scratch discovery in isolated proof workspace; replace with explicit native source.

**Acceptance Scenarios**:

1. Given a theory-heavy obligation where ordinary native automation fails, When solver-derived hints are extracted, Then each intermediate fact is reconstructed in the local context Γ,¬G (or from Γ with its actual dependency) by native proof automation or a real mathematical derivation, and the final contradiction discharges G under Γ.
2. Given a hint fails or a representation mismatch occurs (Nat truncated subtraction, empty-type Skolemization), Then the worker inspects the proposition/translation and uses the compiler/repair route to establish or replace it; no admitted tactic/sorryAx term or solver call remains in the final proof.

### User Story 2 - Keep native trust and original statement acceptance authoritative (Priority: P1)

**Independent Test**: Compare existing workflow/native automation/direct solver replay/hint-assisted reconstruction on real unresolved obligations with fixed target/policy.

**Acceptance Scenarios**:

1. Given a completed candidate, Then the tracked theorem compiles from the actual proof source without search-only solver invocation, sorryAx or unapproved assumptions; transitive axioms are inspected under the existing trust policy and Comparator acceptance.
2. Given a conditional Duper result with undischarged hints, Then it is not counted as a solved theorem; the report includes all reconstructed hints, source correspondence and independent review, and investigates usability after local changes.

### Edge Cases

- by querySMT and the upstream tactic's admitted proof are discovery only; README installation smoke test is not completion.
- An unsat core or model confidence does not certify premises; hints derived by negating a universal goal depend on the refutation witness.
- Integer cancellation (x-y)+y=x fails over Nat truncated subtraction at x=0,y=1; unrestricted empty-type Skolemization is invalid.
- Premises extracted from a known original proof or changed import environment confound the upstream reported success rates; reproduce with original theorem absent.

## Requirements

- **FR-001**: Read the complete paper, archived experiment artifact and current upstream/competing native automation; inspect QuerySMT source, installed cvc5/Duper dependency/version requirements and evidence limitations; reproduce the relevant mechanism on a real unresolved theory-heavy obligation.
- **FR-002**: Add selective guidance to existing formalize skill: at a theory-heavy obligation/external solver success where direct replay fails, try existing tools first; where compatible, use maintained hint-producing discovery in isolated scratch, replace admitted tactics with the actual suggested source script and reconstruct every used hint in native source preserving refutation context/domains/witnesses; inspect failures via existing compiler/repair route.
- **FR-003**: Verify final native source with no search-only solver invocation, no sorryAx, no unapproved assumptions and existing trust-policy/transitive axiom/Comparator acceptance; keep checked reconstruction in real proof source rather than a hint registry or new verifier.
- **FR-004**: Select real tasks before outcomes, preserve original theorem/trust policy, compare current workflow, ordinary native automation, direct solver replay and hint-assisted native reconstruction under comparable resources; evaluate full original result including all reconstructed hints, semantic correspondence and independent review; do not count conditional results/admitted invocations as solved.
- **FR-005**: Determine simplest warranted integration/change via existing Spec Kit workflow; add dependency/recipe only if it demonstrably enables work existing tooling cannot handle as simply; no parallel workflow/state/role/hook; no process-plumbing test substitutes for mathematical outcome. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The relevant QuerySMT hint/discovery mechanism and native trust controls are reproduced or inspected with pinned versions and mathematical controls.
- **SC-002**: A real unresolved obligation comparison records complete native proof reconstruction or honest unresolved status with all hints discharged, semantic correspondence, independent review and resource tradeoffs.
- **SC-003**: Any integration is minimal existing skill/tooling with no unintended solver/sorry/Axiom dependency and no new workflow/ledger/hook.

## Assumptions

- Existing native Lean proof/Comparator trust policy and formalization workflow remain authority.
- Upstream reported benchmark success counts are not end-to-end discovery evidence or a claim of independent kernel-only reconstruction.
