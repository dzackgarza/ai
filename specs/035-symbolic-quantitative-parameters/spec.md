# Feature Specification: Evaluate symbolic quantitative parameters and proved feasibility constraints for long arguments

**Feature Directory**: `specs/035-symbolic-quantitative-parameters`

**Issue**: [dzackgarza/ai#83](https://github.com/dzackgarza/ai/issues/83)

**Status**: Draft

**Input**: Issue #83 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Long analytic, geometric, combinatorial or algorithmic proofs can fail when ad hoc cutoffs/scales/exponents are fixed too early. The Carleson formalization makes a shared exponent c symbolic and carries proved constraints 7≤c≤100 through downstream proofs, allowing instantiation at the boundary without rebuilding the argument. The method applies only to genuine auxiliary construction choices, never fixed parameters of the original problem, and requires proved simultaneous feasibility of local constraints. It is a conditional proof-architecture method for existing guidance, not a constraint database or scheduler.

## User Scenarios & Testing

### User Story 1 - Identify and parameterize genuinely shared auxiliary quantities (Priority: P1)

**Independent Test**: At source/statement or proof strategy, derive local conditions from source lemmas and express dependent estimates as functions of the shared parameter.

**Acceptance Scenarios**:

1. Given a shared adjustable construction quantity, When the worker parameterizes it, Then local conditions from actual source lemmas are derived and simultaneous feasibility is checked; fixed parameters of the original problem are never varied.
2. Given a symbolic bound and a feasible witness, Then dependent proofs use proved symbolic inequalities and instantiate at the construction point; a stronger quantitative bound must imply the unchanged target and an infeasible sufficient condition refutes only that route.

### User Story 2 - Verify and reuse the parameterized argument formally (Priority: P1)

**Independent Test**: Replay the Carleson constant change and test the method on a real outstanding assignment with interacting quantitative constraints.

**Acceptance Scenarios**:

1. Given a formalized symbolic bound, Then every required inequality is replayed in Lean (e.g. omega/linarith/norm_num); exact arithmetic/Sage may select candidate values but never proves the target.
2. Given attribution of the Carleson alternate constant, Then the report locates/replays the linked experiment and exact theorem statement; it does not claim the fetched manuscript's 46 or optimality without verification.

### Edge Cases

- Changing a published defining object is prohibited in a fixed-statement proof run; add auxiliary parameterized lemmas instead.
- An infeasible set of sufficient conditions refutes that sufficient route, not the original theorem.
- A stronger bound must imply the original target; do not weaken/change a source constant or treat auxiliary satisfiability as completion.
- The exact E(c)=3c+18+5⌊c/4⌋ gives E(100)=443 and E(7)=44, not the manuscript's 46; the inspected revision still defines c=100 and the alternate build is author-reported until replayed.

## Requirements

- **FR-001**: Read the full Carleson source, linked constant-change experiment/blueprint and related quantitative formalizations; replay the alternate parameter choice and verify the exact theorem statement/dependency axioms.
- **FR-002**: Add a conditional method to existing proof-discovery/computation guidance: at a genuine shared adjustable quantity, identify source-derived local constraints, express dependent estimates symbolically, prove simultaneous feasibility, and instantiate/verify a feasible witness only where needed; never vary original fixed parameters.
- **FR-003**: Require formal replay of every needed inequality in the existing Lean workflow (exact arithmetic/Sage only selects candidates); a stronger bound must imply the original target and no numerical search/failed solver proves the target or impossibility.
- **FR-004**: Compare present guidance versus this technique on a real outstanding assignment with interacting quantitative constraints (or a source-faithful substantial analysis formalization) with the same original target/literature access, checking whether constraints arise from source, workers avoid incompatible choices and complete the original result with independent review and kernel/Comparator acceptance.
- **FR-005**: Propose/implement the simplest warranted change in existing skill/workflow guidance via Spec Kit; no mandatory stage, role, ledger, hook or custom solver. Preserve immutable statement, allowed axioms and native acceptance. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The Carleson constant-change replay and exact arithmetic/statement check are recorded with pinned revisions and verified theorem/dependency outcome.
- **SC-002**: A real assignment comparison records whether source-derived constraints were feasible and the complete original theorem was established with independent/native acceptance, under matched resources.
- **SC-003**: Any integration stays in existing guidance, conditional rather than mandatory, with no new machinery; cost and mathematical outcomes are reported.

## Assumptions

- The native statement/proof workflow and existing Lean/Computation tools remain authoritative.
- Carleson's project is a human-led formalization with source blueprint, not an autonomous-agent benchmark.
