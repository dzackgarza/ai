# Feature Specification: Evaluate source-anchored mathematical checkpoint extraction against scope and status drift

**Feature Directory**: `specs/042-source-anchored-checkpoints`

**Issue**: [dzackgarza/ai#94](https://github.com/dzackgarza/ai/issues/94)

**Status**: Draft

**Input**: Issue #94 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

At summary, extraction and restart boundaries, a generated continuation can change scoped claims/assumptions or promote unsupported statements while appearing fluent and schema-valid. Déglise's two-call harness produced changes such as replacing F=Q,L=Q(√2) with F=Q(√2) while still asserting nonmembership, and empty scratch artifacts followed by plausible structured records. SJC retains summary bullets based on a source-judge threshold, but its existential judge and previous-summary-as-source fail-open behavior are not suitable for mathematical fact admission. The native repository already has frozen hashed materials, subject bindings, receipts and substantive checkpoints; the question is source-judged compaction at that existing artifact boundary without a new memory store, review hierarchy or automatic promotion of model judgments.

## User Scenarios & Testing

### User Story 1 - Keep checkpoints as indexes to actual frozen mathematical artifacts (Priority: P1)

**Independent Test**: On real resume/compaction/structured return, use the frozen assignment, explicit proof/checkpoint files, exact tool evidence and selected source locators.

**Acceptance Scenarios**:

1. Given a checkpoint/return, When generated, Then it records scoped statements, remaining obligations and artifact locators rather than replacing the mathematics, without requiring private reasoning or a mandatory summary format.
2. Given a rewritten item consumed as an established lemma/obstruction, Then its originating proof/counterexample, full hypotheses/ambient objects/quantifiers/conclusion/dependencies/status are compared with the original; exact declarations/native checks are reused, mixed assertions split into supported and proposed parts.

### User Story 2 - Reopen and repair on changed scope or incomplete upstream work (Priority: P1)

**Independent Test**: Test source-anchored continuation on real multi-session assignments including the documented C022 distinction and unfinished/new-conjecture cases.

**Acceptance Scenarios**:

1. Given the C022 variants F=Q vs F=Q(√2) for u=1+√2, When a handoff is evaluated, Then source overlap alone is insufficient: the actual exact variant and q(u) membership are checked by computation/source evidence.
2. Given a truncated/interrupted extraction or new useful conjecture, Then a new proposal remains a search lead, not a fact or automatically deleted; an unchanged P and blind reviewer visibility/native proof acceptance are preserved.

### Edge Cases

- A valid citation or byte hash proves identity of bytes, not mathematical implication or truth.
- Successful parsing or normal extraction termination does not prove an upstream calculation; empty/truncated artifacts can accompany plausible records.
- SJC's whole-bullet gate can carry an unsupported conjunct and previous summaries can legitimize repetition; fail-open/external-judge behavior is not fact admission.
- Do not require private chain-of-thought or copy unrelated transcripts; new conjectures must not be erased solely for lacking prior source.

## Requirements

- **FR-001**: Read the cited papers/source and available run artifacts; compare SJC with actual native checkpoint/resume/source-retrieval behavior; inspect real assignments with multi-session continuity, ambient-field/hypothesis distinction, unfinished auxiliary proof and new useful conjecture, using C022/empty-artifact as calibration only.
- **FR-002**: At an existing resume/compaction/structured return, use only frozen assignment, explicit mathematical proof/checkpoint files, exact tool evidence and selected source locators; generate a locator-bearing index of scoped claims and remaining obligations, not a replacement for mathematics or mandatory summaries.
- **FR-003**: Before consuming a rewritten item as established, retrieve its originating proof/counterexample (not just summary), compare hypotheses/ambient objects/quantifiers/conclusion/dependencies/status, split mixed supported/proposed claims, keep novel proposals as proposals, and reopen/repair the source claim on changed hypothesis/missing dependency/ambiguous status.
- **FR-004**: Never treat successful parsing as proof of upstream calculation; if interrupted resume from the substantive mathematical checkpoint and complete the derivation; preserve P, blind reviewer visibility and native proof acceptance.
- **FR-005**: At a real handoff boundary compare ordinary native continuation with source-anchored continuation from the same fixed target/checked inputs/pre-boundary state/budget; verify emitted statements/evidence independently and report substantive completed obligations and resources, not summary labels/token volume/plumbing tests. Implement the simplest evidence-supported change in existing workflow/skill/authorized tool/recipe only; no new memory backend, custom scheduler, mandatory reviewer or automatic model-judgment promotion. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The C022/extraction calibration distinguishes the exact ambient-field variants and treats novel proposals/empty artifacts correctly.
- **SC-002**: The real handoff comparison records independently verified scoped statements/evidence and whether the successor advances or completes the unchanged original proposition with native verification where applicable.
- **SC-003**: Any integration uses existing workflow/skill/tool boundaries with no new memory backend/scheduler/hook/automatic semantic judge.

## Assumptions

- Existing protocol hashed materials, subject bindings, frozen receipts, native workflow and CONTRIBUTING reviewer isolation stand.
- Déglise/SJC are failure/benchmark evidence, not proof of an automatic remedy.
