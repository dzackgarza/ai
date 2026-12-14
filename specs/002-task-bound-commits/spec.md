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
- **FR-002 Bind.** `speckit-flow bind RUN_ID` binds the first ready unit in the assigned feature's declared order, writes `{unit, tasks, paths, base_sha, feature}` to `binding.json` in the run directory, and prints it. It refuses when a binding is open or when the route has no `tasks.md`. The `execute` gate tells the agent to bind before the first edit.
- **FR-003 Commit check.** For a route with a task list, `git-stage.py commit` at the unit step refuses unless: a binding is open; no listed file is declared only by a unit that has not landed (a file that no unit declares lands, and the commit names it in a trailer `Spec-Kit-Undeclared:`, because planning cannot predict each file); the staged diff of `tasks.md` changes exactly the bound task boxes from unchecked to checked (or adds the bound unit's section, see "Returned work"). A refusal names the offending path or task ID. On success the commit message gets the trailer `Spec-Kit-Tasks: <IDs>`, and the helper appends `{unit, tasks, sha}` to `units.jsonl` in the run directory and closes the binding.
- **FR-004 Only the run's paths.** The helper commits only the paths that the run staged for the bound unit (`git commit -- <paths>` semantics), so a file that another agent staged stays staged and uncommitted.
- **FR-005 Unit publication.** Completing a unit triggers a push. The push step merges incoming changes from remote `main`, runs the normal push hooks and verifies that remote `main` contains the published commit. Another agent's staged or unstaged change to a path that the incoming commits do not change does not stop the push. A merge conflict, a local change to a path that the merge changes, or a failed check returns the Git or hook diagnostics to the worker.
- **FR-006 Other checkpoints.** Planning checkpoints need no binding. Validate task lists before publication and before implementation. Routes without a task list (`bug`, `research`, `design-source`, `source`, `diagnose`) keep their present behaviour.
- **FR-007 Agent's own commits.** In an enrolled repository the hook still accepts a `SPECKIT_TRIVIAL=1` commit and a commit that changes only workflow definitions or their runbook.
- **FR-008 Enrollment of `~/ai`.** After FR-001 to FR-007 land, the `install` recipe sets `git config speckit.nativeGit true` in `~/ai`.
- **FR-010 Returned work.** Work that a review returns on a task-list route is appended to `tasks.md` as tasks of a new unit and is bound like any other unit.
- **FR-009 Headless publication failure.** Reproduce the failure in `chat-on-steroids` on a host with no installed desktop app. The repair is a bug run in that repository: the push gate checks and does not install; the `install` recipe succeeds on such a host. Publication authorization and QC stay on.

## Dependency contract and repair plan

[itree US3](https://github.com/dzackgarza/itree/blob/e32c566/specs/001-issue-owned-execution/spec.md#us3-select-a-work-unit-then-a-task) shows why task prerequisites matter. A recorder can need the service foundation while service cutover needs the recorder. Blocking the two whole issues on each other would prevent both from starting.

**FR-011 Local task graph.** Use the [itree v1 task reader](https://github.com/dzackgarza/itree/blob/e32c566/src/itree/tasks.py) on the existing `tasks.md`, preserving each task's ID, description, acceptance, completion, unit, paths and focused preparation. Each task belongs to exactly one unit in document order. Require explicit prerequisites, including an empty list for a root. A qualified task reference resolves to exactly one local feature by its owning GitHub issue link in the task list title. Reject absent or ambiguous providers. Local references need no issue. Keep the records in Git. Generate the DOT graph from these records in the run directory. Do not maintain another authored list or write issue state.

**FR-012 Validation.** Check task generation, repairs, decomposition and analysis of existing lists. Use the candidate that will be published. Reject malformed or missing records, duplicate IDs or prerequisites, mismatched groupings, unresolved references, cycles between tasks or indivisible units, reversed order inside a unit and completion ahead of prerequisites. Identify the offending tasks or document. An old list needs explicit planning before use. Preserve prior evidence and bindings. Independent review still checks for omitted prerequisites against actual callers.

**FR-013 Readiness.** Select an unfinished unit only if every prerequisite outside it has landed. A provider earlier in the same unit can land with its consumer. Keep the assigned feature fixed. When no unit can start, name the unfinished prerequisites without writing a binding or claiming completion. Consult committed checkboxes at binding and recheck eligibility at commit. Dirty or staged progress cannot release another unit. Keep FR-003, including an appended returned unit inside the itree document.

Repair the first-unchecked selection in the shared Git helper. Reuse the itree parser and NetworkX for directed graph operations. Validate the generated DOT with Graphviz. Apply the same check at the workflow's planning and task boundaries. Keep independent reviews and native Git checkpoints.

Acceptance uses the real `speckit-flow bind` regression in `TaskBoundCommitTest.test_bind_respects_cross_feature_prerequisites`. Verify the ready sibling, no ready work, release after the provider lands, unresolved and cyclic references, and the native planning and commit checks in disposable Git repositories. Verify the unchanged suffix, grouped unit and returned-work contracts. Use the existing focused recipe and native workflow parser.

## Repository assignment before binding

**FR-014.** A repository worker asks `speckit-flow assign OWNER/REPO` once for the next available task. At 36c0ce60 the graph checked all prerequisites but returned ready units for just one feature. A worker waiting for a recorder could not discover its runnable provider from that result. Use [itree's ready work units](https://github.com/dzackgarza/itree/blob/e32c566/src/itree/readiness.py) in preorder, respecting whole-issue blockers, blocked ancestors and pending closing PRs as in itree next. Use the committed local plans for that repository. Skip issues without a planned ready unit. Keep the first ready unit in document order within each feature. A read-only query returns the issue, feature, unit, task IDs, paths and native start or resume command. A fresh call reads current progress. Report why work was passed over and when no assignment is available.

**FR-015.** Preserve the owning run, binding and unfinished work. Match active runs by issue or feature, including a recorded feature for an existing binding. Continue a ready binding in its own run. Pass over a blocked or occupied run and a binding whose prerequisites have become unmet. Never issue a competing assignment there. The caller checks live writers and owner pauses and may exclude unavailable features for this invocation. The command changes no state. FR-002 and FR-013 govern the later binding and commit. A new block stays with its run. The scheduled worker asks again in the same wake until one unit reaches native acceptance or no work is available.

Extend the existing graph result with the first ready unit by issue and use the existing run state and itree library at assignment. The focused `test_assignment_finds_work_outside_the_waiting_feature` case checks the real Git checkpoint with an open recorder binding, a waiting consumer and a staged checkbox. Exercise the installed command against the live issue order with blocked runs, exclusions, an existing binding, a new assignment and no available work. Verify the actual recurring prompt and schedule. Keep scheduling policy in the caller and leave the research allocator unchanged.

In an isolated Git repository with a waiting consumer and a runnable provider, execute the returned command, follow the provider's native workflow and verify that the selected task lands in its own run on remote main. Query again and verify that the landed progress releases the consumer. If a new external block intervenes, record it on the same run, select other available work in the same wake and verify that the block and binding survive. Reuse the existing native workflow and Git fixture for this exercise.

## Defaults

- **Binding after [task decomposition](../../spec-kit/workflows/README.md#task-decomposition) (FR-002).** At the next execution gate, the previous binding has expired if the parent consumed a completed `decomposed` result for that exact parent, feature and ordered task list, and the feature has replaced the old unit. The ordinary `bind` command selects the first ready replacement with its own paths and the current base revision. This works even if the parent already resumed. A completed child alone cannot release a binding. All other open bindings remain in force.
- **Feature directory.** `bind` reads the feature from the run's own record: the work unit when it is a directory that holds `tasks.md`, otherwise the directory that `speckit-flow bind RUN_ID --feature DIR` recorded in the run directory. With neither it refuses and prints that command. It never reads the checkout-wide `.specify/feature.json`, which concurrent runs overwrite. `bind` reads the working-tree `tasks.md`; `binding.json` also holds `feature`.
- **`Paths:` patterns.** Each entry is a repository-relative file or a Git `:(glob)` pattern (gitglossary(7), pathspec magic `glob`: `**` crosses directories).
- **The run's paths (FR-003, FR-004).** The agent lists each file that it changed, one repository-relative file per line, in `commit-paths.txt` of the run directory, beside `commit-message.txt` (the committer names the paths, as git-commit(1) `--only`: "disregarding any contents that have been staged for other paths"). The unit commit takes the staged content of exactly those files and the feature's `tasks.md`. It refuses when the list is absent or a listed file has no staged change. A listed file that the bound unit or a landed unit declares lands; one that only units that have not landed declare is refused; one that no unit declares lands, and the helper writes it in `Spec-Kit-Undeclared:`. The agent writes no trailer. A unit lands when every one of its boxes is checked in `HEAD`.
- **Returned work (FR-010).** The staged `tasks.md` equals the `HEAD` text with the bound boxes checked. When `HEAD` has no heading of the bound unit, only that unit's section may be appended immediately before the itree end marker, with its boxes checked.
- **Merge without a clean index (FR-005).** The push step fetches remote `main`. When `FETCH_HEAD` is an ancestor of `HEAD`, it pushes with no move. When `HEAD` is an ancestor of `FETCH_HEAD` the target is `FETCH_HEAD`; when neither contains the other, the target is the merge from `git merge-tree --write-tree HEAD FETCH_HEAD` and `git commit-tree -p HEAD -p FETCH_HEAD` (git-merge-tree(1), USAGE NOTES). It moves the work tree with `git read-tree -m -u HEAD TARGET` (git-read-tree(1), two-tree merge: it refuses only a local change to a path that differs) and then `git update-ref refs/heads/main TARGET H`, where H is the `HEAD` SHA that it read first. `git pull` is not used: a merge refuses any index entry that differs from `HEAD`, also on paths that the remote did not change.
- **Own pushes (FR-007).** Outside a native step the push hook accepts a push declared with `SPECKIT_TRIVIAL=1 git push`, or one whose outgoing commits each change only `spec-kit/workflows/`. Its refusal names `SPECKIT_TRIVIAL=1 git push`.

## Acceptance

- A real assignment with two planned units gives two bindings, two native SHAs with the trailer, and two diffs, neither with the other's paths. Remote `main` contains the second SHA.
- A commit with no binding is refused. A commit that lists a file of the next unit is refused. A file that another agent staged, and that the run did not list, stays staged and outside the unit commit, also when the remote moved before the push. A commit with an undeclared path lands with its trailer. Each refusal is exercised through the real helper in a temporary repository.
- A `SPECKIT_TRIVIAL=1` commit and its `SPECKIT_TRIVIAL=1 git push`, a push of definition-only commits, and a red-regression commit still pass.

## Out of scope

Changing how a planner divides a unit (`decompose.yml`), research-task Git handling, a change of hook QC.
