# Feature Specification: Evaluate canonical inherited structures before freezing shared Lean interfaces

**Feature Directory**: `specs/036-canonical-inherited-structures`

**Issue**: [dzackgarza/ai#88](https://github.com/dzackgarza/ai/issues/88)

**Status**: Draft

**Input**: Issue #88 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

When several agents formalize parts of a common mathematical theory, competing inherited data can cause downstream type mismatches and repeated repairs. Forgetful inheritance stores a canonical poorer structure in the richer structure and proves compatibility with its operations, making inheritance a projection rather than reconstruction. Current Mathlib at the target revision already implements examples (PseudoMetricSpace includes uniform/bornology, product EMetricSpace uses max distance and existing uniformity, replaceTopology/replaceUniformity use proved equality, SeminormedAddCommGroup proves dist_eq) and an overlapping-instance linter with limited scope. The issue asks for targeted guidance/diagnostics, not a hierarchy generator, general linter or new workflow.

## User Scenarios & Testing

### User Story 1 - Diagnose competing inherited structures at definition/integration time (Priority: P1)

**Independent Test**: Trigger on a new richer structure/concrete instance on an existing carrier or a type mismatch where pretty-printed types coincide.

**Acceptance Scenarios**:

1. Given a richer structure on a carrier with existing algebraic/order/topological data, When the worker diagnoses, Then it inspects fully elaborated declarations, projections and typeclass traces and distinguishes unintended competition from intentionally different structures.
2. Given structures mathematically supposed to agree, Then the worker searches existing builders/replace*/inducing constructors, proves compatibility with the canonical data, and constructs with that data instead of building a second instance then transporting consumers.

### User Story 2 - Test definitional coherence and repair frozen-target mismatches correctly (Priority: P1)

**Independent Test**: Use small scoped examples and existing linter/Lean diagnostics without suppressing legitimate diamonds or changing frozen targets.

**Acceptance Scenarios**:

1. Given candidate richer instance m and existing poorer U, When testing coherence, Then the worker checks the actual definitional equality (e.g. m.toUniformSpace = U by rfl) plus the compatibility theorem and a downstream theorem using both paths; extensional equality checks mathematical agreement, not definitional coherence.
2. Given a frozen target mismatch, When the diagnosis finds a compatible API/bridge, Then the worker uses it; if the released definition is defective, Then the actual defect is reported to its authorized statement owner rather than editing the frozen target.

### Edge Cases

- The max-metric product topology is mathematically the product topology; theorem does not make the Lean topology expressions definitionally equal.
- Installing an arbitrary existing instance without proving compatibility is wrong (discrete topology on ℝ differs from usual metric topology).
- The OverlappingInstances linter is a diagnostic with exclusions, not a completeness theorem; do not suppress warnings globally or forbid every diamond.
- For modules/nonfields or intentionally different structures, prove the actual relation or keep them distinct; never identify by axiom or priority.

## Requirements

- **FR-001**: Read the cited papers/MathComp examples and current Mathlib constructors/diagnostics at the pinned revision; reproduce the product-instance case and inspect actual lean-categories/history failures for evidence rather than inferring defects.
- **FR-002**: Extend existing statement/definition guidance and Lean diagnostics for the trigger: inspect elaborated declarations/projections/typeclass traces; distinguish competing canonical structures from intentional coexistence; search builders/replace*/inducing constructors and prove compatibility before constructing the richer instance.
- **FR-003**: Use small scoped examples to test intended definitional coherence and compatibility plus a downstream theorem; use the linter's actual scope; during proof work diagnose frozen-target mismatches before more lemmas, using existing compatible APIs/bridges or reporting a defective released definition to its owner.
- **FR-004**: Test on a real assigned mathematical development with real dependent consumers (preferably algebra/topology/modules/category structures), verifying complete original theorem(s) and consumer integration with restricted-axiom kernel check and independent mathematical review, comparing current vs targeted guidance on same fixed definitions/hypotheses.
- **FR-005**: Use existing Lean constructors/diagnostics; add a focused QC recipe only if repeated real cases establish the need, with objective definitional-equality scope; no general semantic hook, custom graph traversal, scheduler, reviewer role, workflow state or forbidden diamond. Implement only evidence-supported changes via Spec Kit. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The pinned product-instance and related constructors are reproduced/inspected and real multi-file failure evidence is recorded.
- **SC-002**: On a real assignment, the targeted guidance yields verified complete theorems/consumer integration with intended definitional coherence, restricted-axiom kernel checking and independent review.
- **SC-003**: Any integration is minimal in existing skill/diagnostics (or focused objective recipe only if justified), with no new hierarchy/linter/scheduler/hook.

## Assumptions

- Mathlib and lean-categories at their pinned revisions define the environment; no upgrade is required by this feature.
- Upstream examples show existing use of the pattern, not causal improvement in autonomous proving.
