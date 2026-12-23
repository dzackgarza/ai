# Feature Specification: Evaluate error-tolerant modular reconstruction of exact rational certificate data

**Feature Directory**: `specs/039-modular-rational-reconstruction`

**Issue**: [dzackgarza/ai#91](https://github.com/dzackgarza/ai/issues/91)

**Status**: Draft

**Input**: Issue #91 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Rational algebraic computations can suffer coefficient swell. Independent modular computations with error-tolerant CRT reconstruction can discover candidate rational data even with unknown bad primes, followed by a real proof of the original characteristic-zero obligation. Agreement across finite fields is not a theorem over Q, and short vectors alone are not correctness. The method is triggered by measured coefficient swell in rational linear algebra, syzygy, ideal membership, elimination or normalization; it is a computation pattern in existing guidance, not a new CRT library or scheduler. The audit requires retaining the ambient total quotient ring map/faithful realization for normalization (A⊆B⊆Q(A), integrality and normality), and retry selection must avoid permanently misleading majority classes by retaining weighted-selection/enlargement properties.

## User Scenarios & Testing

### User Story 1 - Discover rational candidates with error-tolerant modular reconstruction (Priority: P1)

**Independent Test**: Use supported Singular/Sage modular facilities or Hecke/Nemo error_tolerant reconstruction on aligned residues, preserving residues/modulus/input/basis.

**Acceptance Scenarios**:

1. Given a rational system with precise output normalization and allowable exceptional primes, When residues are collected from compatible independent primes, Then canonical output shapes are aligned, compatible residue state is retained across retries, and a short-vector reconstruction is treated as a candidate with explicit height/bad-prime assumptions.
2. Given a retry selection, Then it preserves weighted-selection/enlargement from the source algorithm (or proves equivalent behavior) so a permanently misleading majority cannot discard all future good primes.

### User Story 2 - Certify the original characteristic-zero obligation and link to formal proof (Priority: P1)

**Independent Test**: Verify exact characteristic-zero equations/certificates and export them to the existing formalization workflow.

**Acceptance Scenarios**:

1. Given a reconstructed rational solution/certificate, When verified, Then the full rational residual or both ideal inclusions/GB reduction criterion/normalization ambient-ring properties are proved in characteristic zero, not inferred from modular agreement or CAS success.
2. Given a normalization claim, Then the report verifies the actual map into Q(A) and realizes the returned algebra as that subalgebra (A⊆B⊆Q(A), integrality, normality) using existing CAS guarantees/certificates; no false abstract candidate satisfies the transfer.

### Edge Cases

- A bad prime can preserve leading monoids while changing the ideal (Example 5.12); majority on output structure cannot exclude it.
- Normalization checks without the original total quotient ring containment admit wrong algebras (e.g. Q[x]→Q[t] via x↦t²).
- Hecke/Nemo's bit-length flag is conservative and not the paper's exact Euclidean-norm criterion; compare actual API semantics.
- If verification fails, inspect the failed equation before retrying; no new custom CRT/normalizer library is mandated.

## Requirements

- **FR-001**: Read the full cited papers/upstream code/newer algorithms; inspect current Sage/Singular and Hecke/Nemo exactness semantics and reproduce Example 5.12 including equal leading monoids/different ideals and injected bad primes.
- **FR-002**: Add an optional computation pattern in existing guidance triggered by measured coefficient swell: fixed rational system/output normalization/proof obligation/allowable exceptions; use existing modular facilities/error-tolerant rational reconstruction preserving residues/CRT state/input/basis; align output shapes and handle bad primes/denominator/pivot assumptions without premature abandonment.
- **FR-003**: Retry selection preserves the source algorithm's weighted selection/enlargement condition or proves an equivalent property; exact characteristic-zero verification of the actual obligation is required (full residual and uniqueness if needed; both ideal inclusions; GB criterion; normalization actual map A⊆B⊆Q(A), integrality and normality).
- **FR-004**: On a real hard unresolved rational-algebraic obligation where coefficient swell actually blocks progress, compare ordinary vs tolerant modular workflow with fixed statement and resources; demonstrate the original result by independently examined mathematical argument and machine verification where required, reporting total reconstruction/checking cost.
- **FR-005**: Export certificates into the existing formalization workflow; use existing guidance/CAS tools, no mandatory new stage, custom scheduler, general-purpose hook or duplicated CRT library; implement only the simplest justified integration via Spec Kit. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: Example 5.12 and injected-bad-prime controls reproduce with correctly verified character-zero certificates and weighted retry semantics.
- **SC-002**: A real coefficient-swell obligation yields the complete original result/certificate with independent review/machine verification and total cost comparison.
- **SC-003**: Any integration is optional computation guidance/existing tool interop only, with no new library/stage/scheduler/hook.

## Assumptions

- Existing exact-evidence guidance and native formalization acceptance remain authoritative.
- The cited timing examples are CAS algorithm timings, not autonomous-agent or open-problem results.
