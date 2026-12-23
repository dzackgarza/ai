# Feature Specification: Execute the episodic proof-search comparison with a supported arm-binding interface

**Feature Directory**: `specs/025-episodic-proof-search-comparison`

**Issue**: [dzackgarza/ai#53](https://github.com/dzackgarza/ai/issues/53)

**Status**: Draft

**Input**: Issue #53 body and all its comments, including any specification-analysis corrections. Existing feature `specs/010-episodic-lean-proof-search` states the original research route. This feature owns the open #53 work with the 2026-12-12 audit's corrected experimental binding and the later comments, without editing 000–016.

## Problem and design rationale

The #53 research question asks whether restarting from reusable compiler-checked proof sketches and selectively exploring genuinely different mathematical routes settles more fixed Lean propositions than repeated complete submissions. `specs/010` already specifies the basic AlphaProof Nexus mechanism and comparison, but the 2026-12-12 analysis found a HIGH incompatibility: the native proof run has one solution module and one run-global attempt counter and terminates on acceptance, so it cannot directly host two isolated, equally budgeted arms and collect a Comparator result from each. Later comments add evidence about non-monotone routes, shared in-flight lemmas, operationally distinct Lean states, proof-dependency profiles, shared-witness reopening, route assumption context, replaying reusable lemmas outside speculative context, and normalized case splits; they advance the same experiment and do not change its acceptance or add discovery/scheduling machinery.

## User Scenarios & Testing

### User Story 1 - Run the basic sketch-retention mechanism on real fixed assignments (Priority: P1)

**Independent Test**: Execute the basic mechanism in isolated scratch while native acceptance remains authoritative.

**Acceptance Scenarios**:

1. Given a fixed producer-approved P, When an episode edits a Lean sketch, Then it starts from the last compiler-checked sketch, the exact P, applicable sources, notes and Lean feedback; a failed compilation does not displace the last valid sketch.
2. Given a scratch placeholder, When acceptance is evaluated, Then only a native Comparator-accepted term of P or Not P settles the task; a reduction still passes `check-reduction` and cannot count as proof of P.
3. Given an alternate route proves a checked reusable lemma, When the worker returns to the first route, Then the lemma transfers with its dependencies rather than restarting both proofs.

### User Story 2 - Compare arms with equal budgets through a supported interface (Priority: P1)

**Independent Test**: Bind both arms to the same accepted statement export and toolchain with separate candidate and resource accounting and actual Comparator checks.

**Acceptance Scenarios**:

1. Given two arms inside one experiment, When results are collected, Then each arm has its own isolated scratch/candidate files and equal episode/resource budget, and neither receives the other's solution before its result is recorded.
2. Given an accepted candidate in either arm, Then the native Comparator/kernel check verifies the exact same P and the report records accepted P, accepted Not P or unsettled with costs including failures.
3. Given the existing native proof submission boundary, When the experiment runs, Then intermediate experimental checks stay outside authoritative imports/publication and do not bypass the one authorized native proof submission.

### Edge Cases

- A run-global native attempt counter cannot be used as an arm-local counter; a concrete supported comparison interface must be identified before T003.
- A timeout or failed search is unsettled, not a disproof or evidence for the other arm.
- Operationally distinct Lean states, not merely different tactic scripts, matter for route diversity; exact-goal caching is only valid when keyed on full local context, dependencies and toolchain.
- Comments proposing population selection remain conditional on arm B losing insights or cost being the problem; no Elo service or database is built.

## Requirements

- **FR-001**: Read the primary paper's §§2, 3, 5, Appendices A.1–A.2 and released artifacts; record what the basic agent keeps between episodes and what its validator checks, with source-specific corrections (do not re-verify a third party's released proof as a closure requirement).
- **FR-002**: Implement/execute the basic mechanism in run-owned scratch: last compiler-checked Lean sketch outside solution/dependency exports, `sketch-notes.md` with next unresolved goal and what approaches established or ruled out, fresh episode inputs, and checked alternate-route lemma transfer with dependencies.
- **FR-003**: Keep native acceptance unchanged: only native Comparator-accepted `P` or `Not P` settles; checked reduction cannot substitute; failed search is unsettled; no speculative commit on main.
- **FR-004**: Before the real comparison, establish a concrete supported comparison interface binding two isolated, equally budgeted arms to the same accepted statement export and toolchain with separate candidate/resource accounting and actual Comparator checks; intermediate experiments remain outside authoritative imports and publication.
- **FR-005**: Compare arms on at least one previously unsettled proposition and one known source-proof formalization with identical producer-approved P, dependencies and budget; report accepted P/Not P/unsettled, cost in submitted candidates, episodes and tokens including failures, and transferred argument/lemma. `sorry` counts and gate advances are not results.
- **FR-006**: Test the conditional population/route-selection arm only when arm B loses insights a second route had or cost is the problem, using existing scratch artifacts; reuse dependency-profile/assumption-context/replay evidence where it changes the experiment without building a scheduler, database or new verifier.
- **FR-007**: Two targets give no success rate; adoption remains the owner's decision on #53 in every outcome. Default no adoption. If adopted, encode the simplest useful mechanism in existing `research-task.yml` and proof skill(s), run `just pin-research-blobs`, and preserve existing immutable runs.
- **FR-008**: Record one report with reading notes, targets, per-arm results, costs and decision; link a summary comment on #53. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: Each target has a real result for each arm with a Comparator log for every accepted result and explicit unsettled status otherwise.
- **SC-002**: The comparison interface uses separate arm accounting and neither arm sees the other's solution before recording its result.
- **SC-003**: No scratch file enters a solution module, dependency export or main-branch commit of a research repository.
- **SC-004**: The report and adoption question are on #53 with evidence, or no adoption is recorded on the owner's decision.

## Assumptions

- Existing `specs/010` remains unchanged; this feature supplies the missing planning detail and completes the shared research record.
- The primary paper's reported gains do not establish a local success rate; two targeted assignments are calibration, not a population estimate.
