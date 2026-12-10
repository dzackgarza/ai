# The local harness runs the canonical PR-feedback skill

**Issue**: [dzackgarza/ai#39](https://github.com/dzackgarza/ai/issues/39), section "Current contract".

## Problem

The canonical skill is `skills/pr-feedback-triage` of `dzackgarza/ai-review-ci`; `opencode/skills/pr-feedback-triage` is already a symbolic link to it. The local adapter `opencode/workflows/pr-feedback-triage.js` still tells agents to run the deleted `check-review-threads` gate and restates procedure that the skill's cards own. The official Agent Skills validator does not run in the repository's test recipe.

## Established facts (2026-12-09)

- The adapter tells three of its agents to run `ai-review-ci check-review-threads` (adapter L30-L35, L271, L435, L499). `ai-review-ci` commit `14cbab42` deleted that command.
- The adapter is a Claude Code saved workflow (`export const meta`, `agent()`, `phase()`); no other harness runs it. It is installed nowhere: `~/.claude/workflows` does not exist and `just install` makes no workflow link.
- The collect card runs the collector as `python3 "$AI_SKILLS_DIR/pr-feedback-triage/scripts/triage_state.py"`. The variable is unset on this machine.
- The card `references/thread-resolution.md` names the deleted gate at L26, L32 and L139.
- The collector already validates replies (`triage_state.py` L388-L449, L557-L605): a failing reply gets `validation_errors` and its thread is `OPEN-PENDING`. It classifies a thread `CLOSED` only when the reply is complete and the thread is resolved (L512-L523, L593-L626). No collector test has a complete reply on an unresolved thread.
- Four rules of the adapter's prompts (L234-L500) have no sentence in a card.
- `git-guidelines/request-review/request-review.md` L211 names the wrong home of the remediation template (it is `references/remediation.md` L10-L39). `git-guidelines/operations/operations.md` L350 restates the no-ledger rule.
- The `test` recipe runs a Markdown link check, `check-skill-wikilinks` (Lychee on a copy of the vault), the skill-CLI tests and one fallback test. Nothing runs the official validator.
- The official validator accepts only the frontmatter fields `name`, `description`, `license`, `allowed-tools`, `metadata` and `compatibility`. Of 69 installed skills, 62 pass. Seven fail on extra fields only: `version` (`codebase-inspection`, `codex`, `jupyter-live-kernel`, `spike`, `test-driven-development`), `prerequisites` (`codebase-inspection`), `context` and `model` (`reading-transcripts`), `hooks` (`design-taste-frontend`). Claude Code reads `context`, `model` and `hooks`; no harness reads `version` or `prerequisites`.

## Solution

Thin the adapter, move each rule that only the adapter states into the canonical cards, add the validator to the existing test recipe, and prove the result on one real pull request.

## Requirements

- **FR-000 Install.** `just install` links `~/.claude/workflows` to `opencode/workflows`, so that `/pr-feedback-triage` exists in Claude Code. The collect card names the collector by the directory of the loaded `SKILL.md`, not by `$AI_SKILLS_DIR`.
- **FR-001 Adapter.** The adapter contains only: its arguments and their error messages; the orchestration (phases, routing of collected items by state, the one-for-one check of stable IDs, the agents that it starts); the paths of the cards that each agent reads; the input records of each agent. It contains no `check-review-threads`, no `CLOSE_GATE`, and no procedure sentence that a card owns.
- **FR-002 Cards own the rules.** Before a sentence leaves the adapter, its rule exists in a card of the canonical skill. A rule that no card states is added in `ai-review-ci`, under that repository's workflow. The cards name the collector (`scripts/triage_state.py`) as the validator of replies in each place that names the deleted gate.
- **FR-003 Preserved behaviour.** Collection of all relevant GitHub feedback; independent policy-routed B dispositions; first-principles C remediation; A's verified delivery and the reply on the original surface before resolution; stable identities; resumable OPEN-PENDING investigation. The collector, the reply field names, the disposition vocabulary and the order of the stages do not change.
- **FR-004 Pending invariant.** One collector test gives the collector one thread with a complete, valid reply, first unresolved and then resolved. Unresolved: the finding occurs once as pending and not as closed. Resolved: it is no longer pending. Only the reads from GitHub are fixed data. No tracked disposition report exists (`REVIEW_DISPOSITIONS.md` is not restored).
- **FR-005 Guidance routes to the skill.** `opencode/skills/git-guidelines` refers to the canonical skill for the remediation template and the no-ledger rule and restates neither. No tracked file of `ai` outside this directory contains `check-review-threads` or `REVIEW_DISPOSITIONS`.
- **FR-006 Validator.** The existing `test` recipe runs the official Agent Skills validator (`agentskills/agentskills`, through `uvx`, at a pinned revision) on each installed skill of the assembled vault, beside the existing link check. It prints the skill name and each message for a rejected skill and fails when one is rejected, except for the two skills of OD-1. In the five skills with `version` (one of them also has `prerequisites`), each field moves under `metadata` with its value unchanged.
- **FR-007 Real use.** The installed `/pr-feedback-triage` command runs on one open pull request of the owner with at least one unresolved inline thread from another identity. Each originating feedback item gets its canonical reply on its own surface, and each inline thread is resolved after its reply. One comment on #39 records the pull-request URL and, for each item, its URL, disposition, reply URL and resolution state.

## Acceptance

- `rg -n "check-review-threads|REVIEW_DISPOSITIONS|CLOSE_GATE" .` finds nothing outside `specs/`.
- The collector test of FR-004 passes, and fails when a replied, unresolved thread is counted as closed.
- The `test` recipe fails for a skill whose `name` differs from its directory and passes on the corrected vault.
- The comment of FR-007 exists.

## Owner decisions

- **OD-1** `reading-transcripts` (`context`, `model`) and `design-taste-frontend` (`hooks`) use frontmatter that Claude Code reads and the official validator rejects. The question goes to #39: keep the fields and exempt these two, or drop the fields. Default until the answer: the two skills do not change, the recipe prints them and does not fail for them.

## Out of scope

The empirical evaluation of the pre-filter (#14); resumable loops (#15); the GraphQL construction of the old extractor package, which #12 reports here for a decision.
