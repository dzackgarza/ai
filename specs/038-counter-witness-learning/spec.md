# Feature Specification: Evaluate counter-witness learning for quantified mathematical searches

**Feature Directory**: `specs/038-counter-witness-learning`

**Issue**: [dzackgarza/ai#90](https://github.com/dzackgarza/ai/issues/90)

**Status**: Draft

**Input**: Issue #90 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

For a finite search ∃x, A(x) ∧ ∀y, ¬B(x,y), a worker can learn general necessary constraints from explicit counter-witnesses y to candidate objects x instead of rejecting each candidate separately. Given a candidate x and checked witness y of B(x,y), add ¬B(·,y) to the master search (or a proved necessary consequence), excluding every candidate for which the same witness works while preserving all actual solutions. Counterexample-guided loop must distinguish a secondary witness from a timeout: if strengthened master UNSAT, the original existential target is false (with coverage/semantic validity of learned clauses); if secondary search proves ∀y ¬B(x,y), target true. This is not ordinary SAT blocking, orbit pruning, a new role or LP search.

## User Scenarios & Testing

### User Story 1 - Learn checked necessary constraints from explicit counter-witnesses (Priority: P1)

**Independent Test**: Use a maintained incremental solver/secondary witness procedure on a real quantifier-alternating search.

**Acceptance Scenarios**:

1. Given a master candidate x satisfying A and learned constraints, When the secondary procedure finds y with B(x,y), Then y is checked, a necessary condition valid for every genuine solution is derived/verified, it excludes x, and it is added to the same solver.
2. Given a secondary timeout/unknown, Then it remains unresolved, neither truth nor false; given a checked proof of ∀y ¬B(x,y), Then x is retained with that secondary proof.

### User Story 2 - Certify master UNSAT and completeness against the original formula (Priority: P1)

**Independent Test**: Replay the solver certificate with the initial formula and all learned clauses and justify geometric/static obligations.

**Acceptance Scenarios**:

1. Given master UNSAT after learned clauses/cubes, Then the checker verifies the DRAT/LRAT sequence over the initial formula plus semantically valid learned clauses/symmetry advice, and coverage of any cubes is proved relative to that advice; a solver run only on the augmented formula is insufficient.
2. Given a universal classification expected, Then the proof establishes the original P or ¬P under native Comparator/restricted axioms with independent review; witness counts or a weaker solved theorem are not completion.

### Edge Cases

- Cubes generated after learning need not be disjoint or cover the original formula alone; prove coverage relative to justified advice.
- A swapped coloring that is invalid for the current candidate may still yield a necessary constraint for the sought universal property.
- Complemented color conventions and static/dynamic encodings must not be compared literally.
- A failed secondary search or timeout is neither truth nor false; exact learned clause semantics and original domain bounds must be preserved.

## Requirements

- **FR-001**: Read the cited paper, actual SMS implementation/proof-output path and related QBF/CEGAR work; inspect the 14-vertex and Kochen–Specker evidence distinctions (minimum not established; no complete nonlinear proof archive).
- **FR-002**: Reproduce a tractable upstream instance with learned and static constraints and inspect certificate reconstruction, semantic coloring clauses, separate symmetry evidence and geometric obligations.
- **FR-003**: Derive and check an exact encoding A/B and exhibit the counter-witness loop with a maintained incremental solver and real secondary witness procedure; keep the original proposition fixed and distinguish witness-certified necessary constraints from mere blocking or symmetry.
- **FR-004**: For master UNSAT replay the certificate with the initial formula and all learned clauses, independently establish semantic validity of every learned clause and cube coverage, and establish the original P/¬P in the native proof/Comparator workflow with permitted axioms where required.
- **FR-005**: Compare ordinary exact enumerate-and-filter versus witness-directed incremental search on a real hard mathematical assignment with same original target/domain/sources/budget; prove completeness for universal classification; retain artifacts in existing computation artifacts, not a new ledger/memory. Add only focused existing computation guidance/example or recipe if warranted; no new orchestrator/role/hook/mandatory decomposition. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: A small upstream/control instance reproduces the learned-clause semantics and shows agreement with exhaustive filtering.
- **SC-002**: A real hard assignment comparison reports complete correct original solution/classification with certificate/semantic validity and total resources including failed searches/proof replay.
- **SC-003**: Any integration is confined to existing computation skill/pattern/recipe guidance, with no new machinery or weakened acceptance.

## Assumptions

- Existing computation guidance, research-task fixed-P workflow and native proof trust policy remain authoritative.
- The elementary lattice maximality clause and 2-coloring control validate semantics, not research-scale efficacy.
