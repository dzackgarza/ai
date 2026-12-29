# Implementation Plan: task-bound commits

**Spec**: [spec.md](spec.md) | **Tasks**: [tasks.md](tasks.md)

## Summary

Units 1 to 3 (T001-T004) landed the binding, commit check and agent-owned commits. The remaining work is one delivery. A worker resumes after an accepted planning revision, lands its commissioned units on main and can deliver on a host without the desktop app. T005 and T006 are acceptance of that complete workflow. The task list uses itree v1 with budgets and preserves the landed units.

## Milestones

| Milestone | Units (budget) | Deliverable | Inspect | Acceptance |
| --- | --- | --- | --- | --- |
| v1.0, landed | T001 (1h); T002, T003 (4h); T004 (2h) | A coordinator assigns two units and sees only their declared files land in distinct commits while unrelated changes stay outside them; FR-006, FR-011 to FR-016 and the sections Push-check correction and Conflict-record refresh landed through other runs with their own cases | `just test-task-bound-commits TaskBoundCommitTest.test_two_units_land_as_two_bound_commits` prints `OK`; `git show --stat e2167aab d7789137 ee3ca389` shows one unit per commit | `just _accept-002 v1.0` |
| v1.1 | T007 (2h), T008 (4h), T009 (2h), T005 (1h), T006 (1h) | A commissioned assignment survives a planning revision, lands distinct native commits and reaches a headless host | Read the unit_released event and next ready unit, inspect the two disjoint remote commits of run 930872a4, and follow the chat-on-steroids delivery result on a fresh host without the app | `just _accept-002 v1.1-delivery` |

The milestone budgets are 7h and 10h, under 48h. T008 holds the two Lean modules of the release: `Stage.releaseUnit`, its call in `SpeckitMain` and the commit-step branch. T009 holds the brief and runbook. The task-level checks for T005 and T006 remain separate. The milestone check runs their evidence together with the planning-revision cases when the last unit lands.

## Acceptance recipes

The tasks checkpoint adds, with `tasks.md`, the private recipe `_accept-002 TARGET` and the branch `specs/002-task-bound-commits` of `test-native-unit-acceptance` (justfile), in the `run_case` form of `_accept-050`. The milestone recipe runs as the last case of the milestone's last unit, as in feature 050.

| Target | Cases |
| --- | --- |
| `T007` | each of the three FR-017 cases exits non-zero for its stated reason: each logs `Only the await-plan gate may bind a corrected approved plan revision` (SpeckitMain L235; the without-binding case runs on an issue run with empty `task_ids`, so the binding read at L221 does not run) |
| `T008` | `just check-workflow-definitions`; the three FR-017 cases; `test_review_return_binds_under_commissioned_scope_of_issue_run`; `test_two_units_land_as_two_bound_commits` |
| `T009` | `just check-workflow-definitions`; `grep -c 'planning revision'` of README.md is at least 3 and `grep -c 'fresh allocator binding'` of README.md is 0; then `v1.1` |
| `v1.0` | `test_two_units_land_as_two_bound_commits` (the landed milestone; not run again at a push) |
| `v1.1` | the three FR-017 cases; the first prints the `unit_released` event and the `speckit-flow next` output that its Inspect reads |
| `T005` | the `install` recipe holds `git config speckit.nativeGit true`; the two commits on `origin/main` whose messages carry `Spec-Kit-Run: 930872a4` and `Spec-Kit-Tasks: T007`, and `Spec-Kit-Run: 930872a4` and `Spec-Kit-Tasks: T008`, exist; with `specs/002-task-bound-commits/tasks.md` and `records/timing/**` left out, each commit's paths of `git diff-tree` match its own unit's `Paths:` and the two path sets are disjoint; and `git merge-base --is-ancestor` of the second SHA and `origin/main` exits 0 |
| `T006` | in the mirror of chat-on-steroids under `SPECKIT_MIRRORS`, `specs/016-install-without-app/tasks.md` on `main` has T001 and T002 checked |

T006 has the prerequisite `dzackgarza/chat-on-steroids#7:T002`, which is met when that box is checked on chat-on-steroids `main`.

## Scope of run 930872a4

Run 930872a4 (dzackgarza/ai#205), the successor of failed run e04091c3, executes T007, T008 and T009, then its worker submits `executed`. T005 and T006 belong to the same v1.1 outcome and run later under #50 with their recorded assignments. Completion of the first run alone does not meet the milestone acceptance.

## Delivery evidence

The run 75563c63 evidence of spec FR-017 needs the installed engine. It is obtained at the `deliver` gate of run 930872a4, after `install-delivered`, and is outside every unit's commit acceptance. The advance names the authority locator `https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts/issues/25`. Whether the approval is recorded there is a question for contribution review 3 of run 75563c63 (debt row FR-017). The deliver gate records the output of `speckit-flow next 75563c63`, which names `converge`; the thread that owns run 75563c63 takes it from there to its contribution review 3.

## Technical context

| Part | Language | Reason |
| --- | --- | --- |
| `advance` at `execute` with `--plan-revision` and `--authority` (T008) | Lean 4, `spec-kit/workflows/formal/SpeckitMain.lean` | `advance` already parses both options for research-task's `await-plan` (L121-L123, L227-L235) and refuses them elsewhere. |
| The release (checks, `unit_released` event, removal of `binding.json`, `commit-paths.txt`, `commit-message.txt`) and the commit step's `{"commit": null, "plan_revision": SHA}` (T008) | Lean 4, `spec-kit/workflows/formal/Stage.lean`; `spec-kit/workflows/formal/manifest.json`, whose source hashes `just generate-workflows` rewrites after a change of a `formal/*.lean` module | `closeUnit`, `boundUnit`, `units.jsonl`, `replaced-units.jsonl`, `planned` and the commit dispatch of `flow stage commit` are there. |
| The `execute` brief of new owner-sdd graphs (T009) | Lean 4, `spec-kit/workflows/formal/Definitions/OwnerSdd.lean`; generated `spec-kit/workflows/owner-sdd.yml` and `spec-kit/workflows/formal/manifest.json` | The YAML is generated (`just generate-workflows`). |
| Runbook route statement, Native Git checkpoints and Publication of a unit (T009) | `spec-kit/workflows/README.md` | The README reaches the workers of frozen graphs. |
| Regression (T007) | Python `unittest`, `scripts/tests/test_task_bound_commits.py` | The existing fixture runs the real `speckit-flow` in a temporary repository with a bare remote. |

| Command | When |
| --- | --- |
| `just generate-workflows` | after a change of `formal/*.lean`: it writes the generated files and rebuilds `flow`, which the focused cases run through `scripts/speckit-flow` |
| `just test-task-bound-commits TaskBoundCommitTest.<case>` | one case |
| `just _accept-002 <target>` | the fixed acceptance of a unit or milestone of this feature, which `test-native-unit-acceptance` calls at its native commit |

## Design (FR-017)

- `SpeckitMain`: at `id == "execute"` of `owner-sdd` when the run has a task list (`Stage.hasTaskList`: `task_ids` set or a task-list route), `--plan-revision` is accepted only with `executed` or `task_done` and requires `--authority`; the call goes to `Stage.releaseUnit run sha authority` before the existing `executed`/`task_done` expectation, which runs only where `task_ids` is set and then reads no owned tasks (no `binding.json`). With no binding the feature comes from `Stage.taskList`. The `await-plan` branch is unchanged; the refusal "Only the await-plan gate …" stays for every other gate and is reworded to name `execute` as the second gate that takes a planning revision.
- `Stage.releaseUnit`: reads `binding.json` if present. Base: the binding's `base_sha`, else the last `sha` of `units.jsonl` after following `replaced-units.jsonl`; with neither it refuses with `speckit-flow bind RUN_ID`. Checks in this order, each with its own message: 40-hex and `git cat-file -e SHA^{commit}`; `git merge-base --is-ancestor SHA HEAD`; `git merge-base --is-ancestor BASE SHA` and `SHA != BASE`; `git diff-tree --no-commit-id --name-only -r -m SHA` has a path under `specs/`; `SHA` is no `sha`/`commit` of `units.jsonl` or `replaced-units.jsonl`, and its message has no `Spec-Kit-Run: RUN` trailer; `git diff --quiet HEAD -- FEATURE/tasks.md` and `git diff --cached --quiet -- FEATURE/tasks.md`; with a binding, no staged change matches the bound unit's `paths` and `planned` of `HEAD`'s task list has no unit whose name and task set equal the binding's. Then it appends `{"event":"unit_released","step_id":"execute","unit","tasks","plan_revision","authority","timestamp"}` to `log.jsonl` and removes the three files.
- Commit step (`git-commit-execute` with a task list): before the `commit-message.txt` read of the task-list branch (Stage.lean L1908) and `commitUnit` (native remote, L1911) and before `recordDeliveredUnit` (existing delivery, L1890), when no `binding.json` exists and the last `unit_released` event in `log.jsonl` follows the last completed `git-commit-execute`, it prints `{"commit": null, "plan_revision": SHA}` and returns. The push step already publishes nothing when `HEAD` equals the remote (verified by the regression's remote readback).
- `OwnerSdd.lean` `execute` brief (T009): one paragraph on the planning revision (hand-off, hold, advance with revision and approval, a restricted worker reports to its driver).
- README (T009): "Binding an assignment" replaces the software clause (same run's `await-plan`, allocator binding) with the planning revision at `execute`, keeps the phrase "returned planning defect" that AGENTS.md cites, and keeps one sentence that research-task's `await-plan` gate takes the corrected plan of a research task; "Native Git checkpoints" names the release and its record; "Publication of a unit" names the FR-010 exception: planning work that a review returns goes to the planner by FR-017 and is not inserted.

## Execution order

T007 (regression) has no provider and lands red. T008 uses T007's cases and the existing `advance`, `bind`, commit and push steps (Stage.lean, SpeckitMain.lean at 629561ea). T009 states the route that T008 implements. T005, in its own run, uses the install recipe and the T007 and T008 commits that the v1.1 push at T009 publishes; its prerequisites are T007, T008 and T009. T006, in its own run, waits for chat-on-steroids T002.

## Rejected

A new gate in OwnerSdd.lean (frozen graphs), a separate release command, a separate release ledger, writing `units.jsonl`: product-design.md of run e04091c3 and spec FR-017.
