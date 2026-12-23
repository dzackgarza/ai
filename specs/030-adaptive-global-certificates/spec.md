# Feature Specification: Evaluate adaptive constraint and PSD-direction generation for global exact certificates

**Feature Directory**: `specs/030-adaptive-global-certificates`

**Issue**: [dzackgarza/ai#61](https://github.com/dzackgarza/ai/issues/61)

**Status**: Draft

**Input**: Issue #61 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

A mathematical worker seeking a single global exact certificate for a fixed inequality or extremal bound currently faces a prohibitive fully materialized optimization. The candidate technique adaptively builds violated graph constraints and useful PSD directions, evaluates the global maximum over the exact domain, exactifies factor vectors, and independently verifies every coefficient. Current computation guidance already requires exact checking, bounded jobs and certificate-backed reductions; the missing technique is how to search for a global certificate when full materialization is infeasible. This differs from #59 case repair and #65 enumeration; here one certificate couples constraints.

## User Scenarios & Testing

### User Story 1 - Use a maintained restricted-master/global-separation loop (Priority: P1)

**Independent Test**: Implement/investigate the loop using existing LP/SDP backends and exact arithmetic on a real hard assignment.

**Acceptance Scenarios**:

1. Given fixed original P, bound target, proved certificate criterion and exact domain, When the worker runs a restricted solve, Then the global candidate is evaluated over the entire domain or a proved separation oracle, and exactification rounds factor vectors and recomputes every coefficient.
2. Given restricted infeasibility or numerical exhaustion, Then it is not treated as impossibility; floats stay out of proof artifacts and only an independently checked exact certificate U≤B0 with the criterion yields P.

### User Story 2 - Distinguish the actual bottleneck and preserve native trust (Priority: P1)

**Independent Test**: Compare direct SDP, constraint-only, direction-only and joint adaptation on a real assignment with fixed target/model/resources.

**Acceptance Scenarios**:

1. Given an improvement-of-bound target, Then a better but insufficient bound is not completion; only the requested improvement or exact conjecture is established.
2. Given a kernel-checkable requirement, Then compiler-trust/native_decide axioms are not silently accepted; a small reflected checker with proved soundness or existing restricted-axiom acceptance is required.

### Edge Cases

- A negative eigenvector is not a counterexample to the mathematical theorem.
- Deletion-averaging/automorphism compression is mathematical compression, not sampling.
- The upstream Lean axiom log uses Lean.ofReduceBool/Lean.trustCompiler; that is not the usual restricted-axiom kernel replay.
- The upstream full campaign supervisor is Windows-specific; do not assume Linux portability.

## Requirements

- **FR-001**: Read the full paper and upstream solver/evaluator/Lean implementation; inspect the actual restricted LP/dual, negative eigendirection selection, complete pricing/gap and exactification checks.
- **FR-002**: At a computation obstruction, prompt the researcher to look for an applicable literature-derived exact certificate criterion and complete separation oracle before increasing full-solver budget; implement/investigate the restricted-master/global-max loop with exact factor rounding and full coefficient verification.
- **FR-003**: Compare direct SDP, constraint-only, direction-only and joint adaptation on a genuinely hard original assignment (polynomial inequality, packing or justified lattice bound) with fixed target/model/comparable resources; investigate whether the coefficient oracle or model is the bottleneck.
- **FR-004**: Reproduce exact certificates independently, audit target-to-certificate implication and domain coverage, and satisfy native restricted-axiom/Comparator acceptance rather than upstream compiler-trust; keep a better-but-insufficient bound distinct from completion.
- **FR-005**: Use existing LP/Sage/Lean tooling and a project-native focused recipe only where warranted; no new orchestration role, scheduler, Git hook, mandatory stage, standalone ledger or silent axiom relaxation. Implement only evidence-supported changes. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: A real assignment comparison records the exact certificate implication, coverage, independent exact verification and native acceptance status for the original P or its negation.
- **SC-002**: Floats are only discovery; exactified certificates are independently verified and no compiler-trust axiom is silently accepted.
- **SC-003**: Any integration uses existing skill/tooling with measured benefit; otherwise the report records the finding.

## Assumptions

- Existing computation guidance and research-task fixed-P certificate-backed reduction remain the authority.
- The upstream bound improves a Turán density bound and does not resolve the 5/9 conjecture.
