# Feature Specification: Evaluate elaborator-derived blueprint dependencies for source-proof formalization

**Feature Directory**: `specs/027-elaborator-blueprint-dependencies`

**Issue**: [dzackgarza/ai#57](https://github.com/dzackgarza/ai/issues/57)

**Status**: Draft

**Input**: Issue #57 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Large source-proof formalizations involve interacting obligations. The question is whether elaborator-derived proof dependency information can select ready obligations and expose downstream consequences of repairing an incorrect auxiliary statement, without replacing the native allocator, reduction system or task ledger. The 2026-12-10 audit found that upstream LeanMarathon's graph is a lossy projection: it stops at annotated definitions and filters type edges/definition nodes, so it can miss dependencies needed for repair impact; the investigation must compare full semantic declaration dependencies, blueprint boundary edges and the projected scheduling graph.

## User Scenarios & Testing

### User Story 1 - Expose real dependencies for a genuine multi-theorem source formalization (Priority: P1)

**Independent Test**: Replay a pinned delivered blueprint and inspect extracted dependency closure against native queries.

**Acceptance Scenarios**:

1. Given a compiled snapshot and annotated source obligations, When dependency extraction runs, Then it distinguishes verified proof dependencies from proposed edges for unfinished sketches and records failed/missing extraction as unknown.
2. Given an annotated definition-mediated dependency, When comparing the projected graph with native axiom/dependency closure, Then the full dependency and its type/value components are available and projection loss is measured.

### User Story 2 - Use dependency context for readiness and repair impact without replacing native authority (Priority: P1)

**Independent Test**: Provide upstream/downstream context in run-owned scratch while the existing allocator and acceptance remain unchanged.

**Acceptance Scenarios**:

1. Given an unfinished node, When a proof attempt is considered, Then its unresolved prerequisites/dependency closure are inspected and a sorry-free body alone does not establish readiness.
2. Given a repaired false auxiliary statement, When the graph is re-extracted, Then affected downstream nodes are exposed and the original target/definitions/accepted task ordering remain fixed.
3. Given genuine dependency defects or a different auxiliary theorem is needed, Then the existing reduction and authorized planner route are used, not autonomous local task selection.

### Edge Cases

- Architect stops at any annotated declaration and LeanMarathon drops type edges/definitions; projection completeness is not a premise.
- Explicit dependencies for unfinished nodes must be encoded without maintaining a second graph; a sorry body reveals no future proof dependencies.
- Build success or a graph leaf is not source fidelity; dummy representations can compile without supplying real prerequisites.
- Do not import LeanMarathon's PR/Slurm orchestrator or a new scheduler; investigate independent already-authorized parallel tasks only.

## Requirements

- **FR-001**: Read the primary papers, LeanArchitect/LeanMarathon verifier and JSON schema; inspect explicit/proofUses annotations and replay one real delivered blueprint on its pinned toolchain.
- **FR-002**: Distinguish full semantic declaration dependencies (including definitions and type/value components), blueprint boundary edges and the projected proof scheduling graph; use the audit's definition-mediated separating example to calibrate any claimed coverage.
- **FR-003**: On a genuine multi-theorem source formalization, expose direct prerequisites/dependents for annotated obligations in run-owned scratch using LeanArchitect JSON or existing elaborator queries; record extraction failures/missing dependencies as unknown, never independent.
- **FR-004**: Compare the current workflow against using the dependency information for mathematical context and readiness decisions on fixed producer-approved targets; measure whether agents avoid circular/premature lemma use and repair correct definitions, with independent statement-fidelity review and native Comparator verification.
- **FR-005**: Preserve the original target, definitions, accepted task ordering, native allocator, reduction check and acceptance. No autonomous task selection, new scheduler, mandatory decomposition, task ledger or semantic hook. If useful, implement the smallest adaptation in existing workflow/Lean skill and focused recipe only if needed. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: A real delivered blueprint replay records extraction behavior, projection-loss comparison and proposed-versus-verified edges with pinned sources.
- **SC-002**: Real formalization comparison records correct mathematical outcomes, statement fidelity, exact target Comparator acceptance and resource/human-intervention costs.
- **SC-003**: Any adopted mechanism uses existing owners without replacing the allocator or adding a scheduler/ledger; otherwise the report records why not.

## Assumptions

- The native allocator and acceptance boundaries remain authoritative owners.
- The issue's question is exploratory; no adoption or mandatory stage is implied.
