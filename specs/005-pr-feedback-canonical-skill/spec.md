# The local harness runs the canonical PR-feedback skill

**Issue**: [dzackgarza/ai#39](https://github.com/dzackgarza/ai/issues/39), section "Current contract".

## Problem

The canonical skill is `skills/pr-feedback-triage` of `dzackgarza/ai-review-ci`; `opencode/skills/pr-feedback-triage` is already a symbolic link to it. The local adapter `opencode/workflows/pr-feedback-triage.js` still tells agents to run the deleted `check-review-threads` gate and restates procedure that the skill's cards own. The official Agent Skills validator does not run in the repository's test recipe.

## Solution

Thin the adapter, move each rule that only the adapter states into the canonical cards, add the validator to the existing test recipe, and prove the result on one real pull request.

## Requirements

- **FR-001 Adapter.** The adapter contains only: its arguments and their error messages; the orchestration (phases, routing of collected items by state, the one-for-one check of stable IDs, the agents that it starts); the paths of the cards that each agent reads; the input records of each agent. It contains no `check-review-threads`, no `CLOSE_GATE`, and no procedure sentence that a card owns.
- **FR-002 Cards own the rules.** Before a sentence leaves the adapter, its rule exists in a card of the canonical skill. A rule that no card states is added in `ai-review-ci`, under that repository's workflow. The cards name the collector (`scripts/triage_state.py`) as the validator of replies in each place that names the deleted gate.
- **FR-003 Preserved behaviour.** Collection of all relevant GitHub feedback; independent policy-routed B dispositions; first-principles C remediation; A's verified delivery and the reply on the original surface before resolution; stable identities; resumable OPEN-PENDING investigation. The collector, the reply field names, the disposition vocabulary and the order of the stages do not change.
- **FR-004 Pending invariant.** One collector test gives the collector one thread with a complete, valid reply, first unresolved and then resolved. Unresolved: the finding occurs once as pending and not as closed. Resolved: it is no longer pending. Only the reads from GitHub are fixed data. No tracked disposition report exists (`REVIEW_DISPOSITIONS.md` is not restored).
- **FR-005 Guidance routes to the skill.** `opencode/skills/git-guidelines` refers to the canonical skill for the remediation template and the no-ledger rule and restates neither. No tracked file of `ai` outside this directory contains `check-review-threads` or `REVIEW_DISPOSITIONS`.
- **FR-006 Validator.** The existing `test` recipe runs the official Agent Skills validator (`agentskills/agentskills`, through `uvx`, at a pinned revision) on each installed skill of the assembled vault, beside the existing link check. It prints the skill name and each message for a rejected skill and fails when one is rejected. Frontmatter that the validator rejects is corrected at the owner of each skill (for example a top-level `version` moves to `metadata.version`).
- **FR-007 Real use.** The installed `/pr-feedback-triage` command runs on one open pull request of the owner with at least one unresolved inline thread from another identity. Each originating feedback item gets its canonical reply on its own surface, and each inline thread is resolved after its reply. One comment on #39 records the pull-request URL and, for each item, its URL, disposition, reply URL and resolution state.

## Acceptance

- `rg -n "check-review-threads|REVIEW_DISPOSITIONS|CLOSE_GATE" .` finds nothing outside `specs/`.
- The collector test of FR-004 passes, and fails when a replied, unresolved thread is counted as closed.
- The `test` recipe fails for a skill whose `name` differs from its directory and passes on the corrected vault.
- The comment of FR-007 exists.

## Owner decisions

- **OD-1** When the validator rejects a skill that another repository owns and the correction is not a mechanical frontmatter move, the question goes to #39 with the validator's message. Default until the answer: that skill is listed in the recipe's output and does not fail the recipe.

## Out of scope

The empirical evaluation of the pre-filter (#14); resumable loops (#15); the GraphQL construction of the old extractor package, which #12 reports here for a decision.
