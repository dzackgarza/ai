# A recovery and isolation rule for long agent loops

**Issue**: [dzackgarza/ai#15](https://github.com/dzackgarza/ai/issues/15), section "Current contract".

## Problem

A coordinator gives the units of one assignment to workers through several rounds. A stop (for example at the usage limit) can fall before a unit's effect, after it and before its report, or in the middle of an edit. A fresh coordinator then repeats work, skips work, or throws away half-made work. A second writer in the same checkout can break the first writer's check or commit its files.

## Solution

No ledger, scheduler or new engine. Three rules and two decision diagrams, in one short reference card of the `procedure-enforcement` skill.

1. **The key lands with the effect.** A loop uses the plan that it already has. Each unit that writes has a stable key that lands on the same surface as its effect:

   | Loop | Key | Where it lands |
   | --- | --- | --- |
   | Task list | Task ID | The checkbox, in the same commit as the work |
   | PR feedback | The collector's finding ID | A commit trailer `Finding: <ID>`; the reply on the thread |
   | Runs of one checkout | Run ID | The pending gate of the run |

2. **After any stop, observe; do not trust a report.** For each unit the coordinator walks [`reconcile.dot`](../../opencode/skills/procedure-enforcement/references/reconcile.dot): it reads the effect surface for the key, checks for a live worker, then looks for unlanded changes and runs the unit's check. Half-made work is kept and continued.
3. **Before a second writer starts,** the coordinator walks [`execution-mode.dot`](../../opencode/skills/procedure-enforcement/references/execution-mode.dot). One writer for a checkout is the default. Parts of one unit run at the same time only when their paths and their checks are separate and no worker changes Git state; the unit's author lands them as one commit.

## Requirements

- **FR-001 Card.** `opencode/skills/procedure-enforcement/references/` gets the card with the three rules, the table and both diagrams (rendered from the `.dot` files, which move there). It says that `speckit-flow lanes` is the read of runs and holders.
- **FR-002 Links.** The dispatch step of `opencode/agents/orchestrator.md`, the runbook's lane section and the PR-feedback convergence card link to the card. None restates it.
- **FR-003 Incidents.** The card cites at least one real interruption and one real concurrent-writer conflict with a transcript or source locator. The PR #7 account alone is not an anchor.
- **FR-004 Demonstration.** One real run on real work in `~/ai` under the card, recorded on #15:
  - a stop before any effect of a unit: the unit is started once and one effect exists;
  - a stop after the effect landed and before any report: the unit is seen complete from its key, and no second worker starts;
  - a stop with half-made edits: a fresh worker continues from them;
  - two writers with one shared check, in a disposable worktree: first without the rule (the second writer's check fails on the first writer's half-made file), then serialized under the rule.
- **FR-005 Gaps.** When the demonstration shows a case that an existing mechanism (`speckit-flow`, the workflow YAML, the PR-feedback collector) gets wrong, the correction is its own bug run at that owner.

## Acceptance

- `dot -Tsvg` parses both diagrams, and each leaf of each diagram is reached by one case of the card or of FR-004.
- Each of the four demonstrations has its record on #15, with the external state read before and after.
- The three linking texts hold a link and no copy of a rule.

## Out of scope

State ownership wording (#21); PR-feedback integration (#39); task-bound commits (#50); mathematical search state (#53).
