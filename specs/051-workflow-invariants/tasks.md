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

- [ ] T005 id = "T005"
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

- [ ] T006 id = "T006"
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

- [ ] T007 id = "T007"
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

- [ ] T009 id = "T009"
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

- [ ] T010 id = "T010"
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

- [ ] T011 id = "T011"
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

- [ ] T012 id = "T012"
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

- [ ] T013 id = "T013"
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

- [ ] T014 id = "T014"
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

- [ ] T015 id = "T015"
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
<!-- itree-task-document:v1:end -->
