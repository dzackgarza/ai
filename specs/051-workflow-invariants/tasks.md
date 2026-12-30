# Tasks for Formally specify and verify all Spec Kit workflows [dzackgarza/ai#158](https://github.com/dzackgarza/ai/issues/158)
<!-- GENERATED FROM plan.json — DO NOT EDIT -->

- **Feature:** `051-workflow-invariants`
- **Workflow:** `owner-sdd`

<!-- itree-task-document:v1:start -->
## Milestone v1.1: A coordinator can choose ready work without duplicate decisions or stale ownership
Deliverable: The plan has one decision per key and one justified decision for each observed lane, a ready task remains when work is unfinished, and stale cleanup or assignment state cannot silently take ownership of a later run. The planner's decision functions have an independent review record.
Inspect: Run just check-invariants and inspect the W5-032a/b/c and W1-084a results. Exercise the malformed clock, interrupted cleanup and changed-assignment cases. Open reviews/decide.tsv and check that each function of Decide.lean has an independent disposition.
Acceptance: just check-invariants

### Unit U01: T001
Paths: spec-kit/workflows/invariants/Invariants/W5_032a.lean, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The plan has at most one decision for each key. Role: proof. Agent: open-standard. Proves: W5-032a. Full text: [records/units/T001.md](records/units/T001.md)."
    acceptance = "```console\n$ just check-invariants W5-032a\n```"

### Unit U02: T002
Paths: spec-kit/workflows/invariants/Invariants/W5_032b.lean, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [x] T002 id = "T002"
    order = 1
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Each decision of the plan comes from one need, and at most one acts for each repository. Role: proof. Agent: open-high. Proves: W5-032b. Full text: [records/units/T002.md](records/units/T002.md)."
    acceptance = "```console\n$ just check-invariants W5-032b\n```"

### Unit U03: T003
Paths: spec-kit/workflows/invariants/Invariants/W5_032c.lean, specs/051-workflow-invariants/tasks.md
Budget: 4h
Agent: open-high
- [x] T003 id = "T003"
    order = 2
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Each observed lane of an observed repository has a decision. Role: proof. Agent: open-high. Proves: W5-032c. Full text: [records/units/T003.md](records/units/T003.md)."
    acceptance = "```console\n$ just check-invariants W5-032c\n```"

### Unit U04: T004
Paths: spec-kit/workflows/invariants/Invariants/W1_084a.lean, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [x] T004 id = "T004"
    order = 3
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Unfinished tasks always include a ready task. Role: proof. Agent: open-high. Proves: W1-084a. Full text: [records/units/T004.md](records/units/T004.md)."
    acceptance = "```console\n$ just check-invariants W1-084a\n```"

### Unit U05: T005
Paths: spec-kit/workflows/invariants/Cases/W6_087a.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T005 id = "T005"
    order = 4
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The clock of the cleanup refuses an output of date that is not a time. Role: check of the environment. Agent: open-standard. Proves: W6-087a. Full text: [records/units/T005.md](records/units/T005.md)."
    acceptance = "```console\n$ just check-invariants W6-087a\n```"

### Unit U06: T006
Paths: spec-kit/workflows/invariants/Cases/W6_079.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T006 id = "T006"
    order = 5
    prerequisites = ["T005"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A command that cannot be split does not stop the cleanup of all sessions. Role: repair. Agent: open-standard. Proves: W6-079. Full text: [records/units/T006.md](records/units/T006.md)."
    acceptance = "```console\n$ just check-invariants W6-079\n```"

### Unit U07: T007
Paths: spec-kit/workflows/invariants/Cases/W5_054a.lean, spec-kit/workflows/formal/Returns.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T007 id = "T007"
    order = 6
    prerequisites = ["T006"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The check for a changed assignment is a pure function. Role: extraction. Agent: open-standard. Proves: W5-054a. Full text: [records/units/T007.md](records/units/T007.md)."
    acceptance = "```console\n$ just check-invariants W5-054a\n```"

### Unit U08: T008
Paths: specs/051-workflow-invariants/reviews/decide.tsv, specs/051-workflow-invariants/tasks.md
Budget: 4h
Agent: open-high
- [x] T008 id = "T008"
    order = 7
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the planner. Role: review. Agent: open-high. Proves: review of Decide.lean. Full text: [records/units/T008.md](records/units/T008.md)."
    acceptance = "```console\n$ just check-review decide\n```"

## Milestone v1.2: Investigations and research routes act on current evidence
Deliverable: The named incident, latest observation, research candidate and campaign evidence determine the next action. A refusal explains a possible correction, and an unread or mistimed run cannot count as completed progress.
Inspect: Run just check-invariants, then inspect the cases for a numeric-prefix incident, superseded observation, rejected candidate, unread run and unexamined campaign. Check that the reported next action follows the current record.
Acceptance: just check-invariants

### Unit U09: T009
Paths: spec-kit/workflows/invariants/Cases/W6_060.lean, spec-kit/workflows/formal/Investigation.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T009 id = "T009"
    order = 8
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Another issue whose number starts with the same digits is not the recorded incident. Role: repair. Agent: open-standard. Proves: W6-060. Full text: [records/units/T009.md](records/units/T009.md)."
    acceptance = "```console\n$ just check-invariants W6-060\n$ just test-file scripts/tests/test_systemic_investigation.py\n```"

### Unit U10: T010
Paths: scripts/tests/test_new_observation_ends_the_assessment.py, spec-kit/workflows/formal/Investigation.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T010 id = "T010"
    order = 9
    prerequisites = ["T009"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A new observation sets the assessment of the old one aside. Role: repair. Agent: open-standard. Proves: W6-066. Full text: [records/units/T010.md](records/units/T010.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_new_observation_ends_the_assessment.py\n$ just test-file scripts/tests/test_systemic_investigation.py\n```"

### Unit U11: T011
Paths: spec-kit/workflows/invariants/Cases/W6_003.lean, spec-kit/workflows/formal/Definitions/SystemicInvestigation.lean, spec-kit/workflows/systemic-investigation.yml, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-high
- [x] T011 id = "T011"
    order = 10
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A choice that differs from the records returns to the investigation and starts no repair. Role: repair. Agent: open-high. Proves: W6-003, W6-061. Full text: [records/units/T011.md](records/units/T011.md)."
    acceptance = "```console\n$ just check-invariants W6-003\n$ just test-file scripts/tests/test_systemic_investigation.py\n```"

### Unit U12: T012
Paths: spec-kit/workflows/invariants/Cases/W3_057.lean, spec-kit/workflows/formal/Proof.lean, scripts/tests/fixtures/reduction/lean-toolchain, scripts/tests/fixtures/reduction/Fix/Sol.lean, scripts/tests/test_lean_reduction.py, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-high
- [x] T012 id = "T012"
    order = 11
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A decomposition whose child is the statement itself is refused. Role: repair. Agent: open-high. Proves: W3-057. Full text: [records/units/T012.md](records/units/T012.md)."
    acceptance = "```console\n$ just check-invariants W3-057\n$ just test-file scripts/tests/test_lean_reduction.py\n```"

### Unit U13: T013
Paths: spec-kit/workflows/invariants/Cases/W4_105.lean, spec-kit/workflows/formal/Receiving.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T013 id = "T013"
    order = 12
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A concept design that is not a candidate starts no definition. Role: repair. Agent: open-standard. Proves: W4-105. Full text: [records/units/T013.md](records/units/T013.md)."
    acceptance = "```console\n$ just check-invariants W4-105\n```"

### Unit U14: T014
Paths: spec-kit/workflows/invariants/Cases/W6_077.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T014 id = "T014"
    order = 13
    prerequisites = ["T006"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The time of a watcher is not the time of the attempt. Role: repair. Agent: open-standard. Proves: W6-077. Full text: [records/units/T014.md](records/units/T014.md)."
    acceptance = "```console\n$ just check-invariants W6-077\n$ just test-file scripts/tests/test_openmath_cycle_reap.py\n```"

### Unit U15: T015
Paths: scripts/tests/test_unread_runs_are_no_progress.py, spec-kit/workflows/formal/Monitor.lean, spec-kit/workflows/formal/Program.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T015 id = "T015"
    order = 14
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A project whose runs could not be read does not count as progress. Role: repair. Agent: open-standard. Proves: W5-007. Full text: [records/units/T015.md](records/units/T015.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_unread_runs_are_no_progress.py\n$ just test-file scripts/tests/test_cycle_accounting.py\n```"

### Unit U16: T016
Paths: scripts/tests/test_home_trash_module.py, scripts/home-clean, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T016 id = "T016"
    order = 15
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The cleaner of the home directory finds the module of the trash command. Role: repair. Agent: open-standard. Proves: W6-132. Full text: [records/units/T016.md](records/units/T016.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_home_trash_module.py\n```"

### Unit U17: T017
Paths: spec-kit/workflows/invariants/Cases/W4_037.lean, spec-kit/workflows/formal/Research.lean, spec-kit/workflows/formal/Extensions/Campaign.lean, spec-kit/extensions/mathematical-research/scripts/check_contracts.py, spec-kit/extensions/mathematical-research/workflows/campaign.yml, .specify/extensions/mathematical-research/workflows/campaign.yml, .specify/workflows/mr-campaign/workflow.yml, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [x] T017 id = "T017"
    order = 16
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A campaign closes only on deliverables that an examination read. Role: repair. Agent: open-high. Proves: W4-037, W4-038. Full text: [records/units/T017.md](records/units/T017.md)."
    acceptance = "```console\n$ just check-invariants W4-037\n$ python3 spec-kit/extensions/mathematical-research/scripts/check_contracts.py\n```"

### Unit U18: T018
Paths: spec-kit/workflows/invariants/Cases/W4_073.lean, spec-kit/workflows/formal/Receiving.lean, spec-kit/workflows/formal/Extensions/Exposition.lean, spec-kit/extensions/mathematical-research/workflows/exposition.yml, .specify/extensions/mathematical-research/workflows/exposition.yml, .specify/workflows/mr-exposition/workflow.yml, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T018 id = "T018"
    order = 17
    prerequisites = ["T013"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The number of units in the plan of an exposition is checked while the author can correct it. Role: repair. Agent: open-standard. Proves: W4-073. Full text: [records/units/T018.md](records/units/T018.md)."
    acceptance = "```console\n$ just check-invariants W4-073\n```"

### Unit U19: T019
Paths: spec-kit/workflows/invariants/Cases/W6_078.lean, spec-kit/workflows/formal/Contract.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T019 id = "T019"
    order = 18
    prerequisites = ["T014"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "An assigned path means the same in the contract and in the cleanup of sessions. Role: repair. Agent: open-standard. Proves: W6-078, W6-157. Full text: [records/units/T019.md](records/units/T019.md)."
    acceptance = "```console\n$ just check-invariants W6-078\n$ just test-file scripts/tests/test_operation_contract.py\n$ just test-file scripts/tests/test_repository_issue_cycle_reap.py\n$ just test-file scripts/tests/test_openmath_cycle_reap.py\n```"

### Unit U20: T020
Paths: spec-kit/workflows/invariants/Cases/W6_024.lean, scripts/tests/test_coordinate_checks.py, spec-kit/workflows/formal/Coordinate.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T020 id = "T020"
    order = 19
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The refusal of a design run that is complete names an action that is still possible. Role: repair. Agent: open-standard. Proves: W6-024. Full text: [records/units/T020.md](records/units/T020.md)."
    acceptance = "```console\n$ just check-invariants W6-024\n$ just test-file scripts/tests/test_coordinate_checks.py\n```"

## Milestone v1.3: A failed or stalled run recovers without unsafe publication
Deliverable: The workflow resumes after failed synchronization or an ended session, reports stalls and host drift, and refuses an unauthorized workflow edit or out-of-run commit. The selected run retains a safe scope and measured limit.
Inspect: Run just check-invariants and inspect the failed-build retry, dead-session release, wrong-engine, stalled-cycle and out-of-run commit cases. Follow their recorded next actions and refusal reasons.
Acceptance: just check-invariants

### Unit U21: T021
Paths: scripts/tests/test_disk_repair.py, spec-kit/workflows/formal/Disk.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T021 id = "T021"
    order = 20
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Emptying the trash of a repair run names what it could not remove. Role: repair. Agent: open-standard. Proves: W6-123. Full text: [records/units/T021.md](records/units/T021.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_disk_repair.py\n```"

### Unit U22: T022
Paths: spec-kit/workflows/invariants/Cases/W6_076.lean, spec-kit/workflows/formal/Occurrence.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T022 id = "T022"
    order = 21
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A worker whose session ended without a result does not hold its operation. Role: repair. Agent: open-standard. Proves: W6-076. Full text: [records/units/T022.md](records/units/T022.md)."
    acceptance = "```console\n$ just check-invariants W6-076\n$ just test-file scripts/tests/test_operation_contract.py\n$ just test-file scripts/tests/test_repository_issue_cycle_reap.py\n```"

### Unit U23: T023
Paths: scripts/tests/test_production_sync.py, scripts/production-sync, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T023 id = "T023"
    order = 22
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A failed build of the workflow program runs again at the next synchronisation. Role: repair. Agent: open-standard. Proves: W7-045. Full text: [records/units/T023.md](records/units/T023.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_production_sync.py\n```"

### Unit U24: T024
Paths: scripts/tests/test_check_workflow_release.py, scripts/check_workflow_release.py, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T024 id = "T024"
    order = 23
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A commit with a workflow file changed by hand is refused. Role: repair. Agent: open-standard. Proves: W7-036a. Full text: [records/units/T024.md](records/units/T024.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_check_workflow_release.py\n$ python3 scripts/check_workflow_release.py\n```"

### Unit U25: T025
Paths: scripts/tests/test_production_sync.py, scripts/production-sync, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T025 id = "T025"
    order = 24
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A host with another engine than the pinned one says so at each synchronisation. Role: repair. Agent: open-standard. Proves: W7-046a. Full text: [records/units/T025.md](records/units/T025.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_production_sync.py\n```"

### Unit U26: T026
Paths: spec-kit/workflows/invariants/Cases/W6_002.lean, spec-kit/workflows/formal/Definitions/CoordinateWorkstream.lean, spec-kit/workflows/formal/Definitions/DriveAgent.lean, spec-kit/workflows/formal/Definitions/HourlyGithubImplementation.lean, spec-kit/workflows/formal/Definitions/ResearchPlan.lean, spec-kit/workflows/formal/Definitions/ResearchTask.lean, spec-kit/workflows/formal/Definitions/SystemicInvestigation.lean, spec-kit/workflows/coordinate-workstream.yml, spec-kit/workflows/drive-agent.yml, spec-kit/workflows/hourly-github-implementation.yml, spec-kit/workflows/research-plan.yml, spec-kit/workflows/research-task.yml, spec-kit/workflows/systemic-investigation.yml, spec-kit/workflows/formal/Table.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T026 id = "T026"
    order = 25
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A run that ended without its delivery goes to a new run at once. Role: repair. Agent: open-standard. Proves: W6-002. Full text: [records/units/T026.md](records/units/T026.md)."
    acceptance = "```console\n$ just check-invariants W6-002\n$ just test-file scripts/tests/test_systemic_investigation.py\n```"

### Unit U27: T027
Paths: spec-kit/extensions/mathematical-research/scripts/check_contracts.py, spec-kit/workflows/formal/Research.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T027 id = "T027"
    order = 26
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Work packets made at the same time share one bound. Role: repair. Agent: open-standard. Proves: W4-004. Full text: [records/units/T027.md](records/units/T027.md)."
    acceptance = "```console\n$ python3 spec-kit/extensions/mathematical-research/scripts/check_contracts.py\n```"

### Unit U28: T028
Paths: spec-kit/workflows/invariants/Cases/W7_014.lean, spec-kit/workflows/formal/Author.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T028 id = "T028"
    order = 27
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "No option of a gate is a rejection by accident. Role: repair. Agent: open-standard. Proves: W7-014. Full text: [records/units/T028.md](records/units/T028.md)."
    acceptance = "```console\n$ just check-invariants W7-014\n```"

### Unit U29: T029
Paths: spec-kit/workflows/invariants/Invariants/W6_085.lean, spec-kit/workflows/formal/Occurrence.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T029 id = "T029"
    order = 28
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The comparison of a time spent with its limit is right for decimal numbers. Role: repair. Agent: open-standard. Proves: W6-085. Full text: [records/units/T029.md](records/units/T029.md)."
    acceptance = "```console\n$ just check-invariants W6-085\n$ just test-file scripts/tests/test_operation_contract.py\n```"

### Unit U30: T030
Paths: spec-kit/workflows/invariants/Invariants/W4_110.lean, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T030 id = "T030"
    order = 29
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The name of a scope has only characters that are safe in a path. Role: proof. Agent: open-standard. Proves: W4-110. Full text: [records/units/T030.md](records/units/T030.md)."
    acceptance = "```console\n$ just check-invariants W4-110\n```"

### Unit U31: T031
Paths: spec-kit/workflows/invariants/Invariants/W5_020.lean, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T031 id = "T031"
    order = 30
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A cycle gets the finding that it stalled exactly when nothing changed. Role: proof. Agent: open-standard. Proves: W5-020. Full text: [records/units/T031.md](records/units/T031.md)."
    acceptance = "```console\n$ just check-invariants W5-020\n```"

### Unit U32: T032
Paths: spec-kit/workflows/invariants/Invariants/W7_063.lean, specs/051-workflow-invariants/tasks.md
Budget: 2h
Agent: open-standard
- [x] T032 id = "T032"
    order = 31
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Outside a run a commit is accepted only below the workflow definitions, or as declared trivial. Role: proof. Agent: open-standard. Proves: W7-063. Full text: [records/units/T032.md](records/units/T032.md)."
    acceptance = "```console\n$ just check-invariants W7-063\n```"

## Milestone v1.4: Intake and unit delivery have an independent invariant review
Deliverable: Independent review tables cover request registration, contribution, observation, unit states, binding, landing, publication and work selection. Each inspected function has a disposition and any missing invariant is visible to the owner.
Inspect: Open the review tables from register.tsv through speckitorder.tsv. Match their rows to the named source functions and check the resulting missing-invariant entries in the register. Run just check-invariants.
Acceptance: just check-invariants

### Unit U33: T033
Paths: specs/051-workflow-invariants/reviews/register.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [x] T033 id = "T033"
    order = 32
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the register of requests, reviews and assignments. Role: review. Agent: open-high. Proves: review of Register.lean. Full text: [records/units/T033.md](records/units/T033.md)."
    acceptance = "```console\n$ just check-review register unnamed\n```"

### Unit U34: T034
Paths: specs/051-workflow-invariants/reviews/contribution.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [x] T034 id = "T034"
    order = 33
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the gate that accepts a contribution. Role: review. Agent: open-high. Proves: review of Contribution.lean. Full text: [records/units/T034.md](records/units/T034.md)."
    acceptance = "```console\n$ just check-review contribution unnamed\n```"

### Unit U35: T035
Paths: specs/051-workflow-invariants/reviews/observe.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [x] T035 id = "T035"
    order = 34
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the steps that check an agent's claim against the repository. Role: review. Agent: open-high. Proves: review of Observe.lean. Full text: [records/units/T035.md](records/units/T035.md)."
    acceptance = "```console\n$ just check-review observe unnamed\n```"

### Unit U36: T036
Paths: specs/051-workflow-invariants/reviews/unitlife.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [ ] T036 id = "T036"
    order = 35
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the states of one unit in a run. Role: review. Agent: open-high. Proves: review of UnitLife.lean. Full text: [records/units/T036.md](records/units/T036.md)."
    acceptance = "```console\n$ just check-review unitlife unnamed\n```"

### Unit U37: T037
Paths: specs/051-workflow-invariants/reviews/stage-pathOf.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [ ] T037 id = "T037"
    order = 36
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the choice of a unit and its budget. Role: review. Agent: open-high. Proves: review of Stage.lean, from pathOf to assignBudget. Full text: [records/units/T037.md](records/units/T037.md)."
    acceptance = "```console\n$ just check-review stage unnamed pathOf assignBudget\n```"

### Unit U38: T038
Paths: specs/051-workflow-invariants/reviews/stage-capCheck.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [ ] T038 id = "T038"
    order = 37
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the binding, the steps and the commit of a unit. Role: review. Agent: open-high. Proves: review of Stage.lean, from capCheck to commitRecord. Full text: [records/units/T038.md](records/units/T038.md)."
    acceptance = "```console\n$ just check-review stage unnamed capCheck commitRecord\n```"

### Unit U39: T039
Paths: specs/051-workflow-invariants/reviews/stage-landedResult.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [ ] T039 id = "T039"
    order = 38
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the landing and the publication of a unit. Role: review. Agent: open-high. Proves: review of Stage.lean, from landedResult to publishedPlanning. Full text: [records/units/T039.md](records/units/T039.md)."
    acceptance = "```console\n$ just check-review stage unnamed landedResult publishedPlanning\n```"

### Unit U40: T040
Paths: specs/051-workflow-invariants/reviews/owners.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [x] T040 id = "T040"
    order = 39
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the table of open runs on the remote. Role: review. Agent: open-high. Proves: review of Owners.lean. Full text: [records/units/T040.md](records/units/T040.md)."
    acceptance = "```console\n$ just check-review owners unnamed\n```"

### Unit U41: T041
Paths: specs/051-workflow-invariants/reviews/speckitstart.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [ ] T041 id = "T041"
    order = 40
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the start and the recovery of a run. Role: review. Agent: open-high. Proves: review of SpeckitStart.lean. Full text: [records/units/T041.md](records/units/T041.md)."
    acceptance = "```console\n$ just check-review speckitstart unnamed\n```"

### Unit U42: T042
Paths: specs/051-workflow-invariants/reviews/speckitlanes.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [ ] T042 id = "T042"
    order = 41
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the published list of lanes. Role: review. Agent: open-high. Proves: review of SpeckitLanes.lean. Full text: [records/units/T042.md](records/units/T042.md)."
    acceptance = "```console\n$ just check-review speckitlanes unnamed\n```"

### Unit U43: T043
Paths: specs/051-workflow-invariants/reviews/speckitorder.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T043 id = "T043"
    order = 42
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the order of the units and the reasons for a refusal. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of SpeckitOrder.lean. Full text: [records/units/T043.md](records/units/T043.md)."
    acceptance = "```console\n$ just check-review speckitorder unnamed\n```"

## Milestone v1.5: Research, proof and task contracts have an independent invariant review
Deliverable: Independent review tables cover common run reads, research review, research tasks, formal proof checks, task-list reading, contract schemas and returned results. The owner can see which obligations lack a checked invariant.
Inspect: Open speckitbase.tsv, researchreview.tsv, research.tsv, proof.tsv, tasks.tsv, contract.tsv and returns.tsv under reviews/. Check each source function's disposition against the invariant register and run just check-invariants.
Acceptance: just check-invariants

### Unit U44: T044
Paths: specs/051-workflow-invariants/reviews/speckitbase.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T044 id = "T044"
    order = 43
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the common reads of a run. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of SpeckitBase.lean. Full text: [records/units/T044.md](records/units/T044.md)."
    acceptance = "```console\n$ just check-review speckitbase unnamed\n```"

### Unit U45: T045
Paths: specs/051-workflow-invariants/reviews/researchreview.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T045 id = "T045"
    order = 44
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the reviews of research work. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of ResearchReview.lean. Full text: [records/units/T045.md](records/units/T045.md)."
    acceptance = "```console\n$ just check-review researchreview unnamed\n```"

### Unit U46: T046
Paths: specs/051-workflow-invariants/reviews/research.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T046 id = "T046"
    order = 45
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the research tasks and their premises. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Research.lean. Full text: [records/units/T046.md](records/units/T046.md)."
    acceptance = "```console\n$ just check-review research unnamed\n```"

### Unit U47: T047
Paths: specs/051-workflow-invariants/reviews/proof.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T047 id = "T047"
    order = 46
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the checks of a formal proof. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Proof.lean. Full text: [records/units/T047.md](records/units/T047.md)."
    acceptance = "```console\n$ just check-review proof unnamed\n```"

### Unit U48: T048
Paths: specs/051-workflow-invariants/reviews/tasks.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T048 id = "T048"
    order = 47
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the reading of a task list. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Tasks.lean. Full text: [records/units/T048.md](records/units/T048.md)."
    acceptance = "```console\n$ just check-review tasks unnamed\n```"

### Unit U49: T049
Paths: specs/051-workflow-invariants/reviews/contract.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T049 id = "T049"
    order = 48
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the schemas of the records. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Contract.lean. Full text: [records/units/T049.md](records/units/T049.md)."
    acceptance = "```console\n$ just check-review contract unnamed\n```"

### Unit U50: T050
Paths: specs/051-workflow-invariants/reviews/returns.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T050 id = "T050"
    order = 49
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the results that a worker returns. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Returns.lean. Full text: [records/units/T050.md](records/units/T050.md)."
    acceptance = "```console\n$ just check-review returns unnamed\n```"

## Milestone v1.6: Orchestration and machine maintenance have an independent invariant review
Deliverable: Independent review tables cover the orchestration cycle, observation collection, dispatch, cleanup, cross-repository coordination, hourly issue cycle, installation, disk limits and workflow generation. Missing obligations are recorded where the owner can act on them.
Inspect: Open driver.tsv through generate.tsv under reviews/. Check each source function's disposition and any new invariant against the register, then run just check-invariants.
Acceptance: just check-invariants

### Unit U51: T051
Paths: specs/051-workflow-invariants/reviews/driver.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T051 id = "T051"
    order = 50
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the cycle of the orchestrator. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Driver.lean. Full text: [records/units/T051.md](records/units/T051.md)."
    acceptance = "```console\n$ just check-review driver unnamed\n```"

### Unit U52: T052
Paths: specs/051-workflow-invariants/reviews/orchestrator.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T052 id = "T052"
    order = 51
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the choice of chats for work. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Orchestrator.lean. Full text: [records/units/T052.md](records/units/T052.md)."
    acceptance = "```console\n$ just check-review orchestrator unnamed\n```"

### Unit U53: T053
Paths: specs/051-workflow-invariants/reviews/collect.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T053 id = "T053"
    order = 52
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the observations that a cycle collects. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Collect.lean. Full text: [records/units/T053.md](records/units/T053.md)."
    acceptance = "```console\n$ just check-review collect unnamed\n```"

### Unit U54: T054
Paths: specs/051-workflow-invariants/reviews/dispatch.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T054 id = "T054"
    order = 53
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the messages to a chat and their proof of delivery. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Dispatch.lean. Full text: [records/units/T054.md](records/units/T054.md)."
    acceptance = "```console\n$ just check-review dispatch unnamed\n```"

### Unit U55: T055
Paths: specs/051-workflow-invariants/reviews/reap.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T055 id = "T055"
    order = 54
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the removal of old sessions and workspaces. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Reap.lean. Full text: [records/units/T055.md](records/units/T055.md)."
    acceptance = "```console\n$ just check-review reap unnamed\n```"

### Unit U56: T056
Paths: specs/051-workflow-invariants/reviews/coordinate.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T056 id = "T056"
    order = 55
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the workflow that coordinates several repositories. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Coordinate.lean. Full text: [records/units/T056.md](records/units/T056.md)."
    acceptance = "```console\n$ just check-review coordinate unnamed\n```"

### Unit U57: T057
Paths: specs/051-workflow-invariants/reviews/hourly.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T057 id = "T057"
    order = 56
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the hourly cycle of a repository's issues. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Hourly.lean. Full text: [records/units/T057.md](records/units/T057.md)."
    acceptance = "```console\n$ just check-review hourly unnamed\n```"

### Unit U58: T058
Paths: specs/051-workflow-invariants/reviews/install.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T058 id = "T058"
    order = 57
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the installation of the programs on a machine. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Install.lean. Full text: [records/units/T058.md](records/units/T058.md)."
    acceptance = "```console\n$ just check-review install unnamed\n```"

### Unit U59: T059
Paths: specs/051-workflow-invariants/reviews/disk.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T059 id = "T059"
    order = 58
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the limits of disk space. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Disk.lean. Full text: [records/units/T059.md](records/units/T059.md)."
    acceptance = "```console\n$ just check-review disk unnamed\n```"

### Unit U60: T060
Paths: specs/051-workflow-invariants/reviews/generate.tsv, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: frontier
- [ ] T060 id = "T060"
    order = 59
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the generator of the workflow definitions and proofs. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Generate.lean. Full text: [records/units/T060.md](records/units/T060.md)."
    acceptance = "```console\n$ just check-review generate unnamed\n```"

## Milestone v1.7: Workflow definitions and driven sessions are checked by a program where an agent's word decided
Deliverable: A changed workflow definition reaches main only after a filed review of exactly that text, a reviewed definition cannot change without a new review, and a program observes that a driven session started and ended.
Inspect: Open L1-02, W6-033, W6-034 and W6-037 in invariants.md, then run just check-invariants L1-02 W6-033 W6-034 W6-037.
Acceptance: just check-invariants L1-02 W6-033 W6-034 W6-037

### Unit U62: T062
Paths: docs/workflow-laws.md, scripts/tests/test_reviewed_planning.py, scripts/tests/test_workflow_design.py, spec-kit/workflows/README.md, spec-kit/workflows/breaches.tsv, spec-kit/workflows/formal/Contribution.lean, spec-kit/workflows/formal/Definitions/WorkflowDesign.lean, spec-kit/workflows/formal/WorkflowDesign.lean, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/workflow-design.yml, specs/051-workflow-invariants/invariants.md, specs/051-workflow-invariants/invariants.tsv, specs/051-workflow-invariants/plan.json, specs/051-workflow-invariants/tasks.md
Budget: 6h
Agent: open-high
- [ ] T062 id = "T062"
    order = 60
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A changed workflow definition is reviewed before it reaches main. Role: repair. Agent: open-high. Proves: L1-02. Full text: [records/units/T062.md](records/units/T062.md)."
    acceptance = "```console\n$ just generate-workflows\n$ just check-invariants L1-02\n$ just test-file scripts/tests/test_reviewed_planning.py\n```"

### Unit U63: T063
Paths: docs/workflow-laws.md, scripts/tests/test_reviewed_planning.py, spec-kit/workflows/formal/Generate.lean, spec-kit/workflows/formal/Judged.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/invariants.md, specs/051-workflow-invariants/invariants.tsv, specs/051-workflow-invariants/plan.json, specs/051-workflow-invariants/tasks.md
Budget: 3h
Agent: open-high
- [ ] T063 id = "T063"
    order = 61
    prerequisites = ["T062"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A reviewed workflow definition changes on main only with a new review. Role: repair. Agent: open-high. Proves: L1-02. Full text: [records/units/T063.md](records/units/T063.md)."
    acceptance = "```console\n$ just generate-workflows\n$ just check-invariants L1-02\n$ just test-file scripts/tests/test_reviewed_planning.py\n```"

### Unit U64: T064
Paths: docs/coordinating-agents.md, scripts/tests/test_session.py, spec-kit/workflows/breaches.tsv, spec-kit/workflows/drive-agent.yml, spec-kit/workflows/formal/Definitions/DriveAgent.lean, spec-kit/workflows/formal/Flow.lean, spec-kit/workflows/formal/Session.lean, spec-kit/workflows/formal/SpeckitMain.lean, spec-kit/workflows/formal/lakefile.toml, spec-kit/workflows/formal/manifest.json, spec-kit/workflows/invariants/Cases/W6_037.lean, specs/051-workflow-invariants/invariants.md, specs/051-workflow-invariants/invariants.tsv, specs/051-workflow-invariants/plan.json, specs/051-workflow-invariants/tasks.md
Budget: 5h
Agent: open-high
- [ ] T064 id = "T064"
    order = 62
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A program observes that a driven session started and ended. Role: repair. Agent: open-high. Proves: W6-033, W6-034, W6-037. Full text: [records/units/T064.md](records/units/T064.md)."
    acceptance = "```console\n$ just generate-workflows\n$ just check-invariants W6-037 W6-033 W6-034\n$ just test-file scripts/tests/test_session.py\n```"

<!-- itree-task-document:v1:end -->
