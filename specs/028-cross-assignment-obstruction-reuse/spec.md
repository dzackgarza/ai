# Feature Specification: Evaluate scoped reuse of evidence-backed mathematical obstructions across assignments

**Feature Directory**: `specs/028-cross-assignment-obstruction-reuse`

**Issue**: [dzackgarza/ai#58](https://github.com/dzackgarza/ai/issues/58)

**Status**: Draft

**Input**: Issue #58 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Related mathematical assignments could reuse evidence-backed obstructions and techniques without importing an earlier problem's assumptions or treating failed search as impossibility. The current repository has run-owned scout/attempt artifacts, agent-memory scopes and prior run locators, but the inspected scout/diagnosis gates do not specifically retrieve prior mathematical obstructions across assignments. The proposed small extension starts from existing agent-memory queries and authorized prior run artifacts, not a second memory store, graph, curator, scheduler or per-attempt report.

## User Scenarios & Testing

### User Story 1 - Retrieve bounded evidence-backed prior obstructions at scout or obstruction (Priority: P1)

**Independent Test**: Query existing mathematical objects, hypotheses and required construction against existing memory/prior artifacts and read the original evidence.

**Acceptance Scenarios**:

1. Given a related assignment, When recall runs, Then it retrieves the exact claim, domain, hypotheses, source run/revision and proof or counterexample, and reads the original evidence before use.
2. Given a counterexample to an auxiliary claim under other hypotheses, Then it excludes that claim only under matching conditions; altered hypotheses are checked against the new problem.
3. Given a failed tactic or timeout, Then it is not recorded as a mathematical obstruction. A tentative claim is a lead, not an admissible premise.

### User Story 2 - Measure whether recall changes the mathematical argument (Priority: P1)

**Independent Test**: Compare native scout/diagnosis with scoped recall on related hard assignments including a tempting rejected approach and altered hypotheses.

**Acceptance Scenarios**:

1. Given paired trials on the same fixed target, Then resources, statement binding and permitted source access match and held-out tasks exclude answer-bearing context.
2. Given a changed argument or avoided dead end, Then independent verification establishes the original P or Not P and the report distinguishes same-task resume from transfer to another task.

### Edge Cases

- A remembered counterexample for arbitrary rings does not prohibit the claim for Noetherian local rings; hypotheses must match.
- An informal remembered claim is a lead; an importable formal lemma must be type-correct in the pinned environment.
- Retention/call counts and lesson counts are not success measures; no semantic hook or parallel ledger is justified.
- Permitted prior artifacts and agent-memory scopes limit recall; no second memory backend is created.

## Requirements

- **FR-001**: Inspect the full upstream KB/Ansatz recall code, run records and current agent-memory query/scope semantics, to the extent available.
- **FR-002**: Start from existing agent-memory queries and authorized prior run artifacts; define a bounded recall step for scout and genuine obstructions using current mathematical objects, hypotheses and required construction as query, returning exact claim/domain/hypotheses/provenance and evidence.
- **FR-003**: Require local justification and original-evidence reading: a counterexample excludes an auxiliary claim only with matching hypotheses; failed search is not an obstruction; informal recall is not an admissible premise; keep transient state in run artifacts and persist durable lessons only through existing memory policy/authorized scope.
- **FR-004**: Evaluate native scout/diagnosis versus scoped evidence-backed recall on genuinely related difficult research/formalization assignments, including one where a previously rejected approach is tempting and one where altered hypotheses make it viable; match resources, target, binding and source access and distinguish resume from transfer.
- **FR-005**: Use independent verification of the original P or Not P with complete delivery and total resource cost as primary outcome; retrieval calls, lesson counts or administrative output are not success. If useful, implement the minimal change in existing Spec Kit prompts and research skill/agent-memory integration; no semantic hook, parallel ledger, memory store, graph, curator or scheduler. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: Recall retrieves only bounded, provenance-bearing evidence and checks hypotheses against the new assignment before reliance.
- **SC-002**: The real-assignment comparison records independent proof/refutation outcomes and total costs, distinguishing transfer from same-task resume.
- **SC-003**: Any implementation uses existing memory/workflow owners with no new store/scheduler/hook, or the report states why no change is warranted.

## Assumptions

- Existing `.agent-memory.toml` scopes and runbook ownership of durable lessons stand.
- The upstream two-month totals and v2 ablations do not isolate cross-project recall efficacy.
