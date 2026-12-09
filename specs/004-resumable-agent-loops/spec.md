# Which recovery and isolation practices preserve progress in long agent loops

**Issue**: [dzackgarza/ai#15](https://github.com/dzackgarza/ai/issues/15), section "Current contract". Research route: the deliverable is evidence and, where the evidence requires it, the smallest change at the owner of a mechanism.

## Question

Across the native long-horizon workflows, which existing mechanisms let interrupted work resume and reach its original acceptance, with no duplicated and no skipped work, and what is missing?

## Requirements

- **FR-001 Inventory of what exists.** For each mechanism, state what it records and what it resumes from, with source locators: native run records and `speckit-flow next`/`resume`; the lane index and the orchestrator's handling of held runs and worktree reclaim; Control Plane and harness session resume; the OPEN-PENDING recovery of the canonical PR-feedback collector; shared-worktree ownership rules.
- **FR-002 Incidents.** Recover real incidents with transcript or source anchors: at least one usage-limit or other interruption of a multi-round loop, and at least one concurrent-writer conflict. The PR #7 account alone is not an anchor. The December 9 lane-blocking defect is corrected and is context only.
- **FR-003 Two interruption cases.** On a real run, show recovery from (a) an interruption before an external effect (a push, a GitHub reply) and (b) an interruption after the effect succeeded and before its acknowledgment was recorded. For each, read the external state (remote ref, thread state) and show that the resumed run neither repeats the effect nor skips it.
- **FR-004 Isolation comparison.** On real overlapping files and shared Git state (index, HEAD, stash), compare: one shared tree with serialized writers; one shared tree with disjoint files; isolated worktrees. Record what each prevents and what it costs.
- **FR-005 Result.** One table: mechanism, the cases for which it is sufficient, the case that it misses. For each miss, adapt the simplest supported mechanism at its owner (the workflow YAML, `speckit-flow`, or `ai-review-ci` for PR feedback). Each such change is its own bug or feature run with its own test. No resume ledger and no scheduler is added.
- **FR-006 Proof of effect.** For each change of FR-005, a real interrupted piece of work resumes and reaches its original acceptance with no unrelated change. A plumbing test alone does not count.
- **FR-007 Record.** The inventory, the incidents, the two demonstrations, the comparison and the table go in one report in `docs/` of this repository, and a summary comment on #15 links it.

## Acceptance

- Each incident has an anchor that opens.
- Each of the two interruption cases has the external-state readback before and after the resume.
- The table of FR-005 has no mechanism without a stated limit or "none found in the tested cases".

## Out of scope

State ownership wording (#21); PR-feedback integration (#39); mathematical search state (#53).
