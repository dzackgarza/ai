# Workflow commits are bound to a planned task unit

**Issue**: [dzackgarza/ai#50](https://github.com/dzackgarza/ai/issues/50), section "Current contract".

## Problem

The `execute` gate of `owner-sdd.yml` tells the agent to choose and stage the first incomplete unit of `tasks.md`. `git-stage.py commit` then commits whatever is staged and records the run and the step. Nothing checks that the commit belongs to that unit, and no record ties the SHA to task IDs. In a shared checkout one run can also commit files that another agent staged.

## Established facts (2026-12-09)

Setting `speckit.nativeGit true` in `~/ai` with no other change fails in three ways: the hook for an enrolled repository refuses the two commits that an agent may make itself; the native commit step commits the whole staged index, so one run commits files that another agent staged; and the push stops after the remote moved or after a second run committed.

The headless publication failure in `chat-on-steroids` has a known cause: its push gate also installs the desktop app, so the push fails on a host with no installed app.

## Solution

The agent binds one unit before it edits. The Git helper refuses a commit without a binding or with content outside the bound unit, and records the SHA against the unit.

## Requirements

- **FR-001 Units in `tasks.md`.** The `tasks` stage writes each unit as a heading `### Unit <n>: <task IDs>` followed by a line `Paths: <path or glob>, ...` and the task checkboxes of the unit. The `speckit-tasks` skill text and the `tasks` gate state this form.
- **FR-002 Bind.** `speckit-flow bind RUN_ID` binds the first unit of `tasks.md` that has an unchecked task, writes `{unit, tasks, paths, base_sha}` to `binding.json` in the run directory, and prints it. It refuses when a binding is open or when the route has no `tasks.md`. The `execute` gate tells the agent to bind before the first edit.
- **FR-003 Commit check.** For a route with a task list, `git-stage.py commit` at the unit step refuses unless: a binding is open; no staged path is declared only by a unit that has not landed (a path that no unit declares lands, and the commit names it in a trailer `Spec-Kit-Undeclared:`, because planning cannot predict each file); the staged diff of `tasks.md` changes exactly the bound task boxes from unchecked to checked. A refusal names the offending path or task ID. On success the commit message gets the trailer `Spec-Kit-Tasks: <IDs>`, and the helper appends `{unit, tasks, sha}` to `units.jsonl` in the run directory and closes the binding.
- **FR-004 Only the run's paths.** The helper commits only the paths that the run staged for the bound unit (`git commit -- <paths>` semantics), so a file that another agent staged stays staged and uncommitted.
- **FR-005 Push check.** `git-stage.py push` and the pre-push hook accept an outgoing unit commit only when `units.jsonl` holds its SHA. When the remote moved, the push step rebases the run's unit commits onto the remote head, records the new SHAs and pushes; a conflict stops the step for the worker. It then reads the remote and confirms that it contains the commit.
- **FR-006 Other checkpoints.** The red-regression, specify, plan, checklist, tasks and repair commits, and the routes with no `tasks.md` (`bug`, `research`, `design-source`, `source`, `diagnose`), keep their present behaviour and need no binding.
- **FR-007 Agent's own commits.** In an enrolled repository the hook still accepts a `SPECKIT_TRIVIAL=1` commit and a commit that changes only workflow definitions or their runbook.
- **FR-008 Enrollment of `~/ai`.** After FR-001 to FR-007 land, the `install` recipe sets `git config speckit.nativeGit true` in `~/ai`.
- **FR-010 Returned work.** Work that a review returns on a task-list route is appended to `tasks.md` as tasks of a new unit and is bound like any other unit.
- **FR-009 Headless publication failure.** Reproduce the failure in `chat-on-steroids` on a host with no installed desktop app. The repair is a bug run in that repository: the push gate checks and does not install; the `install` recipe succeeds on such a host. Publication authorization and QC stay on.

## Defaults (decided in run 8b29fc63; design reviews in its run directory)

- **Feature directory.** `bind` reads the feature from the run's own record: the work unit when it is a directory that holds `tasks.md`, otherwise the directory that `speckit-flow bind RUN_ID --feature DIR` recorded in the run directory. With neither it refuses and prints that command. It never reads the checkout-wide `.specify/feature.json`, which concurrent runs overwrite. `bind` reads the working-tree `tasks.md`; `binding.json` also holds `feature`.
- **`Paths:` patterns.** Each entry is a repository-relative file or a Git `:(glob)` pattern (`**` crosses directories).
- **The run's paths (FR-003, FR-004).** The agent lists each file that it changed, one repository-relative file per line, in `commit-paths.txt` of the run directory, beside `commit-message.txt` (`git commit -- <paths>`). The unit commit takes the staged content of exactly those files and the feature's `tasks.md`. It refuses when the list is absent or a listed file has no staged change. A listed file that the bound unit or a landed unit declares lands; one that only units that have not landed declare is refused; one that no unit declares lands, and the helper writes it in `Spec-Kit-Undeclared:`. The agent writes no trailer. A unit lands when every one of its boxes is checked in `HEAD`.
- **Returned work (FR-010).** The staged `tasks.md` equals the `HEAD` text with the bound boxes checked; or, when `HEAD` has no heading of the bound unit, the `HEAD` text followed by that unit's section alone, with its boxes checked.
- **Replay (FR-005).** The push step replays the outgoing commits on the fetched remote head with `git merge-tree --write-tree --merge-base` and `git commit-tree`, moves the work tree with `git read-tree -m -u` (which refuses a local change to a path that the remote changed), and rewrites the SHAs in each `units.jsonl` of the checkout. The push check reads the `units.jsonl` of every run of the checkout.
- **Own pushes (FR-007).** Outside a native step the push hook accepts a push declared with `SPECKIT_TRIVIAL=1 git push`, or one whose outgoing commits each change only `spec-kit/workflows/`. FR-005 still applies to each outgoing commit with a `Spec-Kit-Tasks` trailer.

## Acceptance

- A real assignment with two planned units gives two bindings, two native SHAs with the trailer, and two diffs, neither with the other's paths. `git ls-remote` shows the second SHA on `main`.
- A commit with no binding is refused. A commit that stages a path of the next unit is refused. A commit with an undeclared path lands with its trailer. Each refusal is exercised through the real helper in a temporary repository.
- A `SPECKIT_TRIVIAL=1` commit and a red-regression commit still pass.

## Out of scope

Decomposition of a unit (`decompose.yml`), research-task Git handling, a change of hook QC.
