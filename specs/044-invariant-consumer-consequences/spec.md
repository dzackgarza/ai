# Feature Specification: Evaluate exact consumer consequences of unresolved mathematical quantities via invariant images

**Feature Directory**: `specs/044-invariant-consumer-consequences`

**Issue**: [dzackgarza/ai#96](https://github.com/dzackgarza/ai/issues/96)

**Status**: Draft

**Input**: Issue #96 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

An exploration branch may remain stalled on an undetermined intermediate quantity while a downstream consumer needs only its image/pairing/residue/invariant. If proved constraints place unknown u in a set C and F is constant on all possible values (or F factors through known data), F(u)=w follows without determining u. For linear algebra, if L kills the uncertainty or L=MA and Ax=b, then Lx=Mb; for finite abelian groups use checked presentations/homomorphisms preserving torsion. The method is rigorous propagation, not assuming conjectures, treating agent agreement as evidence, or closing an unresolved obligation: the upstream row remains unresolved if the original target requires it, unless a proved replacement covers all uses. SSeqCpp's XY reason code implements a domain-specific analogue; its candidate completeness/consistency still needs independent checking.

## User Scenarios & Testing

### User Story 1 - Prove the consumer consequence uniformly over all remaining possibilities (Priority: P1)

**Independent Test**: Recover sound proved constraints/overapproximation from source/theory and derive the consumer map's constancy/factorization.

**Acceptance Scenarios**:

1. Given unknown u constrained to a proved set C and a consumer map F, When F(v)=w is proved for every v∈C (or F annihilates the uncertainty / factors through known data with a certified identity), Then F(u)=w is proved from the original constraints without determining u.
2. Given finite candidates, Then coverage is proved and all surviving candidates checked; excluded candidates have checked proofs; an empty candidate set means inconsistent constraints, not a meaningful unique value.

### User Story 2 - Propagate without promoting speculation and complete the actual target (Priority: P1)

**Independent Test**: Make the consumer lemma available through existing branch/result/review/receipt paths and test on a real unresolved bottleneck.

**Acceptance Scenarios**:

1. Given a derived consumer image, When made available to downstream work, Then speculative assumptions are not promoted to shared facts and the unresolved upstream obligation remains unless a proved replacement establishes all actual uses and the original proposition.
2. Given non-constancy on the overapproximation, Then differing images are a diagnostic, not necessarily counterexamples to the theorem; the worker determines what additional fact is needed.

### Edge Cases

- Field elimination can lose torsion; use a checked finite-abelian-group presentation/homomorphism or direct kernel argument over modules.
- SSeqCpp candidate sets/page reductions/external data/exclusions still need independent completeness/consistency checking before exporting unconditional consequences.
- A hypothetical exact linear-algebra solution A^T m^T=ℓ^T must verify MA=L over the intended field; verifying the certificate L=MA is the proof, not a selected solution.
- If the original assignment requires the full intermediate quantity, proving only a consumer image does not complete it.

## Requirements

- **FR-001**: Read the complete papers and versioned proof tables including actual XY rows/downstream use; reproduce the five-spectrum demo or small exact computation and survey exact abstract-interpretation/constraint-propagation alternatives where simpler.
- **FR-002**: Extend existing mathematical-methods/exploration guidance with the conditional rule: recover proved constraints/sound overapproximation; derive consumer map and check constancy/factorization/annihilation; prefer direct factorization/annihilation certificate over enumeration; use existing exact CAS/linear algebra/native proof tactics and reuse SSeqCpp for spectral-sequence research rather than building a generic replacement.
- **FR-003**: If determined, prove the exact consumer lemma from original constraints and expose it through existing branch result/review/receipt path without promoting speculation; if not determined, exhibit differing images as diagnostic and identify needed facts.
- **FR-004**: Keep the unresolved upstream obligation unresolved unless a proved replacement establishes every actual use and the original proposition; continue the exploration lane on the next mathematical implication.
- **FR-005**: Test on a real hard assignment where nonuniqueness/unresolved intermediate quantity is a bottleneck (e.g. lattice discriminant-group, extension/lifting, spectral sequence if one exists) with equal-resource baseline/adapted workflows on the same fixed objective; verify consumer lemma follows from original hypotheses and original result is established with independent review/machine verification where appropriate. Implement smallest justified change in existing exploration guidance/workflow/skill; no new coordinator/scheduler/role/ledger/compulsory decomposition. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: Small exact controls verify factorization/annihilation and finite coverage/empty-set behavior, including torsion-aware handling.
- **SC-002**: A real assignment comparison records whether the consumer lemma is proved from original hypotheses and whether the complete original target is established with native/independent verification under equal resources.
- **SC-003**: Any integration is small and confined to existing methods/exploration guidance, with no new scheduler/role/ledger.

## Assumptions

- Existing exploration workflow and native mathematical acceptance remain authority.
- The upstream application is domain-specific research evidence, not a proof-term kernel verification or ablation.
