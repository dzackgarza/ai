# Feature Specification: Evaluate paired finite-closure and affine-infinity certificates for exact group presentations

**Feature Directory**: `specs/037-group-presentation-certificates`

**Issue**: [dzackgarza/ai#89](https://github.com/dzackgarza/ai/issues/89)

**Status**: Draft

**Input**: Issue #89 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Investigating finitely presented groups may rely on repeated word search or untrusted CAS order claims. Two complementary certificates can establish exact presentation claims: a finite closure certificate proving representative words form the complete group (both bounds), and an affine integer-translation certificate detecting infinite order when relators are insufficient. The audit adds exact applicability limits: the affine finite-coset search detects exactly finitely generated groups with a finite-index subgroup of infinite abelianization/positive virtual first Betti number, so it cannot detect infinite FAb groups; and the single-missing-edge deduction language is incomplete even for some trivial-group presentations with known regular action. Failure is not a verdict. Prior work shows Bars Observation 17's warning about relator completeness at exceptional levels; both checked Bars editions display the full level-256 relation, so do not assert a truncation without a specific edition.

## User Scenarios & Testing

### User Story 1 - Use a sound finite-closure certificate for the exact presented group (Priority: P1)

**Independent Test**: Check candidate permutations/inverse actions, relator actions, representative words and relator-edge deductions; prove both lower and upper bounds inside the presented group.

**Acceptance Scenarios**:

1. Given a presentation <S|R> and candidate action on n vertices with representative words from vertex 0, When the checker accepts, Then relators act trivially and representatives are distinguished (lower bound), and every edge equality r_i x = r_{i·x} is proved inside the abstract group via tree edges and relator deductions, giving bijectivity/surjectivity (upper bound).
2. Given a finite action alone, Then it never proves finiteness; if the single-missing-edge deduction stalls, the report distinguishes proof-language incompleteness from infinitude and considers checked derived relators/Tietze transformations with justified relator validity.

### User Story 2 - Detect insufficient relators with an affine integer-translation certificate or switch sound mechanism (Priority: P1)

**Independent Test**: Check finite coset actions with integer translations, and verify applicability/negative controls before spending budget.

**Acceptance Scenarios**:

1. Given a finite-index coset action and integer translation increments from exact linear algebra, When the checker verifies maps (i,m)→(σ_x(i),m+t_x(i)) preserving every relator, Then a word translating (0,0) to (0,c), c≠0, proves powers distinct and the presented group infinite.
2. Given no nonzero translation vector, stalled deduction or an infinite FAb candidate, Then the worker does not infer finiteness or impossibility; for infinite FAb groups it chooses a different sound mechanism on the unchanged target.

### Edge Cases

- The finite-image permutation action alone cannot prove finiteness (ℤ acts transitively on ℤ/nℤ).
- The single-missing-edge deduction language can fail on trivial presentations with original relators; checked derived relators must be justified, not simply added.
- The affine tiny-state search detects only positive virtual first Betti number groups; exhaustive search cannot certify FAb groups.
- A failed search is not a verdict; a literal false presentation claim remains false if disproved, and a presentation-discovery task continues until the generator-preserving isomorphism is proved.

## Requirements

- **FR-001**: Inspect the pinned implementation, Bars/literature and existing GAP/Mathlib group-presentation/proof-producing coset APIs; include the audit applicability theorem, finite deduction-language obstruction and source-version correction.
- **FR-002**: Preserve exact generating set/relators/target group/generator images; verify relators and prove generation in the target before claiming isomorphism; use GAP/Sage or available existing functionality to generate candidate data, not assert abstract order.
- **FR-003**: Use/adapt a sound Lean checker (reusing Mathlib PresentedGroup) with permutation/inverse actions, representative words and relator deductions for finite closure; if stalled, investigate actual missing relations or positive virtual first Betti number/infinite order via exact affine integer translations; do not treat failure as infinitude/finiteness.
- **FR-004**: Select an actual unresolved presentation/group-order/isomorphism obligation, compare current workflow vs certificate-directed route with the same originally specified group/generators/relations/target; require complete proof (or authorized disproof) independently reviewed and kernel-checked under permitted axioms, including the isomorphism bridge for presentation discovery.
- **FR-005**: Reuse existing checker/producer and GAP/Mathlib where compatible; no new generic service, scheduler, hook, ledger or mandatory universal stage; local reproducibility recipe only if necessary. Do not claim efficacy from checker unit tests, replay of Najman's solved examples or weaker finite-quotient statements. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The finite/affine certificate checkers and applicability limits are reproduced on the pinned examples, controls and finite deduction-incompleteness counterexample.
- **SC-002**: A real unresolved presentation/order obligation is established for the exact original group/target with independently reviewed kernel-checked proof or authorized disproof, not just CAS/coset agreement.
- **SC-003**: Any integration uses existing owners/tools with no new scheduler/service/ledger/hook; failed attempts against the same target are reported.

## Assumptions

- GAP/Sage or existing tools are preferred over introducing a mandatory commercial Magma dependency; the upstream producer commands are recorded only as reference.
- The author working notes/agent traces are unavailable; no autonomous-discovery claim is made.
