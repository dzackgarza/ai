# Feature Specification: Evaluate certified dynamic-programming frontiers and backward support propagation

**Feature Directory**: `specs/046-certified-dp-frontiers`

**Issue**: [dzackgarza/ai#106](https://github.com/dzackgarza/ai/issues/106)

**Status**: Draft

**Input**: Issue #106 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Exact finite mathematical searches that repeatedly solve overlapping prefix/residual problems may be replaced by a certified state-transition frontier plus backward support propagation. The PB encoding introduces reified state predicates per layer, predecessor/choice implications, merge/subsumption implications and layer coverage disjunctions; a logged feasible witness plus terminal contradiction certifies infeasibility or a strictly improving bound. For support queries, use exact states (not relaxed/optimized dominance) and backward refutation to prove which choices cannot appear. The state-equivalence/subsumption criterion depends on the consumer: dominance that preserves an optimum can erase support for a feasible choice (two (1,2)/(1,1) items capacity 1). The result certifies the original PB problem, not that a particular DP program ran correctly; proof emission can cost over an order of magnitude more than fast unlogged DP, and existing solver/CSLib checker must be checked.

## User Scenarios & Testing

### User Story 1 - Prove a state frontier and backward support for the original finite search (Priority: P1)

**Independent Test**: Derive the state predicate from original mathematical data and use a maintained DP/checker or direct recurrence induction if simpler.

**Acceptance Scenarios**:

1. Given a finite search with stages/choices/terminal predicate, When the worker states a sufficient residual state, Then it proves initial coverage and exhaustive transition/merge implications for every covered state/choice/contradiction, and the terminal contradiction or improving-bound proof certifies the original problem.
2. Given a support query, Then exact states and reachable prefixes are retained and backward propagation proves exactly unsupported choices under the allowed domain; invalid dominance/cross-term omission that loses a feasible original witness is rejected by controls.

### User Story 2 - Verify both the checker and the original-object transfer (Priority: P1)

**Independent Test**: Use the pinned CSLib/VeriPB checker or maintained solver on the original encoded formula and prove the link to original objects.

**Acceptance Scenarios**:

1. Given an emitted proof log, Then it is checked against the original PB formula with the actual compatible checker/version and a Lean theorem links the conclusion to the original mathematical objects; proof-log volume or checker acceptance on a changed formula is not completion.
2. Given a real assignment with coupled terms (e.g. Gram matrix cross-term B^T u), Then the state retains the actual cross-term interface or proves a justified decomposition; no arbitrary finite truncation replaces an infinite target.

### Edge Cases

- An exact state-equivalence criterion depends on the consumer; dominance for optimum can lose support for an admissible choice.
- Identical aggregate states can have different prefix supports; retain incoming edges when querying earlier choices.
- For Gram partition G=[[A,B],[B^T,C]], equal partial norms do not imply equal cross terms; B^T u is an additional interface.
- The original supplement source tree was not fully obtained; CSLib Lean implementation was inspected but not built; do not assume every external log is accepted.

## Requirements

- **FR-001**: Read the full CP paper, supplemental code and maintained CSLib checker/DP modules; inspect actual dependencies/axiom closure; reproduce the mechanism/support-versus-optimum distinction including invalid coverage/merge controls.
- **FR-002**: When a real bottleneck is repeated search over common choices, inspect existing CAS/solver and prove a sufficient residual-state representation; prefer existing decision diagram/DP machinery and maintained checker formats; for PB-expressible problems investigate upstream solver/CSLib before bespoke proof logging; direct recurrence induction may be simpler.
- **FR-003**: Derive the state predicate from original mathematical data, prove state0/exhaustive transition/merge rules, generate covered layers preserving transition identities needed by the consumer, prove the terminal contradiction/bound or run backward support propagation (exact states for support), and transfer checked implications to the original proof; for long campaigns share only completed layer obligations with matching definitions/hypotheses/target.
- **FR-004**: Establish a sufficient state interface and full mathematical correspondence for a real outstanding exact mathematical assignment including an adversarial omitted-cross-term/invalid-dominance control, with independent review and kernel/Comparator verification where required.
- **FR-005**: Compare direct formal recurrence induction, existing exact solvers and proof-logged DP on the same genuinely difficult finite assignment, evaluating completion, state growth, search/replay cost and subsequent mathematical work benefit, not proof-log volume/workflow compliance. Implement the simplest warranted integration via Spec Kit; no new persistent role, scheduler, workflow ledger or compulsory decomposition; recipe/skill example only if reusable operation needs it. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The upstream mechanism, support/optimum controls and negative state cases are reproduced on pinned checker/version.
- **SC-002**: A real assignment proves the complete original theorem/exhaustive finite result with sufficient-state correspondence and kernel/Comparator verification where required, compared against existing methods with actual resource/benefit reporting.
- **SC-003**: Any integration is smallest warranted existing guidance/recipe change with no new scheduler/role/ledger/compulsory decomposition.

## Assumptions

- The existing computation/exploration guidance and native acceptance remain authority.
- CP experimental checking costs are feasibility evidence, not a superiority or open-problem result.
