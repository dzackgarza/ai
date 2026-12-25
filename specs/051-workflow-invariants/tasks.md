# Tasks for [Formally specify and verify all Spec Kit workflows](https://github.com/dzackgarza/ai/issues/158)

Each task has a record in [records/units/](records/units/) that holds its full text: the result, the files to read, the exact text to write, and the check. A worker needs its record and the files that the record names, and nothing else. A box is ticked only by the commit that lands the reviewed change. Ids are never reused.

<!-- itree-task-document:v1:start -->
## Milestone v1.1: The first units of each kind land without a decision by the worker
Deliverable: a proof, an extraction, a repair, a check of the environment and a review of one source file, each done from its record alone.
Inspect: run just check-invariants on main; the list names the proofs, and the review table names each function of Decide.lean
Acceptance: just check-invariants

### Unit 1: T001
Paths: spec-kit/workflows/invariants/Invariants/W5_032a.lean, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The plan has at most one decision for each key. Role: proof. Agent: open-standard. Proves: W5-032a. Full text: [records/units/T001.md](records/units/T001.md)."
    acceptance = "```console\n$ just check-invariants W5-032a\n```"

### Unit 2: T002
Paths: spec-kit/workflows/invariants/Invariants/W5_032b.lean, specs/051-workflow-invariants/tasks.md
Budget: 3h

- [x] T002 id = "T002"
    order = 1
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Each decision of the plan comes from one need, and at most one acts for each repository. Role: proof. Agent: open-high. Proves: W5-032b. Full text: [records/units/T002.md](records/units/T002.md)."
    acceptance = "```console\n$ just check-invariants W5-032b\n```"

### Unit 3: T003
Paths: spec-kit/workflows/invariants/Invariants/W5_032c.lean, specs/051-workflow-invariants/tasks.md
Budget: 4h

- [x] T003 id = "T003"
    order = 2
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Each observed lane of an observed repository has a decision. Role: proof. Agent: open-high. Proves: W5-032c. Full text: [records/units/T003.md](records/units/T003.md)."
    acceptance = "```console\n$ just check-invariants W5-032c\n```"

### Unit 4: T004
Paths: spec-kit/workflows/invariants/Invariants/W1_084a.lean, specs/051-workflow-invariants/tasks.md
Budget: 3h

- [x] T004 id = "T004"
    order = 3
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Unfinished tasks always include a ready task. Role: proof. Agent: open-high. Proves: W1-084a. Full text: [records/units/T004.md](records/units/T004.md)."
    acceptance = "```console\n$ just check-invariants W1-084a\n```"

### Unit 5: T005
Paths: spec-kit/workflows/invariants/Cases/W6_087a.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T005 id = "T005"
    order = 4
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The clock of the cleanup refuses an output of date that is not a time. Role: check of the environment. Agent: open-standard. Proves: W6-087a. Full text: [records/units/T005.md](records/units/T005.md)."
    acceptance = "```console\n$ just check-invariants W6-087a\n```"

### Unit 6: T006
Paths: spec-kit/workflows/invariants/Cases/W6_079.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T006 id = "T006"
    order = 5
    prerequisites = ["T005"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A command that cannot be split does not stop the cleanup of all sessions. Role: repair. Agent: open-standard. Proves: W6-079. Full text: [records/units/T006.md](records/units/T006.md)."
    acceptance = "```console\n$ just check-invariants W6-079\n```"

### Unit 7: T007
Paths: spec-kit/workflows/invariants/Cases/W5_054a.lean, spec-kit/workflows/formal/Returns.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T007 id = "T007"
    order = 6
    prerequisites = ["T006"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The check for a changed assignment is a pure function. Role: extraction. Agent: open-standard. Proves: W5-054a. Full text: [records/units/T007.md](records/units/T007.md)."
    acceptance = "```console\n$ just check-invariants W5-054a\n```"

### Unit 8: T008
Paths: specs/051-workflow-invariants/reviews/decide.tsv, specs/051-workflow-invariants/tasks.md
Budget: 4h

- [ ] T008 id = "T008"
    order = 7
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Find the missing invariants of the planner. Role: review. Agent: open-high. Proves: review of Decide.lean. Full text: [records/units/T008.md](records/units/T008.md)."
    acceptance = "```console\n$ just check-review decide\n```"

### Unit 9: T009
Paths: spec-kit/workflows/invariants/Cases/W6_060.lean, spec-kit/workflows/formal/Investigation.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T009 id = "T009"
    order = 8
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Another issue whose number starts with the same digits is not the recorded incident. Role: repair. Agent: open-standard. Proves: W6-060. Full text: [records/units/T009.md](records/units/T009.md)."
    acceptance = "```console\n$ just check-invariants W6-060\n$ just test-file scripts/tests/test_systemic_investigation.py\n```"

### Unit 10: T010
Paths: scripts/tests/test_new_observation_ends_the_assessment.py, spec-kit/workflows/formal/Investigation.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T010 id = "T010"
    order = 9
    prerequisites = ["T009"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A new observation sets the assessment of the old one aside. Role: repair. Agent: open-standard. Proves: W6-066. Full text: [records/units/T010.md](records/units/T010.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_new_observation_ends_the_assessment.py\n$ just test-file scripts/tests/test_systemic_investigation.py\n```"

### Unit 11: T011
Paths: spec-kit/workflows/invariants/Cases/W6_003.lean, spec-kit/workflows/formal/Definitions/SystemicInvestigation.lean, spec-kit/workflows/systemic-investigation.yml, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T011 id = "T011"
    order = 10
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A choice that differs from the records returns to the investigation and starts no repair. Role: repair. Agent: open-high. Proves: W6-003, W6-061. Full text: [records/units/T011.md](records/units/T011.md)."
    acceptance = "```console\n$ just check-invariants W6-003\n$ just test-file scripts/tests/test_systemic_investigation.py\n```"

### Unit 12: T012
Paths: spec-kit/workflows/invariants/Cases/W3_057.lean, spec-kit/workflows/formal/Proof.lean, scripts/tests/fixtures/reduction/lean-toolchain, scripts/tests/fixtures/reduction/Fix/Sol.lean, scripts/tests/test_lean_reduction.py, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T012 id = "T012"
    order = 11
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A decomposition whose child is the statement itself is refused. Role: repair. Agent: open-high. Proves: W3-057. Full text: [records/units/T012.md](records/units/T012.md)."
    acceptance = "```console\n$ just check-invariants W3-057\n$ just test-file scripts/tests/test_lean_reduction.py\n```"

### Unit 13: T013
Paths: spec-kit/workflows/invariants/Cases/W4_105.lean, spec-kit/workflows/formal/Receiving.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T013 id = "T013"
    order = 12
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A concept design that is not a candidate starts no definition. Role: repair. Agent: open-standard. Proves: W4-105. Full text: [records/units/T013.md](records/units/T013.md)."
    acceptance = "```console\n$ just check-invariants W4-105\n```"

### Unit 14: T014
Paths: spec-kit/workflows/invariants/Cases/W6_077.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T014 id = "T014"
    order = 13
    prerequisites = ["T006"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The time of a watcher is not the time of the attempt. Role: repair. Agent: open-standard. Proves: W6-077. Full text: [records/units/T014.md](records/units/T014.md)."
    acceptance = "```console\n$ just check-invariants W6-077\n$ just test-file scripts/tests/test_openmath_cycle_reap.py\n```"

### Unit 15: T015
Paths: scripts/tests/test_unread_runs_are_no_progress.py, spec-kit/workflows/formal/Monitor.lean, spec-kit/workflows/formal/Program.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T015 id = "T015"
    order = 14
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A project whose runs could not be read does not count as progress. Role: repair. Agent: open-standard. Proves: W5-007. Full text: [records/units/T015.md](records/units/T015.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_unread_runs_are_no_progress.py\n$ just test-file scripts/tests/test_cycle_accounting.py\n```"

### Unit 16: T016
Paths: scripts/tests/test_home_trash_module.py, scripts/home-clean, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T016 id = "T016"
    order = 15
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The cleaner of the home directory finds the module of the trash command. Role: repair. Agent: open-standard. Proves: W6-132. Full text: [records/units/T016.md](records/units/T016.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_home_trash_module.py\n```"

### Unit 17: T017
Paths: spec-kit/workflows/invariants/Cases/W4_037.lean, spec-kit/workflows/formal/Research.lean, spec-kit/workflows/formal/Extensions/Campaign.lean, spec-kit/extensions/mathematical-research/scripts/check_contracts.py, spec-kit/extensions/mathematical-research/workflows/campaign.yml, .specify/extensions/mathematical-research/workflows/campaign.yml, .specify/workflows/mr-campaign/workflow.yml, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 3h

- [x] T017 id = "T017"
    order = 16
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A campaign closes only on deliverables that an examination read. Role: repair. Agent: open-high. Proves: W4-037, W4-038. Full text: [records/units/T017.md](records/units/T017.md)."
    acceptance = "```console\n$ just check-invariants W4-037\n$ python3 spec-kit/extensions/mathematical-research/scripts/check_contracts.py\n```"

### Unit 18: T018
Paths: spec-kit/workflows/invariants/Cases/W4_073.lean, spec-kit/workflows/formal/Receiving.lean, spec-kit/workflows/formal/Extensions/Exposition.lean, spec-kit/extensions/mathematical-research/workflows/exposition.yml, .specify/extensions/mathematical-research/workflows/exposition.yml, .specify/workflows/mr-exposition/workflow.yml, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T018 id = "T018"
    order = 17
    prerequisites = ["T013"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The number of units in the plan of an exposition is checked while the author can correct it. Role: repair. Agent: open-standard. Proves: W4-073. Full text: [records/units/T018.md](records/units/T018.md)."
    acceptance = "```console\n$ just check-invariants W4-073\n```"

### Unit 19: T019
Paths: spec-kit/workflows/invariants/Cases/W6_078.lean, spec-kit/workflows/formal/Contract.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [ ] T019 id = "T019"
    order = 18
    prerequisites = ["T014"]
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "An assigned path means the same in the contract and in the cleanup of sessions. Role: repair. Agent: open-standard. Proves: W6-078, W6-157. Full text: [records/units/T019.md](records/units/T019.md)."
    acceptance = "```console\n$ just check-invariants W6-078\n$ just test-file scripts/tests/test_operation_contract.py\n$ just test-file scripts/tests/test_repository_issue_cycle_reap.py\n$ just test-file scripts/tests/test_openmath_cycle_reap.py\n```"

### Unit 20: T020
Paths: spec-kit/workflows/invariants/Cases/W6_024.lean, scripts/tests/test_coordinate_checks.py, spec-kit/workflows/formal/Coordinate.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T020 id = "T020"
    order = 19
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The refusal of a design run that is complete names an action that is still possible. Role: repair. Agent: open-standard. Proves: W6-024. Full text: [records/units/T020.md](records/units/T020.md)."
    acceptance = "```console\n$ just check-invariants W6-024\n$ just test-file scripts/tests/test_coordinate_checks.py\n```"

### Unit 21: T021
Paths: scripts/tests/test_disk_repair.py, spec-kit/workflows/formal/Disk.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T021 id = "T021"
    order = 20
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Emptying the trash of a repair run names what it could not remove. Role: repair. Agent: open-standard. Proves: W6-123. Full text: [records/units/T021.md](records/units/T021.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_disk_repair.py\n```"

### Unit 22: T022
Paths: spec-kit/workflows/invariants/Cases/W6_076.lean, spec-kit/workflows/formal/Occurrence.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T022 id = "T022"
    order = 21
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A worker whose session ended without a result does not hold its operation. Role: repair. Agent: open-standard. Proves: W6-076. Full text: [records/units/T022.md](records/units/T022.md)."
    acceptance = "```console\n$ just check-invariants W6-076\n$ just test-file scripts/tests/test_operation_contract.py\n$ just test-file scripts/tests/test_repository_issue_cycle_reap.py\n```"

### Unit 23: T023
Paths: scripts/tests/test_production_sync.py, scripts/production-sync, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [x] T023 id = "T023"
    order = 22
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A failed build of the workflow program runs again at the next synchronisation. Role: repair. Agent: open-standard. Proves: W7-045. Full text: [records/units/T023.md](records/units/T023.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_production_sync.py\n```"

### Unit 24: T024
Paths: scripts/tests/test_check_workflow_release.py, scripts/check_workflow_release.py, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [ ] T024 id = "T024"
    order = 23
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A commit with a workflow file changed by hand is refused. Role: repair. Agent: open-standard. Proves: W7-036a. Full text: [records/units/T024.md](records/units/T024.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_check_workflow_release.py\n$ python3 scripts/check_workflow_release.py\n```"

### Unit 25: T025
Paths: scripts/tests/test_production_sync.py, scripts/production-sync, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [ ] T025 id = "T025"
    order = 24
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A host with another engine than the pinned one says so at each synchronisation. Role: repair. Agent: open-standard. Proves: W7-046a. Full text: [records/units/T025.md](records/units/T025.md)."
    acceptance = "```console\n$ just test-file scripts/tests/test_production_sync.py\n```"

### Unit 26: T026
Paths: spec-kit/workflows/invariants/Cases/W6_002.lean, spec-kit/workflows/formal/Definitions/CoordinateWorkstream.lean, spec-kit/workflows/formal/Definitions/DriveAgent.lean, spec-kit/workflows/formal/Definitions/HourlyGithubImplementation.lean, spec-kit/workflows/formal/Definitions/ResearchPlan.lean, spec-kit/workflows/formal/Definitions/ResearchTask.lean, spec-kit/workflows/formal/Definitions/SystemicInvestigation.lean, spec-kit/workflows/coordinate-workstream.yml, spec-kit/workflows/drive-agent.yml, spec-kit/workflows/hourly-github-implementation.yml, spec-kit/workflows/research-plan.yml, spec-kit/workflows/research-task.yml, spec-kit/workflows/systemic-investigation.yml, spec-kit/workflows/formal/Table.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [ ] T026 id = "T026"
    order = 25
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A run that ended without its delivery goes to a new run at once. Role: repair. Agent: open-standard. Proves: W6-002. Full text: [records/units/T026.md](records/units/T026.md)."
    acceptance = "```console\n$ just check-invariants W6-002\n$ just test-file scripts/tests/test_systemic_investigation.py\n```"

### Unit 27: T027
Paths: spec-kit/extensions/mathematical-research/scripts/check_contracts.py, spec-kit/workflows/formal/Research.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [ ] T027 id = "T027"
    order = 26
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Work packets made at the same time share one bound. Role: repair. Agent: open-standard. Proves: W4-004. Full text: [records/units/T027.md](records/units/T027.md)."
    acceptance = "```console\n$ python3 spec-kit/extensions/mathematical-research/scripts/check_contracts.py\n```"

### Unit 28: T028
Paths: spec-kit/workflows/invariants/Cases/W7_014.lean, spec-kit/workflows/formal/Author.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [ ] T028 id = "T028"
    order = 27
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "No option of a gate is a rejection by accident. Role: repair. Agent: open-standard. Proves: W7-014. Full text: [records/units/T028.md](records/units/T028.md)."
    acceptance = "```console\n$ just check-invariants W7-014\n```"

### Unit 29: T029
Paths: spec-kit/workflows/invariants/Invariants/W6_085.lean, spec-kit/workflows/formal/Occurrence.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [ ] T029 id = "T029"
    order = 28
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The comparison of a time spent with its limit is right for decimal numbers. Role: repair. Agent: open-standard. Proves: W6-085. Full text: [records/units/T029.md](records/units/T029.md)."
    acceptance = "```console\n$ just check-invariants W6-085\n$ just test-file scripts/tests/test_operation_contract.py\n```"

### Unit 30: T030
Paths: spec-kit/workflows/invariants/Invariants/W4_110.lean, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [ ] T030 id = "T030"
    order = 29
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The name of a scope has only characters that are safe in a path. Role: proof. Agent: open-standard. Proves: W4-110. Full text: [records/units/T030.md](records/units/T030.md)."
    acceptance = "```console\n$ just check-invariants W4-110\n```"

### Unit 31: T031
Paths: spec-kit/workflows/invariants/Invariants/W5_020.lean, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [ ] T031 id = "T031"
    order = 30
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A cycle gets the finding that it stalled exactly when nothing changed. Role: proof. Agent: open-standard. Proves: W5-020. Full text: [records/units/T031.md](records/units/T031.md)."
    acceptance = "```console\n$ just check-invariants W5-020\n```"

### Unit 32: T032
Paths: spec-kit/workflows/invariants/Invariants/W7_063.lean, specs/051-workflow-invariants/tasks.md
Budget: 2h

- [ ] T032 id = "T032"
    order = 31
    prerequisites = []
    requirements = ["R1"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Outside a run a commit is accepted only below the workflow definitions, or as declared trivial. Role: proof. Agent: open-standard. Proves: W7-063. Full text: [records/units/T032.md](records/units/T032.md)."
    acceptance = "```console\n$ just check-invariants W7-063\n```"
<!-- itree-task-document:v1:end -->
