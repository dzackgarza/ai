# Workflow commits are bound to a planned task unit

**Issue**: [dzackgarza/ai#50](https://github.com/dzackgarza/ai/issues/50), section "Current contract".

## Problem

The `execute` gate of `owner-sdd.yml` tells the agent to choose and stage the first incomplete unit of `tasks.md`. `git-stage.py commit` then commits whatever is staged and records the run and the step. Nothing checks that the commit belongs to that unit, and no record ties the SHA to task IDs. In a shared checkout one run can also commit files that another agent staged.

## Solution

The agent binds one unit before it edits. The Git helper refuses a commit without a binding or with content outside the bound unit, and records the SHA against the unit.

## Requirements

- **FR-001 Units in `tasks.md`.** The `tasks` stage writes each unit as a heading `### Unit <n>: <task IDs>` followed by a line `Paths: <path or glob>, ...` and the task checkboxes of the unit. The `speckit-tasks` skill text and the `tasks` gate state this form.
- **FR-002 Bind.** `speckit-flow bind RUN_ID` binds the first unit of `tasks.md` that has an unchecked task, writes `{unit, tasks, paths, base_sha}` to `binding.json` in the run directory, and prints it. It refuses when a binding is open or when the route has no `tasks.md`. The `execute` gate tells the agent to bind before the first edit.
- **FR-003 Commit check.** For a route with a task list, `git-stage.py commit` at the unit step refuses unless: a binding is open; each staged path matches the bound `Paths` or is the feature's `tasks.md`; the staged diff of `tasks.md` changes exactly the bound task boxes from unchecked to checked. A refusal names the offending path or task ID. On success the commit message gets the trailer `Spec-Kit-Tasks: <IDs>`, and the helper appends `{unit, tasks, sha}` to `units.jsonl` in the run directory and closes the binding.
- **FR-004 Only the run's paths.** The helper commits only the paths that the run staged for the bound unit (`git commit -- <paths>` semantics), so a file that another agent staged stays staged and uncommitted.
- **FR-005 Push check.** `git-stage.py push` and the pre-push hook accept an outgoing unit commit only when `units.jsonl` holds its SHA.
- **FR-006 Other checkpoints.** The red-regression, specify, plan, checklist, tasks and repair commits, and the routes with no `tasks.md` (`bug`, `research`, `design-source`, `source`, `diagnose`), keep their present behaviour and need no binding.
- **FR-007 Agent's own commits.** In an enrolled repository the hook still accepts a `SPECKIT_TRIVIAL=1` commit and a commit that changes only workflow definitions or their runbook.
- **FR-008 Enrollment of `~/ai`.** After FR-001 to FR-007 land, `git config speckit.nativeGit true` is set in `~/ai`.
- **FR-009 Headless publication failure.** Reproduce the chat-on-steroids headless publication failure of the original issue at its owner. When it still occurs, the repair is a separate bug run there; publication authorization and QC stay on.

## Acceptance

- A real assignment with two planned units gives two bindings, two native SHAs with the trailer, and two diffs, neither with the other's paths. `git ls-remote` shows the second SHA on `main`.
- A commit with no binding is refused. A commit that stages a path of the next unit is refused. Each refusal is exercised through the real helper in a temporary repository.
- A `SPECKIT_TRIVIAL=1` commit and a red-regression commit still pass.

## Out of scope

Decomposition of a unit (`decompose.yml`), research-task Git handling, a change of hook QC.
