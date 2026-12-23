# Feature Specification: Evaluate common-parent covers for complete pairwise mathematical exclusion

**Feature Directory**: `specs/045-common-parent-covers`

**Issue**: [dzackgarza/ai#97](https://github.com/dzackgarza/ai/issues/97)

**Status**: Draft

**Input**: Issue #97 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Finite pairwise exclusion/uniqueness campaigns can be localized to independently reconstructible parent fibers if every potentially bad pair occurs together in at least one fiber. For a domain X, invariant I and finite batches B_p⊆X, injectivity modulo equivalence needs only checking within each batch that equal I implies equivalence, provided every pair x,y with I(x)=I(y) and x not~y has some p with x,y∈B_p. A sufficient construction uses a nonempty parent set S(x) depending only on I(x). This is pair coverage, not object coverage: independently enumerating every object exactly once does not cover pairs between different worker outputs. McKay's reduced-deck reconstruction algorithm uses all maximal-card deletion orbits; a hash collision is a candidate, never a counterexample. The method may or may not beat a global exact join; no new scheduler or universal stage.

## User Scenarios & Testing

### User Story 1 - Prove pair co-location and check complete parent batches (Priority: P1)

**Independent Test**: Derive a proved common-parent cover for the actual finite mathematical domain and run independent batch checks.

**Acceptance Scenarios**:

1. Given finite domain X, invariant I, intended equivalence ~ and parent family B_p, When the worker proves every non-equivalent equal-invariant pair co-occurs in some B_p and checks within each complete batch, Then exclusion/uniqueness follows without storing/comparing global outputs.
2. Given overlapping batches or a counterexample, Then witnesses are deduplicated and a counterexample must satisfy original definitions and be verified non-equivalent; missing batch/timeout yields no exclusion theorem.

### User Story 2 - Choose a genuine reconstructible parent relation and compare against global join (Priority: P1)

**Independent Test**: Test on a real fixed uniqueness/classification assignment with independent verification and formalize generic/task-specific coverage where feasible.

**Acceptance Scenarios**:

1. Given a lattice or graph-like classification, Then the worker derives the actual parent relation from mathematics rather than assuming deleting arbitrary basis vectors intrinsic or discriminant-form determines a parent lattice; if no common-parent lemma exists, uses global invariant join or another sound method.
2. Given a real comparison, Then complete exclusion covers every relevant parent and every relevant pair within its children, and the report compares against optimized global join under comparable compute; plumbing runs or a weakened uniqueness theorem are not completion.

### Edge Cases

- Two singleton batches cover a two-element domain but cannot detect a collision between their elements.
- Reduced-deck reconstruction is a restricted-class/range result, not the unrestricted reconstruction conjecture; hash collisions are candidates.
- Use a proved necessary direction if pruning by intermediate invariant; distinguish exact equivalence tests from necessary-invariant hashes.
- Restricted-class uniqueness is not ambient uniqueness unless membership is recovered from the deck or cross-class collisions excluded.

## Requirements

- **FR-001**: Read the full McKay paper/foundational construction-path argument and inspect maintained nauty/Traces or other Sage/nauty/GAP enumerators; reproduce the small graph-atlas control (n=3..6) and the P3 vs edge+isolated n=3 positive control.
- **FR-002**: Add a conditional computation-guidance decision rule: when the original mathematical quantifier ranges over pairs/tuples, derive the co-location/proof lemma before choosing an independent job array; define complete parent batches and within-batch exact checks; deduplicate overlapping witnesses and account for symmetry/exactness.
- **FR-003**: On a real fixed uniqueness/classification assignment requiring comparisons, choose a concrete mathematically justified parent relation, prove full extension/coverage and pair co-location, run independently verifiable complete batches through existing job machinery, and handle counterexamples/missing batches soundly.
- **FR-004**: Formalize the generic implication and task-specific coverage in Lean where feasible; compare with an optimized global join and current workflow under comparable compute and include a cross-shard collision control and class-boundary control; if global exact join is simpler, do not implement the cover.
- **FR-005**: Use existing computation guidance/exploration workflow/tools; no mandatory stage, new scheduler, hooks or bespoke enumerator unless maintained tools insufficient; accept only independently reviewed resolution of the unchanged comparison obligation with machine verification where appropriate. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The graph-atlas n=3..6 and cross-shard/class-boundary controls reproduce exact pair coverage and collision behavior.
- **SC-002**: A real assignment records a proved common-parent cover and complete exclusion/uniqueness or a verified counterexample for the unchanged obligation, with cost comparison against global join.
- **SC-003**: Any integration is conditional existing computation guidance/evaluated recipe only when beneficial, with no scheduler/stage/hooks.

## Assumptions

- Maintained nauty/Sage/GAP/NetworkX tools are preferred; no bespoke enumerator without justification.
- McKay's reported computation is finite-range evidence, not an autonomous-agent or unrestricted-conjecture result.
