# Feature Specification: Evaluate effective singularity-analysis tail bounds for P-recursive positivity proofs

**Feature Directory**: `specs/041-precursive-positivity-tail-bounds`

**Issue**: [dzackgarza/ai#93](https://github.com/dzackgarza/ai/issues/93)

**Status**: Draft

**Input**: Issue #93 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

A universal coefficient positivity/bound claim for a P-recursive sequence can be blocked by unbounded enumeration or ineffective big-O arguments. The effective method combines a rigorous asymptotic tail enclosure from singularity analysis (Arb balls, exact differential operator, rigorous continuation and remainder) with an exact finite prefix check, proving every index rather than eventual positivity. The Canham example gives a cutoff of 50 and an explicit enclosure whose sign follows rationally. The method requires analytic applicability: the formal series must converge at zero and the chosen annihilating operator must be ordinary or regular singular at origin and used singularities with a finite nonzero dominant-singularity regime; a formal D-finite series may not converge, and an analytic series can have an operator irregular at zero. Audit flags: ignore_exponentially_small_term=True and mutable known_analytic default are unsafe; irregular endpoints can defeat the method; CAS balls are not a Lean proof.

## User Scenarios & Testing

### User Story 1 - Derive and verify an effective tail plus complete finite prefix (Priority: P1)

**Independent Test**: Use existing ore_algebra/Sage in the shared container where applicable, then transport to native proof acceptance.

**Acceptance Scenarios**:

1. Given a universal indexed claim from a polynomial-coefficient recurrence, When the worker applies the method, Then it proves the recurrence/initial data for the original sequence, checks uniqueness including singular recurrence indices, establishes the analytic applicability conditions, and computes an enclosure with a proved starting index.
2. Given the enclosure and N, Then the worker proves the uniform tail inequality by rational majorants, checks every prefix term 0≤n<N exactly from the recurrence, and composes the split to establish every index of the original statement.

### User Story 2 - Keep CAS discovery separate from native proof acceptance (Priority: P1)

**Independent Test**: Diagnose coarse bounds and integrate only justified analytic/interval certificates; never substitute a numerical sample or conditional theorem.

**Acceptance Scenarios**:

1. Given coarse bounds, Then the worker diagnoses connection uncertainty, slow residual decay, oscillation or failed analyticity and changes the mathematical route or valid estimate rather than accepting an unproved O-term.
2. Given a formal Lean proof requirement, Then the full analytic enclosure/majorant is justified in the existing formal library or kernel-checkable interval certificate under restricted axioms; finite arithmetic after the enclosure alone is not enough.

### Edge Cases

- Eventual positivity is not positivity at every index; a finite list of checked terms does not prove the tail.
- A series can be formally D-finite but not analytic at zero (a_n=n! example), and an analytic series can have an annihilator irregular at zero (product operator example); distinguish formal/convergent and operator regularity separately.
- ignore_exponentially_small_term suppresses global remainder and known_analytic default mutates; use fresh lists and never suppress remainder for a complete enclosure.
- A small ball around zero does not prove a singularity removable; prove analyticity/cancellation from the differential equation and initial conditions.

## Requirements

- **FR-001**: Read the full primary papers/notebook and ore_algebra continuation/truncation/singularity-analysis implementations; compare with direct recurrence positivity algorithms, hypergeometric forms and formal-library coverage.
- **FR-002**: Add a conditional method to existing computation guidance: prove recurrence/initial data/uniqueness, convert to the annihilating differential operator, prove convergence and ordinary/regular-singular applicability at origin and used singularities plus dominant-singularity conditions, compute a uniform enclosure with actual validity index (fresh analytic points, no suppressed remainder), prove the tail by rational majorants and check the finite prefix exactly.
- **FR-003**: Diagnose coarse bounds by mathematical cause and never accept eventual positivity, numerical samples, or a conditional analytic theorem as completion; a failed enclosure is not a counterexample or general decision procedure.
- **FR-004**: Reuse the existing Sage container and maintained ore_algebra only if warranted; formalize the analytic bridge via existing formal results or kernel-checkable interval certificates/majorants under native restricted axioms/Comparator; do not alter original P or introduce a trusted external oracle.
- **FR-005**: On a real hard outstanding research/formalization assignment where the route is appropriate, compare with current workflow on the fixed statement; acceptance is all-index original assertion or valid negation with independent review and native checked proof where required, not runtime/prefix reduction alone. Propose/implement the simplest warranted skill/recipe/dependency change via Spec Kit; no new stage/scheduler/plugin/hook. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The analytic applicability tests and unsafe implementation modes are documented and calibrated on the exact witnesses/controls.
- **SC-002**: A real assignment with an appropriate recurrence/D-finite statement establishes all-index positivity/bound or valid negation with exact prefix, proved tail and native/independent verification.
- **SC-003**: Any integration is conditional existing computation guidance/existing Sage dependency/recipe, no new machinery; cost/prefix reductions are secondary evidence.

## Assumptions

- Existing Sage container and native formalization boundary remain the tool owners.
- The Canham order-seven polynomial-coefficient recurrence is calibration; Bostan–Yurkevich may be a more direct route for the geometric uniqueness target if that is the actual goal.
