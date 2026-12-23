# Feature Specification: Evaluate typed answer discovery with immutable correctness relations for value questions

**Feature Directory**: `specs/034-typed-answer-discovery`

**Issue**: [dzackgarza/ai#82](https://github.com/dzackgarza/ai/issues/82)

**Status**: Draft

**Input**: Issue #82 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

A value-producing mathematical assignment must determine an unknown number, formula, classification or construction without guessing the answer during statement production or accepting a tautological witness during proof work. The existing native producer freezes an exact P and the proof workflow accepts P or Not P with reductions; the missing contract is how to satisfy a value question while keeping the immutable objective and checker. Proving only existence of an infimum by defining answer:=inf S is circular; IsGLB S 2 determines the value. Some legitimate source questions seek a formula, structural characterization or proof of nonexistence, so not every answer is a numeral or executable witness.

## User Scenarios & Testing

### User Story 1 - Freeze a noncircular correctness relation and answer form (Priority: P1)

**Independent Test**: In the statement producer and research skill, distinguish answer type A, permitted parameter dependence, relation R and source-required form before research.

**Acceptance Scenarios**:

1. Given a genuine value question, When the statement is frozen, Then complete definitions, the correctness relation R, admissible answer restrictions and source obligations are published and reviewed; no value is guessed and no opaque/axiom answer enters the trusted environment.
2. Given source faithfulness permits an existential formulation, Then P may be ∃a:A, R a; the proof worker supplies the actual answer and proof R a, assembling a checked proof of the unchanged P. The proof of mere existence alone is not acceptance of a determination assignment.

### User Story 2 - Use current answer-discovery and checking machinery and test hard cases (Priority: P1)

**Independent Test**: In solve-mathematical-task compute/reason toward the candidate answer and prove the instantiated relation; publish the answer and certificate under existing delivery requirements.

**Acceptance Scenarios**:

1. Given a sharp-bound value question, When a candidate a is proposed, Then the worker proves the required universal bound and matching upper-bound family/minimizer as the source asks; a failed answer is a failed attempt at the unchanged problem, not a refutation of the question.
2. Given the circular infimum control, a false candidate, lost parameter dependence, a valid nonliteral answer and a no-answer question, Then review/certification rejects circular descriptions/parameter smuggling/unsupported assumptions and accepts only the complete source-faithful answer and native proof.

### Edge Cases

- Do not edit P after the producer publishes it; do not impose uniqueness if the source does not request it or impose numeral/executable form on legitimate formulas/classifications/nonexistence.
- The audit's correction to Erdős #1044: Tang's informal closed-curve image-length lemma is false; the external Lean proof distinguishes path variation from Hausdorff measure and proves a boundary estimate for bounded open connected sets; do not import the false dependency.
- A named answer occurring in a statement does not guarantee substantive answer semantics; the kernel does not decide mathematical meaningfulness.
- Keep proof/statement separation, allocator authority, native Comparator and restricted axioms; no new checker/scheduler/ledger/answer elaborator.

## Requirements

- **FR-001**: Read the cited paper/current upstream value-question implementation history and the corrected #1044 calibration, identifying the semantic bridge and repaired lemma without replaying a false general image-length claim.
- **FR-002**: In the existing statement producer/research skill, faithfully capture answer type A, permissible parameter dependence, correctness relation R and source-required answer form; freeze definitions/R/source obligations through existing statement review and publication; never guess a value or add an axiom/opaque answer before research.
- **FR-003**: Prefer retaining the existing P/Not P checker: where source-faithful, use P := ∃a:A, R a and assemble checked proof of P from the actual answer plus proof R a; preserve legitimate nonexistence/undefined cases and do not impose uniqueness or edit published P. Consider a native-reviewed representation when existential is inappropriate.
- **FR-004**: In solve-mathematical-task discover/reason toward the candidate answer with scouting/symbolic/source methods, prove the instantiated relation for the actual answer, publish answer+certificate under existing obligations; use existing independent review to reject circularity, parameter smuggling, unsupported assumptions and unproved optimality.
- **FR-005**: Inspect whether current artifacts suffice and add only the smallest evidence-supported skill/tool extension; reuse existing Lean/Comparator, no new checker/scheduler/result ledger/upstream answer elaborator.
- **FR-006**: Evaluate on calibration #1044 (with corrected lemma and pinned replay) and genuine assignments requiring discovery of a value/classification, including controls (circular infimum, false candidate, lost parameter dependence, valid nonliteral answer, no-answer case), counting only complete source-faithful independently verified answers under comparable resources. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: A frozen value-question contract distinguishes answer type, parameter dependence, correctness relation and source answer form without guessing/axiom.
- **SC-002**: Accepted assignments contain an actual complete answer with native-verified proof of R at the answer/source-faithful P, not mere existence or a tautology.
- **SC-003**: The real comparison records complete source-faithful answers across the controls and a genuine assignment, with decision on minimal integration.

## Assumptions

- Existing fixed-P statement/proof separation, review and Comparator remain the authority.
- Erdős #1044 is calibration, not evidence that answer placeholders improve discovery.
