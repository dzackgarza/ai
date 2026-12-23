# Feature Specification: Evaluate blind candidate-only Lean statement read-back before source-aware fidelity review

**Feature Directory**: `specs/026-blind-statement-readback`

**Issue**: [dzackgarza/ai#55](https://github.com/dzackgarza/ai/issues/55)

**Status**: Draft

**Input**: Issue #55 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

The existing source-first statement review and policy registry already reconstruct the source intent and judge candidate fidelity (including STM-01..05). The gap is a complementary candidate-only read-back: a fresh reader who sees only the frozen elaborated Lean proposition and its meaning-bearing definitions, not the original request, proof narrative, source text or author notes, could expose quantifier-order, aggregate-versus-pointwise, parameter-dependence and vacuity discrepancies that the source-aware reviewer may overlook. The upstream MechMath statement_readback and Paper2Lean calibration motivate testing this without adding a persistent graph, service, mandatory approval hierarchy or semantic Git hook.

## User Scenarios & Testing

### User Story 1 - Read back the candidate statement without source intent (Priority: P1)

**Independent Test**: Invoke a fresh reader on the frozen proposition and referenced definitions only; measure any leakage and report it.

**Acceptance Scenarios**:

1. Given a frozen Lean proposition and its transitive definitions, When the isolated reader runs, Then it sees only the declaration type and needed definitions with intent-disclosing comments stripped and does not receive the original request, proof narrative or candidate commit messages.
2. Given the reader output, Then it enumerates binders, domains, witness dependence, bounds, hypotheses, conclusion and possible triviality/contradiction in literal mathematical terms without judging source fidelity.

### User Story 2 - Use the read-back inside the existing review boundary (Priority: P1)

**Independent Test**: Give the literal interpretation to the existing source-aware reviewer; preserve the producer/proof separation and acceptance.

**Acceptance Scenarios**:

1. Given a candidate read-back and original source material, When source-aware review runs, Then it compares the literal interpretation against the source, surrounding conventions and original obligations and records discrepancies with evidence.
2. Given a discrepancy, When the producer changes the proposition, Then a fresh statement review occurs; P remains fixed for proof workers and native Comparator remains proof authority.
3. Given real calibration/assignment evidence shows no added information, Then retain the current review mechanism.

### Edge Cases

- Pretty-printing alone drops implicit arguments/definitions; selective retrieval of imported definitions is required while stripping explanatory comments.
- Access scoping is host-limited; prompt-only blindness is not a technical sandbox and leakage must be reported.
- The reader cannot judge source fidelity without the source; it supplies literal interpretation only.
- A source premise supported by the source differs from a result the source derives; A→A is not a convergence theorem.

## Requirements

- **FR-001**: Inspect the upstream statement_readback prompt/registration and Paper2Lean cases at pinned revisions; preserve existing source-first statement review and STM policies.
- **FR-002**: On selected real source-based statements, run a fresh candidate-only reader on the frozen Lean proposition and referenced definitions only, with intent-disclosing comments stripped, scope as narrow as the host permits, and reported leakage.
- **FR-003**: Record the reader's literal reconstruction of binders, dependence, bounds, hypotheses, conclusion and vacuity; give it to the existing source-aware reviewer and distinguish source support from source-derived obligations.
- **FR-004**: Use a rejected/changed statement through the existing producer loop; any changed proposition requires fresh review; downstream proof receives unchanged producer-approved P and native Comparator remains proof authority.
- **FR-005**: Compare source-first review alone versus source-first plus isolated read-back on real statements and dependent formalizations, including documented calibration cases; measure missed distortions, false objections, corrections, time/cost and whether intended mathematics is proved.
- **FR-006**: If useful, implement the smallest adaptation in existing review instructions/Lean type extraction tooling; if no useful information, retain current review. Do not add a new persistent graph, service, approval hierarchy or semantic hook. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The isolated reader's inputs exclude source/proof/author intent and leakage is measured and reported.
- **SC-002**: Real source-based statements receive both literal read-back and source-aware comparison with independent verification of fidelity.
- **SC-003**: The comparison reports actual corrections/outcomes and cost; adoption happens only if evidence shows useful information, otherwise current review remains.

## Assumptions

- Existing statement review and `review.yml` policy registry remain the decision authority.
- Paper2Lean's reported error rate is research-paper formalization evidence, not a local measured improvement.
