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
- **FR-003 Commit check.** For a route with a task list, `git-stage.py commit` at the unit step refuses unless: a binding is open; no listed file is declared only by a unit that has not landed (a file that no unit declares lands, and the commit names it in a trailer `Spec-Kit-Undeclared:`, because planning cannot predict each file); the staged diff of `tasks.md` changes exactly the bound task boxes from unchecked to checked (or adds the bound unit's section, see "Returned work"). A refusal names the offending path or task ID. On success the commit message gets the trailer `Spec-Kit-Tasks: <IDs>`, and the helper appends `{unit, tasks, sha}` to `units.jsonl` in the run directory and closes the binding.
- **FR-004 Only the run's paths.** The helper commits only the paths that the run staged for the bound unit (`git commit -- <paths>` semantics), so a file that another agent staged stays staged and uncommitted.
- **FR-005 Unit publication.** Completing a unit triggers a push. The push step merges incoming changes from remote `main`, runs the normal push hooks and verifies that remote `main` contains the published commit. Another agent's staged or unstaged change to a path that the incoming commits do not change does not stop the push. A merge conflict, a local change to a path that the merge changes, or a failed check returns the Git or hook diagnostics to the worker.
- **FR-006 Other checkpoints.** The red-regression, specify, plan, checklist, tasks and repair commits, and the routes with no `tasks.md` (`bug`, `research`, `design-source`, `source`, `diagnose`), keep their present behaviour and need no binding.
- **FR-007 Agent's own commits.** In an enrolled repository the hook still accepts a `SPECKIT_TRIVIAL=1` commit and a commit that changes only workflow definitions or their runbook.
- **FR-008 Enrollment of `~/ai`.** After FR-001 to FR-007 land, the `install` recipe sets `git config speckit.nativeGit true` in `~/ai`.
- **FR-010 Returned work.** Work that a review returns on a task-list route is appended to `tasks.md` as tasks of a new unit and is bound like any other unit.
- **FR-009 Headless publication failure.** Reproduce the failure in `chat-on-steroids` on a host with no installed desktop app. The repair is a bug run in that repository: the push gate checks and does not install; the `install` recipe succeeds on such a host. Publication authorization and QC stay on.

## Defaults

- **Binding after [task decomposition](../../spec-kit/workflows/README.md#task-decomposition) (FR-002).** At the next execution gate, the previous binding has expired if the parent consumed a completed `decomposed` result for that exact parent, feature and ordered task list, and the feature has replaced the old unit. The ordinary `bind` command selects the first incomplete replacement with its own paths and the current base revision. This works even if the parent already resumed. A completed child alone cannot release a binding. All other open bindings remain in force.
- **Feature directory.** `bind` reads the feature from the run's own record: the work unit when it is a directory that holds `tasks.md`, otherwise the directory that `speckit-flow bind RUN_ID --feature DIR` recorded in the run directory. With neither it refuses and prints that command. It never reads the checkout-wide `.specify/feature.json`, which concurrent runs overwrite. `bind` reads the working-tree `tasks.md`; `binding.json` also holds `feature`.
- **`Paths:` patterns.** Each entry is a repository-relative file or a Git `:(glob)` pattern (gitglossary(7), pathspec magic `glob`: `**` crosses directories).
- **The run's paths (FR-003, FR-004).** The agent lists each file that it changed, one repository-relative file per line, in `commit-paths.txt` of the run directory, beside `commit-message.txt` (the committer names the paths, as git-commit(1) `--only`: "disregarding any contents that have been staged for other paths"). The unit commit takes the staged content of exactly those files and the feature's `tasks.md`. It refuses when the list is absent or a listed file has no staged change. A listed file that the bound unit or a landed unit declares lands; one that only units that have not landed declare is refused; one that no unit declares lands, and the helper writes it in `Spec-Kit-Undeclared:`. The agent writes no trailer. A unit lands when every one of its boxes is checked in `HEAD`.
- **Returned work (FR-010).** The staged `tasks.md` equals the `HEAD` text with the bound boxes checked; or, when `HEAD` has no heading of the bound unit, the `HEAD` text followed by that unit's section alone, with its boxes checked.
- **Merge without a clean index (FR-005).** The push step fetches remote `main`. When `FETCH_HEAD` is an ancestor of `HEAD`, it pushes with no move. When `HEAD` is an ancestor of `FETCH_HEAD` the target is `FETCH_HEAD`; when neither contains the other, the target is the merge from `git merge-tree --write-tree HEAD FETCH_HEAD` and `git commit-tree -p HEAD -p FETCH_HEAD` (git-merge-tree(1), USAGE NOTES). It moves the work tree with `git read-tree -m -u HEAD TARGET` (git-read-tree(1), two-tree merge: it refuses only a local change to a path that differs) and then `git update-ref refs/heads/main TARGET H`, where H is the `HEAD` SHA that it read first. `git pull` is not used: a merge refuses any index entry that differs from `HEAD`, also on paths that the remote did not change.
- **Own pushes (FR-007).** Outside a native step the push hook accepts a push declared with `SPECKIT_TRIVIAL=1 git push`, or one whose outgoing commits each change only `spec-kit/workflows/`. Its refusal names `SPECKIT_TRIVIAL=1 git push`.

## Acceptance

- `just test-task-bound-commits TaskBoundCommitTest.test_bind_after_consumed_decomposition` exercises the CLI with captured run data. Before consumption the previous binding stays open. After consumption the CLI binds the first replacement and refuses to overwrite it on a repeated call.
- A real assignment with two planned units gives two bindings, two native SHAs with the trailer, and two diffs, neither with the other's paths. Remote `main` contains the second SHA.
- A commit with no binding is refused. A commit that lists a file of the next unit is refused. A file that another agent staged, and that the run did not list, stays staged and outside the unit commit, also when the remote moved before the push. A commit with an undeclared path lands with its trailer. Each refusal is exercised through the real helper in a temporary repository.
- A `SPECKIT_TRIVIAL=1` commit and its `SPECKIT_TRIVIAL=1 git push`, a push of definition-only commits, and a red-regression commit still pass.

## Out of scope

Decomposition of a unit (`decompose.yml`), research-task Git handling, a change of hook QC.
