# Feature Specification: Evaluate proof-logged projected enumeration for exact finite mathematical classifications

**Feature Directory**: `specs/031-proof-logged-projected-enumeration`

**Issue**: [dzackgarza/ai#65](https://github.com/dzackgarza/ai/issues/65)

**Status**: Draft

**Input**: Issue #65 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Exact finite classification/counting can fail by counting encodings instead of original objects or by using satisfiability-preserving reductions that alter the preserved set. Proof-logged projected enumeration certifies enumeration of distinct restrictions to distinguished variables with solution-excluding blockers and checked completeness. Current computation guidance requires encoding controls and certificate links, but the missing concrete technique is the projected-enumeration invariant and its link to the original theorem. The control F is a+b=1 with free auxiliary t: four models but two projections; adding a≤b preserves satisfiability while dropping a projection.

## User Scenarios & Testing

### User Story 1 - Preserve the exact projected object set through proof-logged enumeration (Priority: P1)

**Independent Test**: Use a proof-logging solver supporting projected enumeration and the upstream VeriPB checker at pinned revisions.

**Acceptance Scenarios**:

1. Given an encoding F and preserved variables P, When a projected model is found, Then the original conditions are checked and a solx blocker on P is added; reductions patch only outside P or come with a proved bijection/orbit argument.
2. Given a complete-enumeration conclusion, Then the actual proof conclusion is checked, core blockers are not silently deleted, and the certified projections agree with the exact original object set including no duplicates.

### User Story 2 - Connect the checked certificate to the original mathematical theorem (Priority: P1)

**Independent Test**: Establish the representation correspondence/coverage and prove the encoder/certificate implication in the existing Lean workflow where required.

**Acceptance Scenarios**:

1. Given a finite discriminant-form subgroup or similar classification, Then the worker proves every valid object has a satisfying extension and every projected assignment represents exactly one admissible object; orbit claims get a separate verified quotient.
2. Given partial enumeration or a count of a restricted domain, Then it is not completion; acceptance requires the entire original classification/count with independent review and machine checking where required.

### Edge Cases

- External HOL4/CakePB checking is not by itself a Lean proof of the target.
- A successful count is not isomorphism-class enumeration unless the encoding/quotient is independently justified.
- Do not impose a generator bound or arbitrary finite region without proving sufficiency.
- Checked strengthening may not alter preserved variables; blocker deletion requires checked reconstruction.

## Requirements

- **FR-001**: Read the full paper, antecedent certified dominance/symmetry-breaking work and archived VeriPB/CakePB semantics/code.
- **FR-002**: Reproduce a small complete proof with auxiliary multiplicities and inspect invalid strengthening on a preserved bit and blocker deletion; retain OPB instance, preserved set, witnesses, PBP certificate and exact versions.
- **FR-003**: Define the exact objects/encoding correspondence and coverage before choosing preserved variables; use projected models/blockers and existing proof-logging tooling; distinguish implication, projection-preserving patches and mere equisatisfiability.
- **FR-004**: Adapt to a real outstanding finite classification/counting assignment (e.g. finite discriminant-form subgroups if pending) with the same fixed statement/domain; compare with current method and use existing Sage/Z3/Lean before adding a dependency.
- **FR-005**: Establish the encoder/certificate implication in the existing Lean proof workflow and check actual complete-enumeration conclusions; acceptance is the entire original classification/count with verified correspondence, no duplicates and independent machine checking where required. No new scheduler, role, ledger or universal stage; recipe/skill example only if needed. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: Small proofs and invalid controls reproduce the projected-set invariant and blocker-strengthening rules with pinned checker versions.
- **SC-002**: A real classification/counting assignment yields the complete original object set/count, verified correspondence and no duplicates under independent review and checking.
- **SC-003**: Any integration uses existing computation/solver guidance and focused recipe only if needed, without new machinery.

## Assumptions

- Existing computation guidance and research-task fixed-P workflow stand.
- The paper's reported HOL4/CakePB soundness is for the checking algorithm, not a Lean theorem for arbitrary encodings.
