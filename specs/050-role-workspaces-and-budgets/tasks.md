# Tasks for [role workspaces and budgets](https://github.com/dzackgarza/ai/issues/201)

The tasks below are the authority for the work of this feature. The first list was rendered from the records in [records/](records/), which hold the full text of each task. Boxes and evidence are changed by the workflow only; ids are never reused. The [roadmap](https://github.com/dzackgarza/cas-dsl/blob/main/specs/001-categorical-research-language/roadmap.md) lists the milestones of all versions, and [plan/milestones.tsv](https://github.com/dzackgarza/cas-dsl/blob/main/specs/001-categorical-research-language/plan/milestones.tsv) has one row for each milestone with its title, its features and its task counts. The repository is pushed after the last task of each `## Milestone` section, when `just test-push` has passed, and at no other point.

<!-- itree-task-document:v1:start -->
## Milestone v1.1p: A unit binds while another waits for a task of another repository
Deliverable: speckit-flow binds the units of a checkout whose task lists name tasks of other repositories; a unit whose prerequisite is not checked on main there waits and is named, and the other units are not stopped.
Inspect: in a clone of lean-categories at main, speckit-flow start specs/010-public-api-functorial-transport:T040 goes on to its next stage, and speckit-flow start specs/010-public-api-functorial-transport:T024 names dzackgarza/ai-review-ci#589:T009 while that box is empty on ai-review-ci main; neither prints local providers. A person sees from the named prerequisite which repository must publish first
Acceptance: just _accept-050 T008

### Unit 1: T008
Paths: spec-kit/workflows/formal/Tasks.lean, spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitOrder.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, spec-kit/workflows/README.md, scripts/tests/test_task_bound_commits.py, specs/050-role-workspaces-and-budgets/tasks.md
Budget: 4h
- [x] T008 id = "T008"
    order = 0
    prerequisites = []
    requirements = ["FR-013", "SC-006"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Bind a task whose prerequisite is published by another repository. Role: integration. Agent: frontier. Proves: work in one repository starts exactly when the work that it needs in another one is published. Full text: [records/v1.1.md](records/v1.1.md), section T008."
    acceptance = "```console\n$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?\n...\n0\n$ for case in test_foreign_prerequisite_waits_until_published \\\n    test_foreign_prerequisite_of_a_later_unit_does_not_stop_the_first \\\n    test_unknown_foreign_prerequisite_waits_and_is_named \\\n    test_foreign_prerequisite_without_network \\\n    test_invalid_prerequisite_stops_task_publication; do\n    just test-task-bound-commits TaskBoundCommitTest.$case || break; done\n...\nOK\n```\nThe word `OK` is printed five times. In a clone of `lean-cas-dsl-leaf-contracts` at `main`, `speckit-flow bind` on a new run for feature 002 binds a unit or names an unpublished prerequisite in the form above, and does not print `local providers`."

## Milestone v1.1a: Used hours are measured and an overrun leads to replanning
Deliverable: A command that prints the planned and used hours of every milestone and every planned unit across the selected checkouts, a refusal of further work in a milestone that passed its sum, and a timer that reports both.
Inspect: speckit-flow budget ~/ws/*/* prints one row for every milestone, including untouched ones, and every planned unit, whether unbound, released, bound or landed. For a landed unit, git log -1 --format=%B shows its Spec-Kit-Budget trailer. The output of systemctl --user list-timers budget-watch.timer shows the next run. A person sees from the planned and the used hours which milestone must be split or replanned
Acceptance: just _accept-050-v1-1a

### Unit 8: T010
Paths: specs/050-role-workspaces-and-budgets/debt.md, specs/050-role-workspaces-and-budgets/tasks.md
Budget: 1h
- [x] T010 id = "T010"
    order = 1
    prerequisites = ["T008"]
    requirements = []
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Record the findings D1, D2 and D3 of contribution review 1 of run 5903f907 (T008) at their owners in debt.md. Role: correction. Agent: frontier. Proves: each finding that the review did not hold has an owner."
    acceptance = "```console\n$ grep -c 'Contribution review 1 (run 5903f907)' specs/050-role-workspaces-and-budgets/debt.md\n3\n```"

### Unit 2: T003
Paths: spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitStart.lean, spec-kit/workflows/formal/SpeckitMain.lean, spec-kit/workflows/formal/SpeckitLanes.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, spec-kit/workflows/README.md, scripts/tests/test_task_bound_commits.py, specs/050-role-workspaces-and-budgets/tasks.md
Budget: 4h
Token budget: 9592
- [x] T003 id = "T003"
    order = 2
    prerequisites = []
    requirements = ["FR-001", "FR-002", "SC-001"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Measure the used hours of a unit and record them on its commit. Role: integration. Agent: frontier. Proves: blocked and idle time is not counted as work. Full text: [records/v1.1.md](records/v1.1.md), section T003."
    acceptance = "```console\n$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?\n...\n0\n$ for case in test_bound_unit_over_its_budget_is_visible test_blocked_time_is_not_used \\\n    test_idle_time_is_not_used test_landed_unit_carries_its_hours; do\n    just test-task-bound-commits TaskBoundCommitTest.$case || break; done\n...\nOK\n```\nThe loop prints `OK` four times. The additional case below must also print `OK`. The private T003 acceptance runs these five cases and fails on the first error.\n\n```console\n$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record\n...\nOK\n```"

### Unit 9: T011
Paths: spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitStart.lean, spec-kit/workflows/formal/SpeckitLanes.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, spec-kit/workflows/README.md, scripts/tests/test_task_bound_commits.py, justfile, specs/050-role-workspaces-and-budgets/records/v1.1.md, specs/050-role-workspaces-and-budgets/tasks.md
Budget: 4h
Token budget: 9592
- [x] T011 id = "T011"
    order = 3
    prerequisites = ["T003"]
    requirements = ["FR-001", "FR-002", "SC-001"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Record hours at the existing commit, prove clock transitions and document the functions in the formal plan. Role: correction. Agent: frontier. Proves: recovery preserves the original commit and excludes any delay before recording it. Full text: [records/v1.1.md](records/v1.1.md), section T011."
    acceptance = "```console\n$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?\n...\n0\n$ just test-task-bound-commits TaskBoundCommitTest.test_bound_unit_over_its_budget_is_visible\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_blocked_time_is_not_used\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_idle_time_is_not_used\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_landed_unit_carries_its_hours\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_existing_delivery_recovers_hours_from_commit_time\n...\nOK\n```"

### Unit 10: T012
Paths: spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitStart.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, spec-kit/workflows/README.md, scripts/tests/test_task_bound_commits.py, justfile, specs/050-role-workspaces-and-budgets/spec.md, specs/050-role-workspaces-and-budgets/records/v1.1.md, specs/050-role-workspaces-and-budgets/tasks.md
Budget: 4h
Token budget: 9592
- [x] T012 id = "T012"
    order = 4
    prerequisites = ["T011"]
    requirements = ["FR-001", "FR-002", "SC-001"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Require the published budget line on new worker deliveries and recover historical usage through an open pause. Role: correction. Agent: frontier. Proves: new deliveries publish their hours and legacy rows retain only active time. Full text: [records/v1.1.md](records/v1.1.md), section T012."
    acceptance = "```console\n$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?\n...\n0\n$ just test-task-bound-commits TaskBoundCommitTest.test_bound_unit_over_its_budget_is_visible\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_blocked_time_is_not_used\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_idle_time_is_not_used\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_landed_unit_carries_its_hours\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_existing_delivery_recovers_hours_from_commit_time\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_bound_existing_delivery_requires_budget_trailer\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_existing_delivery_with_trailer_keeps_hours\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_legacy_delivery_during_open_pause\n...\nOK\n```"

### Unit 11: T013
Paths: specs/050-role-workspaces-and-budgets/plan.md, specs/050-role-workspaces-and-budgets/records/v1.1.md, specs/050-role-workspaces-and-budgets/tasks.md, justfile
Budget: 1h
Token budget: 2057
- [x] T013 id = "T013"
    order = 5
    prerequisites = ["T012"]
    requirements = ["FR-001", "FR-002", "FR-003"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Reconcile the plan of the used hours milestone with the returned units, their fixed checks and the role prerequisites. Role: correction. Agent: frontier. Proves: the plan accounts for the hours of each return and distinguishes a corrected binding from a worker delivery. Full text: [records/v1.1.md](records/v1.1.md), section T013."
    acceptance = "```console\n$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_bound_existing_delivery_requires_budget_trailer\n...\nOK\n```"

### Unit 12: T014
Paths: specs/050-role-workspaces-and-budgets/plan.md, specs/050-role-workspaces-and-budgets/records/v1.1.md, specs/050-role-workspaces-and-budgets/tasks.md, justfile
Budget: 1h
Token budget: 2057
- [x] T014 id = "T014"
    order = 6
    prerequisites = ["T013"]
    requirements = ["FR-001", "FR-002"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Separate the private selection of T003 from the checks for returned units in review 267. Keep every bound case. Role: correction. Agent: frontier. Proves: the five original cases and each later recovery case have an unambiguous owner. Full text: [records/v1.1.md](records/v1.1.md), section T014."
    acceptance = "```console\n$ just test-task-bound-commits TaskBoundCommitTest.test_landed_unit_carries_its_hours\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_existing_delivery_recovers_hours_from_commit_time\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_bound_existing_delivery_requires_budget_trailer\n...\nOK\n```"

### Unit 13: T015
Paths: specs/050-role-workspaces-and-budgets/plan.md, specs/050-role-workspaces-and-budgets/records/v1.1.md, specs/050-role-workspaces-and-budgets/tasks.md, justfile
Budget: 1h
Token budget: 2057
- [x] T015 id = "T015"
    order = 7
    prerequisites = ["T014"]
    requirements = ["FR-001", "FR-002"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Identify the scope of the four shared rules and trace the returned units under review 280. Role: correction. Agent: frontier. Proves: each return is separate and no fixed case changes after binding. Full text: [records/v1.1.md](records/v1.1.md), section T015."
    acceptance = "```console\n$ just test-task-bound-commits TaskBoundCommitTest.test_landed_unit_carries_its_hours\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_planning_revision_rebinds_a_corrected_record\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_existing_delivery_recovers_hours_from_commit_time\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_bound_existing_delivery_requires_budget_trailer\n...\nOK\n```"

### Unit 3: T009
Paths: spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/SpeckitStart.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, spec-kit/workflows/README.md, scripts/tests/test_task_bound_commits.py, specs/050-role-workspaces-and-budgets/tasks.md
Budget: 4h
Token budget: 9592
- [ ] T009 id = "T009"
    order = 8
    prerequisites = ["T003"]
    requirements = ["FR-003", "FR-014"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Stop a milestone that used more than its sum and admit its replanning. Role: integration. Agent: frontier. Proves: a milestone cannot run past its sum without being planned again. Full text: [records/v1.1.md](records/v1.1.md), section T009."
    acceptance = "```console\n$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?\n...\n0\n$ just test-task-bound-commits TaskBoundCommitTest.test_overrun_milestone_is_planned_again\n...\nOK\n$ just test-task-bound-commits TaskBoundCommitTest.test_milestones_of_two_features_are_counted_apart\n...\nOK\n```"

### Unit 4: T007
Paths: spec-kit/workflows/formal/SpeckitStart.lean, spec-kit/workflows/formal/SpeckitMain.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, scripts/tests/test_budget_report.py, scripts/tests/github_api.py, scripts/tests/github/**, dotfiles/systemd/budget-watch.service, dotfiles/systemd/budget-watch.timer, justfile, spec-kit/workflows/README.md, specs/050-role-workspaces-and-budgets/tasks.md
Budget: 4h
- [ ] T007 id = "T007"
    order = 9
    prerequisites = ["T009"]
    requirements = ["FR-004", "FR-005", "SC-001", "SC-002"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Print and watch the budgets of several checkouts. Role: integration. Agent: weaker. Proves: a stalled or overrun piece of work is reported without anyone asking. Full text: [records/v1.1.md](records/v1.1.md), section T007."
    acceptance = "```console\n$ just generate-workflows && just install-speckit-flow; echo $?\n...\n0\n$ just test-file scripts/tests/test_budget_report.py\n...\nOK\n$ just _accept-050-v1-1a; echo $?\n...\n0\n```\nOn the owner's host, after `just install`, `systemctl --user is-enabled budget-watch.timer` prints `enabled`."

## Milestone v1.1b: Each role has its own working area, push key and allowed paths
Deliverable: One command that creates the working area of any of the six roles, a check that refuses a commit outside its role, and live rulesets that refuse a forced push or a moved suite tag.
Inspect: after python3 spec-kit/workflows/roles.py materialise --role core --task T197 --root /tmp/ws the file /tmp/ws/core/ROLE.md says what a kernel author may read and write, and /tmp/ws/core/cas-dsl has no directory tests; python3 spec-kit/workflows/protect.py probe prints refused for a forced push, a deleted branch, a moved tag and a deleted tag. A person can judge whether an author who sees only these files can still weaken a test
Acceptance: just _accept-050-v1-1b

### Unit 5: T004
Paths: spec-kit/workflows/roles.py, spec-kit/workflows/roles.toml, spec-kit/workflows/test_roles.py, docs/roles/*.md, specs/050-role-workspaces-and-budgets/tasks.md
Budget: 4h
- [ ] T004 id = "T004"
    order = 10
    prerequisites = []
    requirements = ["FR-006", "FR-007", "FR-008", "SC-003"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Materialize the working area of each role from one table. Role: integration. Agent: frontier. Proves: a worker can be started with only the inputs of its role. Full text: [records/v1.1.md](records/v1.1.md), section T004."
    acceptance = "```console\n$ just test-file spec-kit/workflows/test_roles.py\n...\nOK\n$ root=$(mktemp -d)\n$ locations=$(python3 spec-kit/workflows/roles.py materialise --role core --task T197 --root \"$root\") && test \"$locations\" = \"$(printf '%s\\n' \"$root/core/cas-dsl\" \"$root/core/catalogue\")\" && printf '%s\\n' \"$locations\"\n.../core/cas-dsl\n.../core/catalogue\n$ python3 spec-kit/workflows/roles.py check --role core --root \"$root\"; echo $?\nrole core: cas-dsl ok (tests/ absent, push key cas-dsl-core)\nrole core: catalogue ok (read-only)\n0\n```"

### Unit 6: T005
Paths: spec-kit/workflows/check_role_diff.py, spec-kit/workflows/test_role_diff.py, spec-kit/workflows/formal/Stage.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/formal/PLAN.md, scripts/tests/test_task_bound_commits.py, spec-kit/workflows/README.md, specs/050-role-workspaces-and-budgets/tasks.md
Budget: 4h
- [ ] T005 id = "T005"
    order = 11
    prerequisites = ["T004"]
    requirements = ["FR-009", "FR-010", "SC-004"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Refuse a commit outside its role. Role: integration. Agent: frontier. Proves: a kernel task cannot change a test, and a test task cannot change the kernel. Full text: [records/v1.1.md](records/v1.1.md), section T005."
    acceptance = "```console\n$ just test-file spec-kit/workflows/test_role_diff.py\n...\nRan 11 tests in ...\nOK\n$ just generate-workflows && just install-speckit-flow && just check-workflow-definitions; echo $?\n...\n0\n$ just test-task-bound-commits TaskBoundCommitTest.test_native_commit_checks_the_role\n...\nOK\n```"

### Unit 7: T006
Paths: spec-kit/workflows/protect.py, spec-kit/workflows/protect.toml, spec-kit/workflows/test_protect.py, justfile, specs/050-role-workspaces-and-budgets/tasks.md
Budget: 3h
- [ ] T006 id = "T006"
    order = 12
    prerequisites = ["T004", "T005"]
    requirements = ["FR-011", "SC-005"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Create the push keys and rulesets, and show that they refuse. Role: integration. Agent: frontier. Proves: Git history and published suite tags cannot be rewritten by an ordinary push. Full text: [records/v1.1.md](records/v1.1.md), section T006."
    acceptance = "```console\n$ python3 spec-kit/workflows/protect.py apply\nunchanged\n$ python3 spec-kit/workflows/protect.py check\n4 repositories: 8 rulesets, 5 keys ok\n$ python3 spec-kit/workflows/protect.py probe cas-dsl\ncas-dsl force-push branch: refused\ncas-dsl delete branch: refused\ncas-dsl move tag: refused\ncas-dsl delete tag: refused\n$ just _accept-050-v1-1b; echo $?\n...\n0\n```\nThe first command prints `unchanged` on its second run; the first run lists what it created."

<!-- itree-task-document:v1:end -->
