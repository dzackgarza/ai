# Feature Specification: Evaluate trajectory-conditioned retry allocation within a fixed proof assignment

**Feature Directory**: `specs/033-trajectory-conditioned-retry-allocation`

**Issue**: [dzackgarza/ai#81](https://github.com/dzackgarza/ai/issues/81)

**Status**: Draft

**Input**: Issue #81 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

The native proof worker counts attempts, diagnoses failed candidates and returns to source scouting without charging another proof attempt. The research question is whether its authorized attempt budget can be spent on mathematically productive routes rather than resampling essentially the same failed candidate, using actual failure trajectories while keeping the same fixed proposition and assignment. The upstream policy is a local greedy estimate of next-attempt success from normalized proof-text similarity, error diversity and inverse attempt count with a cost penalty; it is not a mathematical impossibility result. Myopic utility can reject a productive information-gathering experiment, so diagnosis-driven retry and route changes must remain distinct from repeated independent samples.

## User Scenarios & Testing

### User Story 1 - Use actual failure trajectories to choose continue, return to scouting or change route (Priority: P1)

**Independent Test**: Apply trajectory-informed allocation inside existing solve/diagnose gates using actual candidate and diagnostic artifacts.

**Acceptance Scenarios**:

1. Given repeated attempts on an identical fixed goal, When the worker diagnoses the failure, Then it identifies the recurring mathematical obstruction, not merely a repeated error string, and chooses continue locally only when a specific new proof step is available, return to scouting for a missing construction/theorem, or select another justified route to the same P.
2. Given low predicted next-sample probability, Then it is never treated as impossibility; diagnostic/information-gathering actions are distinguished from repeated independent samples and textual diversity is not taken as mathematical novelty.
3. Given a changed environment error, Then it is not conflated with mathematical failure; verified lemmas/sketches and the original target are retained.

### User Story 2 - Compare policies only where real trajectory data support a statistical model (Priority: P1)

**Independent Test**: Compare current native method, simple diagnosis-driven retry and conditionally a fitted upstream model on real difficult tasks with calibration/evaluation split by theorem family.

**Acceptance Scenarios**:

1. Given a real assignment comparison, Then the original theorem, dependencies, allowed tools and resource budget stay fixed and calibration/evaluation are split by theorem or family to avoid near-duplicate leakage.
2. Given a trial, Then independent acceptance of the exact P or Not P and total tokens/compute/wall time including scouting and failed routes are reported, with no credit for cheaper unresolved outcomes, proof-state churn or gate compliance.

### Edge Cases

- A one-step threshold can exclude a productive experiment that unlocks a cheaper certain proof; preserve information-gathering actions.
- The upstream simulations use previously solved Putnam problems and replayed attempts; they are not evidence for open research or a universal optimal strategy.
- A failed tactic or low score never justifies a mathematical refutation or automatic budget reset.
- Preserve workflow-owned attempt limits and native statement/Comparator/independent review gates; no second run or task reselection.

## Requirements

- **FR-001**: Read v4 of the paper including estimator/experiment/transfer limitations, inspect feature normalization, data generation and replay code, and establish whether actual research failures involve repeated samples or evolving information-producing attempts.
- **FR-002**: Start with the cheapest native integration: guidance in existing solve-mathematical-task/diagnose-attempt gates and the research skill using actual candidate/diagnostic/scout/attempt artifacts; preserve verified lemmas/sketches, original target and existing attempt limits.
- **FR-003**: Reuse upstream replay/statistical machinery only where actual trajectory data support it; prefer the maintained scikit-learn implementation over a bespoke optimizer; no new scheduler, role, mandatory decomposition, ledger or semantic hook.
- **FR-004**: Compare current native method, simple diagnosis-driven retry policy and (only if supported) fitted trajectory model on real difficult source-proof formalizations and previously unresolved propositions with fixed theorem/dependencies/tools/budget and theorem-family calibration/evaluation split.
- **FR-005**: Measure independently accepted exact P/Not P with complete delivery obligations, total tokens/compute/wall time including scouting and failed routes, and the mathematical reason a changed action enabled/prevented success; do not credit cheaper unresolved outcomes, proof-state churn or gate compliance. Preserve existing assigned work/acceptance; implement only evidence-supported changes via Spec Kit. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: Real trials record whether actual failures were repeated samples or informative attempts, with fixed target/budget and family-split calibration/evaluation.
- **SC-002**: Any policy comparison reports independent exact P/Not P outcomes and total resources including failures; no score-based acceptance or budget reset occurs.
- **SC-003**: Any adopted change is minimal, lives in existing gates/skills, uses upstream machinery if supported, and preserves native acceptance.

## Assumptions

- The existing native proof loop, attempt budget and independent acceptance remain authoritative.
- Author-reported cost AUC reductions do not establish research-assignment efficacy.
