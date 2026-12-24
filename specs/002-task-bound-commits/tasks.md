# Tasks for [task-bound commits](https://github.com/dzackgarza/ai/issues/50)

`owner-sdd`, one commit per unit. Tests run the real `speckit-flow` in a temporary Git repository with a bare remote. Apply [spec.md](spec.md) and [plan.md](plan.md); the fixed acceptance of each unit and milestone is `just _accept-002 TARGET` (justfile), which `test-native-unit-acceptance` runs at the unit's native commit. After a change of a `spec-kit/workflows/formal/*.lean` module, run `just generate-workflows` before a focused case: it writes the generated files and rebuilds `flow`.

<!-- itree-task-document:v1:start -->
## Milestone v1.0: A unit commit holds only its bound unit's files
Deliverable: One commit per bound unit with only its listed files, and the agent's own commit and push pass the hook (landed). FR-006, FR-011 to FR-016 and the sections Push-check correction, Conflict-record refresh and Exact assignment recovery landed through other runs with their own cases.
Inspect: `just test-task-bound-commits TaskBoundCommitTest.test_two_units_land_as_two_bound_commits` prints `OK`; `git show --stat e2167aab d7789137 ee3ca389` shows one unit per commit. A person sees that each commit carries one unit
Acceptance: just _accept-002 v1.0

### Unit 1: T001
Paths: opencode/skills/speckit-tasks/**, spec-kit/workflows/owner-sdd.yml, spec-kit/workflows/README.md
Budget: 1h
- [x] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "State the unit form of FR-001 in the `speckit-tasks` skill, the `tasks` gate and the runbook."
    acceptance = "The workflow parser test passes."

### Unit 2: T002, T003
Paths: scripts/speckit-flow, spec-kit/workflows/git-stage.py, spec-kit/workflows/owner-sdd.yml, spec-kit/workflows/README.md, scripts/tests/**
Budget: 4h
- [x] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-002", "FR-003", "FR-004", "FR-005", "FR-010"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Test first: a temporary repository with two units, another agent's staged file and a remote that moves before the second push; assert the refusals and the records of FR-002 to FR-005 and FR-010's `tasks.md` rule."
    acceptance = "The test fails on the present helper for the stated reason."
- [x] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-002", "FR-003", "FR-004", "FR-005", "FR-010"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Implement `speckit-flow bind`, the commit check, the listed-file commit, `units.jsonl` and the merge without a clean index (FR-002 to FR-005, FR-010, Defaults); the `execute` gate tells the agent to bind and to list its files; the runbook section \"Native Git checkpoints\" states the same."
    acceptance = "The test of T002 passes; a red-regression commit still passes (FR-006)."

### Unit 3: T004
Paths: spec-kit/workflows/git-stage.py, scripts/tests/**
Budget: 2h
- [x] T004 id = "T004"
    order = 3
    prerequisites = ["T003"]
    requirements = ["FR-007"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The hook accepts the two commits of FR-007 and their push (\"Own pushes\" default) in an enrolled repository; the push refusal names `SPECKIT_TRIVIAL=1 git push`; test each."
    acceptance = "The tests pass, and a raw commit and a raw push with no run are still refused."

## Milestone v1.1: A run whose bound task the planner replaced goes on from the planner's revision
Deliverable: An `owner-sdd` run whose bound task the planner replaced continues from the planner's landed revision with no commit and no checked box (FR-017).
Inspect: `just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_releases_a_bound_unit_the_planner_replaced` prints `OK`, and before it the case prints the `unit_released` line of the run's `log.jsonl` and the output of `speckit-flow next` after `converged`, which names `audit-contribution`. A person reads both and sees that the binding was released with no commit
Acceptance: just _accept-002 v1.1

### Unit 6: T007
Paths: scripts/tests/test_task_bound_commits.py, specs/002-task-bound-commits/tasks.md
Budget: 2h
- [ ] T007 id = "T007"
    order = 4
    prerequisites = []
    requirements = ["FR-017", "FR-010"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Red regression of FR-017 through the real `speckit-flow` against a bare remote, in `TaskBoundCommitTest`. `test_planning_revision_releases_a_bound_unit_the_planner_replaced`: an owner-sdd task-list run binds a unit; the planner lands a commit that replaces the unit's task under another unit name; `advance RUN execute executed --plan-revision SHA --authority LOCATOR` releases the binding: `log.jsonl` gains a `unit_released` event with unit, tasks, plan_revision and authority, `binding.json`, `commit-paths.txt` and `commit-message.txt` are gone, the commit step prints `{\"commit\": null, \"plan_revision\": SHA}`, no box is checked, the remote readback equals `HEAD`, and after `converged` at `converge`, `speckit-flow next` names `audit-contribution`; the case prints the event line and that `next` output. `test_planning_revision_after_a_review_without_a_binding`: on an issue run (`issue_run`, empty `task_ids`), after a landed unit and a `tasks_appended` review, with no binding, the same advance records the release against the last landed unit and, after `converged`, reaches `audit-contribution`. `test_planning_revision_refusals`: each refusal of spec FR-017 item 3 names its failed fact (not 40 hex digits, not on `HEAD`, not after the base, no path under `specs/`, a commit of this run, dirty `tasks.md`, staged bound path, the bound unit still in `HEAD`'s list, empty authority, no binding and no landed unit naming `speckit-flow bind RUN_ID`), and `--plan-revision` at another gate is still refused. Record each case's measured time at its first red run (debt row FR-017). T008 does not change this file, so these cases are complete here."
    acceptance = "`just _accept-002 T007`: each of the three cases exits non-zero for its stated reason. Each logs `Only the await-plan gate may bind a corrected approved plan revision`."

### Unit 7: T008
Paths: spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitMain.lean, spec-kit/workflows/formal/manifest.json, specs/002-task-bound-commits/tasks.md
Budget: 4h
- [ ] T008 id = "T008"
    order = 5
    prerequisites = ["T007"]
    requirements = ["FR-017"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Implement the planning revision of FR-017 as plan.md \"Design (FR-017)\" states: `--plan-revision` with `--authority` and `executed` or `task_done` at `execute` of an owner-sdd run with a task list (`task_ids` set or a task-list route of an issue run) calls `Stage.releaseUnit` before the `executed`/`task_done` expectation; `releaseUnit` makes the checks in the stated order, each with its own message, appends the `unit_released` event and removes the three files; the commit step prints `{\"commit\": null, \"plan_revision\": SHA}` before the `commit-message.txt` read of the task-list branch and `commitUnit`, and before `recordDeliveredUnit`. The `await-plan` branch is unchanged; the refusal at other gates names `execute` as the second gate that takes a planning revision. Run `just generate-workflows` after the Lean change."
    acceptance = "`just _accept-002 T008`: `just check-workflow-definitions` exits 0, and the three FR-017 cases, `test_review_return_binds_under_commissioned_scope_of_issue_run` and `test_two_units_land_as_two_bound_commits` print `OK`."

### Unit 8: T009
Paths: spec-kit/workflows/formal/Definitions/OwnerSdd.lean, spec-kit/workflows/owner-sdd.yml, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/README.md, specs/002-task-bound-commits/tasks.md
Budget: 2h
- [ ] T009 id = "T009"
    order = 6
    prerequisites = ["T008"]
    requirements = ["FR-017", "FR-010"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "State the route: the `execute` brief of `OwnerSdd.lean` gains one paragraph on the planning revision (hand the planning defect to the feature's planner, hold the unit, advance `executed` with `--plan-revision` and `--authority`; a restricted worker reports to its driver), regenerated with `just generate-workflows`. README: \"Binding an assignment\" replaces the clause on the same run's `await-plan` and a fresh allocator binding with the planning revision at `execute`, keeps the phrase \"returned planning defect\" that AGENTS.md cites and one sentence that research-task's `await-plan` gate takes the corrected plan of a research task; \"Native Git checkpoints\" names the release and its `unit_released` record; \"Publication of a unit\" names the FR-010 exception: planning work that a review returns goes to the planner by FR-017 and is not inserted."
    acceptance = "`just _accept-002 T009`: `just check-workflow-definitions` exits 0; `grep -c 'planning revision' spec-kit/workflows/README.md` is at least 3 and `grep -c 'fresh allocator binding' spec-kit/workflows/README.md` is 0; then `just _accept-002 v1.1` exits 0."

## Milestone v1.2: `~/ai` is enrolled and a real assignment landed as two native commits
Deliverable: `just install` enrolls `~/ai` (FR-008), and two units of one real assignment landed as two native commits ("Acceptance", first item).
Inspect: `grep -n 'git config speckit.nativeGit true' justfile` shows the line in the `install` recipe; the comment on #50 lists the SHAs of T007 and T008 of run 930872a4, their disjoint diffs and the remote readback. A person sees two commits, one for each unit
Acceptance: just _accept-002 v1.2

### Unit 4: T005
Paths: justfile, spec-kit/workflows/README.md, AGENTS.md, specs/002-task-bound-commits/tasks.md
Budget: 1h
- [ ] T005 id = "T005"
    order = 7
    prerequisites = ["T007", "T008", "T009"]
    requirements = ["FR-008"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Enroll `~/ai` (FR-008): the `install` recipe runs `git config speckit.nativeGit true`. Record on #50 the SHAs of the T007 and T008 commits of run 930872a4 (trailers `Spec-Kit-Run: 930872a4` and `Spec-Kit-Tasks: T007` or `T008`), their disjoint diffs and the remote readback, as the demonstration of spec \"Acceptance\", first item."
    acceptance = "`just _accept-002 T005`: the `install` recipe holds `git config speckit.nativeGit true`; the two commits on `origin/main` with the trailers above exist; with `specs/002-task-bound-commits/tasks.md` and `records/timing/**` left out, each commit's paths match its own unit's `Paths:` and the two path sets are disjoint; `git merge-base --is-ancestor` of the T008 commit and `origin/main` exits 0."

## Milestone v1.3: chat-on-steroids delivers from a host with no installed app
Deliverable: chat-on-steroids delivers from a host with no installed app, and its push gate checks without installing (FR-009).
Inspect: the comment on #50 names the SHAs of [chat-on-steroids milestone v1.1](https://github.com/dzackgarza/chat-on-steroids/blob/main/specs/016-install-without-app/tasks.md); in a fresh container with chat-on-steroids at `main`, `just install; echo $?` prints `No installed chat-on-steroids on this host: nothing to upgrade.` and `0`. A person sees that the recipe states why it installed nothing
Acceptance: just _accept-002 v1.3

### Unit 5: T006
Paths: specs/002-task-bound-commits/tasks.md
Budget: 1h
- [ ] T006 id = "T006"
    order = 8
    prerequisites = ["dzackgarza/chat-on-steroids#7:T002"]
    requirements = ["FR-009"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "After chat-on-steroids milestone v1.1 (specs/016-install-without-app, T001 and T002) is on its `main`, record on #50 the SHAs of its two commits and the result of its Inspect."
    acceptance = "`just _accept-002 T006`: in the mirror of chat-on-steroids under `SPECKIT_MIRRORS`, `specs/016-install-without-app/tasks.md` on `main` has T001 and T002 checked."

<!-- itree-task-document:v1:end -->
