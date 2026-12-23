# Feature Specification: Evaluate exact certificate campaigns with localized hard-case repair and speculative routes

**Feature Directory**: `specs/029-exact-certificate-campaigns`

**Issue**: [dzackgarza/ai#59](https://github.com/dzackgarza/ai/issues/59)

**Status**: Draft

**Input**: Issue #59 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Long exact certificate campaigns might finish difficult mathematical cases more effectively if ordinary scanning continues on independent cases while agents investigate isolated unresolved cases and possible global simplifications, with a separate checker combining only validated evidence. The current computation guidance already requires exact arithmetic, case checkpointing, coverage, unresolved retention and independent certificate replay; the missing decision rule is to distinguish a local inability to certify from a whole-reduction failure, continue independent cases, and test speculative uniform routes from checked samples without letting speculation retire cases. This is intra-assignment finite exact-computation coordination, not a new scheduler.

## User Scenarios & Testing

### User Story 1 - Continue independent cases while a hard case is repaired locally (Priority: P1)

**Independent Test**: Use the existing job-array/worker mechanism and a stable mathematical case index with separate outputs.

**Acceptance Scenarios**:

1. Given a finite case universe and an unresolved case, When the campaign continues, Then each unresolved case remains an obligation, only independent cases proceed, and no downstream calculation assumes the unresolved result.
2. Given a locally hard case, Then a specialist receives original parameters, encoding, exact failure and checker inputs and returns a new technique or counterexample; a replacement certificate is keyed to the same mathematical inputs and independently recomputed/validated.

### User Story 2 - Test speculative global routes without granting them authority (Priority: P1)

**Independent Test**: Use snapshots of checked cases to investigate a uniform lemma and retire cases only when coverage is proved.

**Acceptance Scenarios**:

1. Given checked samples suggesting a uniform shortcut, When an exploratory worker proposes a lemma, Then it is tested on unseen cases and a real proof is attempted; a plausible conjecture does not cancel productive independent work.
2. Given a new lemma, When it claims case coverage, Then only cases whose coverage is proved are retired; the final acceptance establishes the original P or Not P with all coverage and certificate implications independently verified.

### Edge Cases

- A counterexample to a speculative shortcut kills that shortcut, not the ongoing scan or the target.
- An unresolved case or repeated identical retry is not evidence against the mathematical claim.
- The released producer script processes repairs synchronously; it does not establish parallel speculative scheduling.
- Exact computational verification may be separate from Lean kernel checking; native statement/Comparator acceptance still governs when required.

## Requirements

- **FR-001**: Read the full Vasc proofs, released producer/checker/rebuild sources and the n=11 formalization if accessible; survey reusable certificate technologies for the chosen domain.
- **FR-002**: Extend the existing computation skill with concrete dispatch guidance (not a new mandatory stage): stable mathematical case identity, separate outputs, independent continuation, specialist repair of a locally hard case with original inputs/failure/checker inputs, and replacement certificate validation by an independent checker.
- **FR-003**: For patterns in checked cases, ask for a precise uniform lemma, test unseen cases and attempt a real proof; retire cases only with proved coverage. Distinguish local inability/retry from global reduction failure; never pass off a job count or printed PASS as proof.
- **FR-004**: Compare the existing serial/array workflow with localized exception repair plus independent continuation, and separately optional speculative simplification, on a real difficult exact computation in the research repositories with fixed mathematical inputs/result/budget.
- **FR-005**: Evaluate whether the original theorem is established with independent exact checking and native formal acceptance where required, comparing elapsed time and total compute including failed speculation. Implement only the simplest evidence-supported existing-skill/recipe integration; no new service, scheduler, task ledger or duplicate checker. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: Real campaign comparison uses a real exact computation with fixed inputs/budget and records original theorem/certificate status plus compute including failures.
- **SC-002**: Replacement certificates are checked against the same mathematical case inputs and coverage; unresolved cases remain explicit obligations.
- **SC-003**: Any change is limited to existing computation skill/recipe/integration only if the investigation identifies an actual improvement.

## Assumptions

- Existing computation guidance and native research-task acceptance remain authoritative.
- The issue's positive n=9 result is not generalized to arbitrary n or to autonomous-agent efficacy.
