<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks for role workspaces and budgets (dzackgarza/ai#201)

- **Feature:** `050-role-workspaces-and-budgets`
- **Workflow:** `owner-sdd`

## Milestone v1.1p: A unit binds while another waits for a task of another repository
- **Deliverable:** speckit-flow binds the units of a checkout whose task lists name tasks of other repositories; a unit whose prerequisite is not checked on main there waits and is named, and the other units are not stopped.
- **Inspect:** `in a clone of lean-categories at main, speckit-flow start specs/010-public-api-functorial-transport:T040 goes on to its next stage, and speckit-flow start specs/010-public-api-functorial-transport:T024 names dzackgarza/ai-review-ci#589:T009 while that box is empty on ai-review-ci main; neither prints local providers. A person sees from the named prerequisite which repository must publish first`
- **Acceptance:** `just _accept-050 T008`
- **Budget:** 4h

### U01 (T008) — 4h [frontier]
Paths: spec-kit/workflows/formal/Tasks.lean, spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitOrder.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, spec-kit/workflows/README.md, scripts/tests/test_task_bound_commits.py, specs/050-role-workspaces-and-budgets/tasks.md
- [x] T008 Bind a task whose prerequisite is published by another repository. Role: integration. Agent: frontier. Proves: work in one repository starts exactly when the work that it needs in another one is published. Full text: [records/v1.1.md](records/v1.1.md), section T008.
  - Acceptance: ```console
$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?
...
0
$ for case in test_foreign_prerequisite_waits_until_published \
    test_foreign_prerequisite_of_a_later_unit_does_not_stop_the_first \
    test_unknown_foreign_prerequisite_waits_and_is_named \
    test_foreign_prerequisite_without_network \
    test_invalid_prerequisite_stops_task_publication; do
    just test-task-bound-commits TaskBoundCommitTest.$case || break; done
...
OK
```
The word `OK` is printed five times. In a clone of `lean-cas-dsl-leaf-contracts` at `main`, `speckit-flow bind` on a new run for feature 002 binds a unit or names an unpublished prerequisite in the form above, and does not print `local providers`.

## Milestone v1.1a: Used hours are measured and an overrun leads to replanning
- **Deliverable:** A command that prints the planned and used hours of every milestone and every planned unit across the selected checkouts, a refusal of further work in a milestone that passed its sum, and a timer that reports both.
- **Inspect:** `speckit-flow budget ~/ws/*/* prints one row for every milestone, including untouched ones, and every planned unit, whether unbound, released, bound or landed. For a landed unit, git log -1 --format=%B shows its Spec-Kit-Budget trailer. The output of systemctl --user list-timers budget-watch.timer shows the next run. A person sees from the planned and the used hours which milestone must be split or replanned`
- **Acceptance:** `just _accept-050-v1-1a`
- **Budget:** 24h

### U08 (T010) — 1h [frontier]
Paths: specs/050-role-workspaces-and-budgets/debt.md, specs/050-role-workspaces-and-budgets/tasks.md
- [x] T010 Record the findings D1, D2 and D3 of contribution review 1 of run 5903f907 (T008) at their owners in debt.md. Role: correction. Agent: frontier. Proves: each finding that the review did not hold has an owner. *(after: T008)*
  - Acceptance: ```console
$ grep -c 'Contribution review 1 (run 5903f907)' specs/050-role-workspaces-and-budgets/debt.md
3
```

### U02 (T003) — 4h [frontier]
Paths: spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitStart.lean, spec-kit/workflows/formal/SpeckitMain.lean, spec-kit/workflows/formal/SpeckitLanes.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, spec-kit/workflows/README.md, scripts/tests/test_task_bound_commits.py, specs/050-role-workspaces-and-budgets/tasks.md
- [x] T003 Measure the used hours of a unit and record them on its commit. Role: integration. Agent: frontier. Proves: blocked and idle time is not counted as work. Full text: [records/v1.1.md](records/v1.1.md), section T003.
  - Acceptance: ```console
$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?
...
0
$ for case in test_bound_unit_over_its_budget_is_visible test_blocked_time_is_not_used \
    test_idle_time_is_not_used test_landed_unit_carries_its_hours; do
    just test-task-bound-commits TaskBoundCommitTest.$case || break; done
...
OK
```
The loop prints `OK` four times. The additional case below must also print `OK`. The private T003 acceptance runs these five cases and fails on the first error.

```console
$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record
...
OK
```

### U09 (T011) — 4h [frontier]
Paths: spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitStart.lean, spec-kit/workflows/formal/SpeckitLanes.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, spec-kit/workflows/README.md, scripts/tests/test_task_bound_commits.py, justfile, specs/050-role-workspaces-and-budgets/records/v1.1.md, specs/050-role-workspaces-and-budgets/tasks.md
- [x] T011 Record hours at the existing commit, prove clock transitions and document the functions in the formal plan. Role: correction. Agent: frontier. Proves: recovery preserves the original commit and excludes any delay before recording it. Full text: [records/v1.1.md](records/v1.1.md), section T011. *(after: T003)*
  - Acceptance: ```console
$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?
...
0
$ just test-task-bound-commits TaskBoundCommitTest.test_bound_unit_over_its_budget_is_visible
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_blocked_time_is_not_used
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_idle_time_is_not_used
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_landed_unit_carries_its_hours
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_existing_delivery_recovers_hours_from_commit_time
...
OK
```

### U10 (T012) — 4h [frontier]
Paths: spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitStart.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, spec-kit/workflows/README.md, scripts/tests/test_task_bound_commits.py, justfile, specs/050-role-workspaces-and-budgets/spec.md, specs/050-role-workspaces-and-budgets/records/v1.1.md, specs/050-role-workspaces-and-budgets/tasks.md
- [x] T012 Require the published budget line on new worker deliveries and recover historical usage through an open pause. Role: correction. Agent: frontier. Proves: new deliveries publish their hours and legacy rows retain only active time. Full text: [records/v1.1.md](records/v1.1.md), section T012. *(after: T011)*
  - Acceptance: ```console
$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?
...
0
$ just test-task-bound-commits TaskBoundCommitTest.test_bound_unit_over_its_budget_is_visible
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_blocked_time_is_not_used
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_idle_time_is_not_used
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_landed_unit_carries_its_hours
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_existing_delivery_recovers_hours_from_commit_time
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_bound_existing_delivery_requires_budget_trailer
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_existing_delivery_with_trailer_keeps_hours
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_legacy_delivery_during_open_pause
...
OK
```

### U11 (T013) — 1h [frontier]
Paths: specs/050-role-workspaces-and-budgets/plan.md, specs/050-role-workspaces-and-budgets/records/v1.1.md, specs/050-role-workspaces-and-budgets/tasks.md, justfile
- [x] T013 Reconcile the plan of the used hours milestone with the returned units, their fixed checks and the role prerequisites. Role: correction. Agent: frontier. Proves: the plan accounts for the hours of each return and distinguishes a corrected binding from a worker delivery. Full text: [records/v1.1.md](records/v1.1.md), section T013. *(after: T012)*
  - Acceptance: ```console
$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_bound_existing_delivery_requires_budget_trailer
...
OK
```

### U12 (T014) — 1h [frontier]
Paths: specs/050-role-workspaces-and-budgets/plan.md, specs/050-role-workspaces-and-budgets/records/v1.1.md, specs/050-role-workspaces-and-budgets/tasks.md, justfile
- [x] T014 Separate the private selection of T003 from the checks for returned units in review 267. Keep every bound case. Role: correction. Agent: frontier. Proves: the five original cases and each later recovery case have an unambiguous owner. Full text: [records/v1.1.md](records/v1.1.md), section T014. *(after: T013)*
  - Acceptance: ```console
$ just test-task-bound-commits TaskBoundCommitTest.test_landed_unit_carries_its_hours
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_existing_delivery_recovers_hours_from_commit_time
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_bound_existing_delivery_requires_budget_trailer
...
OK
```

### U13 (T015) — 1h [frontier]
Paths: specs/050-role-workspaces-and-budgets/plan.md, specs/050-role-workspaces-and-budgets/records/v1.1.md, specs/050-role-workspaces-and-budgets/tasks.md, justfile
- [x] T015 Identify the scope of the four shared rules and trace the returned units under review 280. Role: correction. Agent: frontier. Proves: each return is separate and no fixed case changes after binding. Full text: [records/v1.1.md](records/v1.1.md), section T015. *(after: T014)*
  - Acceptance: ```console
$ just test-task-bound-commits TaskBoundCommitTest.test_landed_unit_carries_its_hours
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_existing_delivery_recovers_hours_from_commit_time
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_bound_existing_delivery_requires_budget_trailer
...
OK
```

### U03 (T009) — 4h [frontier]
Paths: spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitStart.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, spec-kit/workflows/README.md, scripts/tests/test_task_bound_commits.py, specs/050-role-workspaces-and-budgets/tasks.md
- [ ] T009 Stop a milestone that used more than its sum and admit its replanning. Role: integration. Agent: frontier. Proves: a milestone cannot run past its sum without being planned again. Full text: [records/v1.1.md](records/v1.1.md), section T009. *(after: T003)*
  - Acceptance: ```console
$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?
...
0
$ just test-task-bound-commits TaskBoundCommitTest.test_overrun_milestone_is_planned_again
...
OK
$ just test-task-bound-commits TaskBoundCommitTest.test_milestones_of_two_features_are_counted_apart
...
OK
```

### U04 (T007) — 4h [weaker]
Paths: spec-kit/workflows/formal/SpeckitStart.lean, spec-kit/workflows/formal/SpeckitMain.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, scripts/tests/test_budget_report.py, scripts/tests/github_api.py, scripts/tests/github/**, dotfiles/systemd/budget-watch.service, dotfiles/systemd/budget-watch.timer, justfile, spec-kit/workflows/README.md, specs/050-role-workspaces-and-budgets/tasks.md
- [ ] T007 Print and watch the budgets of several checkouts. Role: integration. Agent: weaker. Proves: a stalled or overrun piece of work is reported without anyone asking. Full text: [records/v1.1.md](records/v1.1.md), section T007. *(after: T009)*
  - Acceptance: ```console
$ just generate-workflows && just install-speckit-flow; echo $?
...
0
$ just test-file scripts/tests/test_budget_report.py
...
OK
$ just _accept-050-v1-1a; echo $?
...
0
```
On the owner's host, after `just install`, `systemctl --user is-enabled budget-watch.timer` prints `enabled`.

## Milestone v1.1b: Each role has its own working area, push key and allowed paths
- **Deliverable:** One command that creates the working area of any of the six roles, a check that refuses a commit outside its role, and live rulesets that refuse a forced push or a moved suite tag.
- **Inspect:** `after python3 spec-kit/workflows/roles.py materialise --role core --task T197 --root /tmp/ws the file /tmp/ws/core/ROLE.md says what a kernel author may read and write, and /tmp/ws/core/cas-dsl has no directory tests; python3 spec-kit/workflows/protect.py probe prints refused for a forced push, a deleted branch, a moved tag and a deleted tag. A person can judge whether an author who sees only these files can still weaken a test`
- **Acceptance:** `just _accept-050-v1-1b`
- **Budget:** 11h

### U05 (T004) — 4h [frontier]
Paths: spec-kit/workflows/roles.py, spec-kit/workflows/roles.toml, spec-kit/workflows/test_roles.py, docs/roles/*.md, specs/050-role-workspaces-and-budgets/tasks.md
- [ ] T004 Materialize the working area of each role from one table. Role: integration. Agent: frontier. Proves: a worker can be started with only the inputs of its role. Full text: [records/v1.1.md](records/v1.1.md), section T004.
  - Acceptance: ```console
$ just test-file spec-kit/workflows/test_roles.py
...
OK
$ root=$(mktemp -d)
$ locations=$(python3 spec-kit/workflows/roles.py materialise --role core --task T197 --root "$root") && test "$locations" = "$(printf '%s\n' "$root/core/cas-dsl" "$root/core/catalogue")" && printf '%s\n' "$locations"
.../core/cas-dsl
.../core/catalogue
$ python3 spec-kit/workflows/roles.py check --role core --root "$root"; echo $?
role core: cas-dsl ok (tests/ absent, push key cas-dsl-core)
role core: catalogue ok (read-only)
0
```

### U06 (T005) — 4h [frontier]
Paths: spec-kit/workflows/check_role_diff.py, spec-kit/workflows/test_role_diff.py, spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, scripts/tests/test_task_bound_commits.py, spec-kit/workflows/README.md, specs/050-role-workspaces-and-budgets/tasks.md
- [ ] T005 Refuse a commit outside its role. Role: integration. Agent: frontier. Proves: a kernel task cannot change a test, and a test task cannot change the kernel. Full text: [records/v1.1.md](records/v1.1.md), section T005. *(after: T004)*
  - Acceptance: ```console
$ just test-file spec-kit/workflows/test_role_diff.py
...
Ran 11 tests in ...
OK
$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?
...
0
$ just test-task-bound-commits TaskBoundCommitTest.test_native_commit_checks_the_role
...
OK
```

### U07 (T006) — 3h [frontier]
Paths: spec-kit/workflows/protect.py, spec-kit/workflows/protect.toml, spec-kit/workflows/test_protect.py, justfile, specs/050-role-workspaces-and-budgets/tasks.md
- [ ] T006 Create the push keys and rulesets, and show that they refuse. Role: integration. Agent: frontier. Proves: Git history and published suite tags cannot be rewritten by an ordinary push. Full text: [records/v1.1.md](records/v1.1.md), section T006. *(after: T004, T005)*
  - Acceptance: ```console
$ python3 spec-kit/workflows/protect.py apply
unchanged
$ python3 spec-kit/workflows/protect.py check
4 repositories: 8 rulesets, 5 keys ok
$ python3 spec-kit/workflows/protect.py probe cas-dsl
cas-dsl force-push branch: refused
cas-dsl delete branch: refused
cas-dsl move tag: refused
cas-dsl delete tag: refused
$ just _accept-050-v1-1b; echo $?
...
0
```
The first command prints `unchanged` on its second run; the first run lists what it created.
