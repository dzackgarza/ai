<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks for Formally specify and verify all Spec Kit workflows (dzackgarza/ai#158)

- **Feature:** `051-workflow-invariants`
- **Workflow:** `owner-sdd`

## Milestone v1.1: The first units of each kind land without a decision by the worker
- **Deliverable:** a proof, an extraction, a repair, a check of the environment and a review of one source file, each done from its record alone.
- **Inspect:** `run just check-invariants on main; the list names the proofs, and the review table names each function of Decide.lean`
- **Acceptance:** `just check-invariants`
- **Budget:** 155h

### U01 (T001) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Invariants/W5_032a.lean, specs/051-workflow-invariants/tasks.md
- [x] T001 The plan has at most one decision for each key. Role: proof. Agent: open-standard. Proves: W5-032a. Full text: [records/units/T001.md](records/units/T001.md).
  - Acceptance: ```console
$ just check-invariants W5-032a
```

### U02 (T002) — 3h [open-high]
Paths: spec-kit/workflows/invariants/Invariants/W5_032b.lean, specs/051-workflow-invariants/tasks.md
- [x] T002 Each decision of the plan comes from one need, and at most one acts for each repository. Role: proof. Agent: open-high. Proves: W5-032b. Full text: [records/units/T002.md](records/units/T002.md).
  - Acceptance: ```console
$ just check-invariants W5-032b
```

### U03 (T003) — 4h [open-high]
Paths: spec-kit/workflows/invariants/Invariants/W5_032c.lean, specs/051-workflow-invariants/tasks.md
- [x] T003 Each observed lane of an observed repository has a decision. Role: proof. Agent: open-high. Proves: W5-032c. Full text: [records/units/T003.md](records/units/T003.md).
  - Acceptance: ```console
$ just check-invariants W5-032c
```

### U04 (T004) — 3h [open-high]
Paths: spec-kit/workflows/invariants/Invariants/W1_084a.lean, specs/051-workflow-invariants/tasks.md
- [x] T004 Unfinished tasks always include a ready task. Role: proof. Agent: open-high. Proves: W1-084a. Full text: [records/units/T004.md](records/units/T004.md).
  - Acceptance: ```console
$ just check-invariants W1-084a
```

### U05 (T005) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W6_087a.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T005 The clock of the cleanup refuses an output of date that is not a time. Role: check of the environment. Agent: open-standard. Proves: W6-087a. Full text: [records/units/T005.md](records/units/T005.md).
  - Acceptance: ```console
$ just check-invariants W6-087a
```

### U06 (T006) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W6_079.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T006 A command that cannot be split does not stop the cleanup of all sessions. Role: repair. Agent: open-standard. Proves: W6-079. Full text: [records/units/T006.md](records/units/T006.md). *(after: T005)*
  - Acceptance: ```console
$ just check-invariants W6-079
```

### U07 (T007) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W5_054a.lean, spec-kit/workflows/formal/Returns.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T007 The check for a changed assignment is a pure function. Role: extraction. Agent: open-standard. Proves: W5-054a. Full text: [records/units/T007.md](records/units/T007.md). *(after: T006)*
  - Acceptance: ```console
$ just check-invariants W5-054a
```

### U08 (T008) — 4h [open-high]
Paths: specs/051-workflow-invariants/reviews/decide.tsv, specs/051-workflow-invariants/tasks.md
- [x] T008 Find the missing invariants of the planner. Role: review. Agent: open-high. Proves: review of Decide.lean. Full text: [records/units/T008.md](records/units/T008.md).
  - Acceptance: ```console
$ just check-review decide
```

### U09 (T009) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W6_060.lean, spec-kit/workflows/formal/Investigation.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T009 Another issue whose number starts with the same digits is not the recorded incident. Role: repair. Agent: open-standard. Proves: W6-060. Full text: [records/units/T009.md](records/units/T009.md).
  - Acceptance: ```console
$ just check-invariants W6-060
$ just test-file scripts/tests/test_systemic_investigation.py
```

### U10 (T010) — 2h [open-standard]
Paths: scripts/tests/test_new_observation_ends_the_assessment.py, spec-kit/workflows/formal/Investigation.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T010 A new observation sets the assessment of the old one aside. Role: repair. Agent: open-standard. Proves: W6-066. Full text: [records/units/T010.md](records/units/T010.md). *(after: T009)*
  - Acceptance: ```console
$ just test-file scripts/tests/test_new_observation_ends_the_assessment.py
$ just test-file scripts/tests/test_systemic_investigation.py
```

### U11 (T011) — 2h [open-high]
Paths: spec-kit/workflows/invariants/Cases/W6_003.lean, spec-kit/workflows/formal/Definitions/SystemicInvestigation.lean, spec-kit/workflows/systemic-investigation.yml, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T011 A choice that differs from the records returns to the investigation and starts no repair. Role: repair. Agent: open-high. Proves: W6-003, W6-061. Full text: [records/units/T011.md](records/units/T011.md).
  - Acceptance: ```console
$ just check-invariants W6-003
$ just test-file scripts/tests/test_systemic_investigation.py
```

### U12 (T012) — 2h [open-high]
Paths: spec-kit/workflows/invariants/Cases/W3_057.lean, spec-kit/workflows/formal/Proof.lean, scripts/tests/fixtures/reduction/lean-toolchain, scripts/tests/fixtures/reduction/Fix/Sol.lean, scripts/tests/test_lean_reduction.py, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T012 A decomposition whose child is the statement itself is refused. Role: repair. Agent: open-high. Proves: W3-057. Full text: [records/units/T012.md](records/units/T012.md).
  - Acceptance: ```console
$ just check-invariants W3-057
$ just test-file scripts/tests/test_lean_reduction.py
```

### U13 (T013) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W4_105.lean, spec-kit/workflows/formal/Receiving.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T013 A concept design that is not a candidate starts no definition. Role: repair. Agent: open-standard. Proves: W4-105. Full text: [records/units/T013.md](records/units/T013.md).
  - Acceptance: ```console
$ just check-invariants W4-105
```

### U14 (T014) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W6_077.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T014 The time of a watcher is not the time of the attempt. Role: repair. Agent: open-standard. Proves: W6-077. Full text: [records/units/T014.md](records/units/T014.md). *(after: T006)*
  - Acceptance: ```console
$ just check-invariants W6-077
$ just test-file scripts/tests/test_openmath_cycle_reap.py
```

### U15 (T015) — 2h [open-standard]
Paths: scripts/tests/test_unread_runs_are_no_progress.py, spec-kit/workflows/formal/Monitor.lean, spec-kit/workflows/formal/Program.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T015 A project whose runs could not be read does not count as progress. Role: repair. Agent: open-standard. Proves: W5-007. Full text: [records/units/T015.md](records/units/T015.md).
  - Acceptance: ```console
$ just test-file scripts/tests/test_unread_runs_are_no_progress.py
$ just test-file scripts/tests/test_cycle_accounting.py
```

### U16 (T016) — 2h [open-standard]
Paths: scripts/tests/test_home_trash_module.py, scripts/home-clean, specs/051-workflow-invariants/tasks.md
- [x] T016 The cleaner of the home directory finds the module of the trash command. Role: repair. Agent: open-standard. Proves: W6-132. Full text: [records/units/T016.md](records/units/T016.md).
  - Acceptance: ```console
$ just test-file scripts/tests/test_home_trash_module.py
```

### U17 (T017) — 3h [open-high]
Paths: spec-kit/workflows/invariants/Cases/W4_037.lean, spec-kit/workflows/formal/Research.lean, spec-kit/workflows/formal/Extensions/Campaign.lean, spec-kit/extensions/mathematical-research/scripts/check_contracts.py, spec-kit/extensions/mathematical-research/workflows/campaign.yml, .specify/extensions/mathematical-research/workflows/campaign.yml, .specify/workflows/mr-campaign/workflow.yml, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T017 A campaign closes only on deliverables that an examination read. Role: repair. Agent: open-high. Proves: W4-037, W4-038. Full text: [records/units/T017.md](records/units/T017.md).
  - Acceptance: ```console
$ just check-invariants W4-037
$ python3 spec-kit/extensions/mathematical-research/scripts/check_contracts.py
```

### U18 (T018) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W4_073.lean, spec-kit/workflows/formal/Receiving.lean, spec-kit/workflows/formal/Extensions/Exposition.lean, spec-kit/extensions/mathematical-research/workflows/exposition.yml, .specify/extensions/mathematical-research/workflows/exposition.yml, .specify/workflows/mr-exposition/workflow.yml, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T018 The number of units in the plan of an exposition is checked while the author can correct it. Role: repair. Agent: open-standard. Proves: W4-073. Full text: [records/units/T018.md](records/units/T018.md). *(after: T013)*
  - Acceptance: ```console
$ just check-invariants W4-073
```

### U19 (T019) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W6_078.lean, spec-kit/workflows/formal/Contract.lean, spec-kit/workflows/formal/Reap.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T019 An assigned path means the same in the contract and in the cleanup of sessions. Role: repair. Agent: open-standard. Proves: W6-078, W6-157. Full text: [records/units/T019.md](records/units/T019.md). *(after: T014)*
  - Acceptance: ```console
$ just check-invariants W6-078
$ just test-file scripts/tests/test_operation_contract.py
$ just test-file scripts/tests/test_repository_issue_cycle_reap.py
$ just test-file scripts/tests/test_openmath_cycle_reap.py
```

### U20 (T020) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W6_024.lean, scripts/tests/test_coordinate_checks.py, spec-kit/workflows/formal/Coordinate.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T020 The refusal of a design run that is complete names an action that is still possible. Role: repair. Agent: open-standard. Proves: W6-024. Full text: [records/units/T020.md](records/units/T020.md).
  - Acceptance: ```console
$ just check-invariants W6-024
$ just test-file scripts/tests/test_coordinate_checks.py
```

### U21 (T021) — 2h [open-standard]
Paths: scripts/tests/test_disk_repair.py, spec-kit/workflows/formal/Disk.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T021 Emptying the trash of a repair run names what it could not remove. Role: repair. Agent: open-standard. Proves: W6-123. Full text: [records/units/T021.md](records/units/T021.md).
  - Acceptance: ```console
$ just test-file scripts/tests/test_disk_repair.py
```

### U22 (T022) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W6_076.lean, spec-kit/workflows/formal/Occurrence.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T022 A worker whose session ended without a result does not hold its operation. Role: repair. Agent: open-standard. Proves: W6-076. Full text: [records/units/T022.md](records/units/T022.md).
  - Acceptance: ```console
$ just check-invariants W6-076
$ just test-file scripts/tests/test_operation_contract.py
$ just test-file scripts/tests/test_repository_issue_cycle_reap.py
```

### U23 (T023) — 2h [open-standard]
Paths: scripts/tests/test_production_sync.py, scripts/production-sync, specs/051-workflow-invariants/tasks.md
- [x] T023 A failed build of the workflow program runs again at the next synchronisation. Role: repair. Agent: open-standard. Proves: W7-045. Full text: [records/units/T023.md](records/units/T023.md).
  - Acceptance: ```console
$ just test-file scripts/tests/test_production_sync.py
```

### U24 (T024) — 2h [open-standard]
Paths: scripts/tests/test_check_workflow_release.py, scripts/check_workflow_release.py, specs/051-workflow-invariants/tasks.md
- [x] T024 A commit with a workflow file changed by hand is refused. Role: repair. Agent: open-standard. Proves: W7-036a. Full text: [records/units/T024.md](records/units/T024.md).
  - Acceptance: ```console
$ just test-file scripts/tests/test_check_workflow_release.py
$ python3 scripts/check_workflow_release.py
```

### U25 (T025) — 2h [open-standard]
Paths: scripts/tests/test_production_sync.py, scripts/production-sync, specs/051-workflow-invariants/tasks.md
- [x] T025 A host with another engine than the pinned one says so at each synchronisation. Role: repair. Agent: open-standard. Proves: W7-046a. Full text: [records/units/T025.md](records/units/T025.md).
  - Acceptance: ```console
$ just test-file scripts/tests/test_production_sync.py
```

### U26 (T026) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W6_002.lean, spec-kit/workflows/formal/Definitions/CoordinateWorkstream.lean, spec-kit/workflows/formal/Definitions/DriveAgent.lean, spec-kit/workflows/formal/Definitions/HourlyGithubImplementation.lean, spec-kit/workflows/formal/Definitions/ResearchPlan.lean, spec-kit/workflows/formal/Definitions/ResearchTask.lean, spec-kit/workflows/formal/Definitions/SystemicInvestigation.lean, spec-kit/workflows/coordinate-workstream.yml, spec-kit/workflows/drive-agent.yml, spec-kit/workflows/hourly-github-implementation.yml, spec-kit/workflows/research-plan.yml, spec-kit/workflows/research-task.yml, spec-kit/workflows/systemic-investigation.yml, spec-kit/workflows/formal/Table.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T026 A run that ended without its delivery goes to a new run at once. Role: repair. Agent: open-standard. Proves: W6-002. Full text: [records/units/T026.md](records/units/T026.md).
  - Acceptance: ```console
$ just check-invariants W6-002
$ just test-file scripts/tests/test_systemic_investigation.py
```

### U27 (T027) — 2h [open-standard]
Paths: spec-kit/extensions/mathematical-research/scripts/check_contracts.py, spec-kit/workflows/formal/Research.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T027 Work packets made at the same time share one bound. Role: repair. Agent: open-standard. Proves: W4-004. Full text: [records/units/T027.md](records/units/T027.md).
  - Acceptance: ```console
$ python3 spec-kit/extensions/mathematical-research/scripts/check_contracts.py
```

### U28 (T028) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Cases/W7_014.lean, spec-kit/workflows/formal/Author.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T028 No option of a gate is a rejection by accident. Role: repair. Agent: open-standard. Proves: W7-014. Full text: [records/units/T028.md](records/units/T028.md).
  - Acceptance: ```console
$ just check-invariants W7-014
```

### U29 (T029) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Invariants/W6_085.lean, spec-kit/workflows/formal/Occurrence.lean, spec-kit/workflows/formal/manifest.json, specs/051-workflow-invariants/tasks.md
- [x] T029 The comparison of a time spent with its limit is right for decimal numbers. Role: repair. Agent: open-standard. Proves: W6-085. Full text: [records/units/T029.md](records/units/T029.md).
  - Acceptance: ```console
$ just check-invariants W6-085
$ just test-file scripts/tests/test_operation_contract.py
```

### U30 (T030) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Invariants/W4_110.lean, specs/051-workflow-invariants/tasks.md
- [x] T030 The name of a scope has only characters that are safe in a path. Role: proof. Agent: open-standard. Proves: W4-110. Full text: [records/units/T030.md](records/units/T030.md).
  - Acceptance: ```console
$ just check-invariants W4-110
```

### U31 (T031) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Invariants/W5_020.lean, specs/051-workflow-invariants/tasks.md
- [x] T031 A cycle gets the finding that it stalled exactly when nothing changed. Role: proof. Agent: open-standard. Proves: W5-020. Full text: [records/units/T031.md](records/units/T031.md).
  - Acceptance: ```console
$ just check-invariants W5-020
```

### U32 (T032) — 2h [open-standard]
Paths: spec-kit/workflows/invariants/Invariants/W7_063.lean, specs/051-workflow-invariants/tasks.md
- [x] T032 Outside a run a commit is accepted only below the workflow definitions, or as declared trivial. Role: proof. Agent: open-standard. Proves: W7-063. Full text: [records/units/T032.md](records/units/T032.md).
  - Acceptance: ```console
$ just check-invariants W7-063
```

### U33 (T033) — 3h [open-high]
Paths: specs/051-workflow-invariants/reviews/register.tsv, specs/051-workflow-invariants/tasks.md
- [x] T033 Find the missing invariants of the register of requests, reviews and assignments. Role: review. Agent: open-high. Proves: review of Register.lean. Full text: [records/units/T033.md](records/units/T033.md).
  - Acceptance: ```console
$ just check-review register unnamed
```

### U34 (T034) — 3h [open-high]
Paths: specs/051-workflow-invariants/reviews/contribution.tsv, specs/051-workflow-invariants/tasks.md
- [x] T034 Find the missing invariants of the gate that accepts a contribution. Role: review. Agent: open-high. Proves: review of Contribution.lean. Full text: [records/units/T034.md](records/units/T034.md).
  - Acceptance: ```console
$ just check-review contribution unnamed
```

### U35 (T035) — 3h [open-high]
Paths: specs/051-workflow-invariants/reviews/observe.tsv, specs/051-workflow-invariants/tasks.md
- [x] T035 Find the missing invariants of the steps that check an agent's claim against the repository. Role: review. Agent: open-high. Proves: review of Observe.lean. Full text: [records/units/T035.md](records/units/T035.md).
  - Acceptance: ```console
$ just check-review observe unnamed
```

### U36 (T036) — 3h [open-high]
Paths: specs/051-workflow-invariants/reviews/unitlife.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T036 Find the missing invariants of the states of one unit in a run. Role: review. Agent: open-high. Proves: review of UnitLife.lean. Full text: [records/units/T036.md](records/units/T036.md).
  - Acceptance: ```console
$ just check-review unitlife unnamed
```

### U37 (T037) — 3h [open-high]
Paths: specs/051-workflow-invariants/reviews/stage-pathOf.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T037 Find the missing invariants of the choice of a unit and its budget. Role: review. Agent: open-high. Proves: review of Stage.lean, from pathOf to assignBudget. Full text: [records/units/T037.md](records/units/T037.md).
  - Acceptance: ```console
$ just check-review stage unnamed pathOf assignBudget
```

### U38 (T038) — 3h [open-high]
Paths: specs/051-workflow-invariants/reviews/stage-capCheck.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T038 Find the missing invariants of the binding, the steps and the commit of a unit. Role: review. Agent: open-high. Proves: review of Stage.lean, from capCheck to commitRecord. Full text: [records/units/T038.md](records/units/T038.md).
  - Acceptance: ```console
$ just check-review stage unnamed capCheck commitRecord
```

### U39 (T039) — 3h [open-high]
Paths: specs/051-workflow-invariants/reviews/stage-landedResult.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T039 Find the missing invariants of the landing and the publication of a unit. Role: review. Agent: open-high. Proves: review of Stage.lean, from landedResult to publishedPlanning. Full text: [records/units/T039.md](records/units/T039.md).
  - Acceptance: ```console
$ just check-review stage unnamed landedResult publishedPlanning
```

### U40 (T040) — 3h [open-high]
Paths: specs/051-workflow-invariants/reviews/owners.tsv, specs/051-workflow-invariants/tasks.md
- [x] T040 Find the missing invariants of the table of open runs on the remote. Role: review. Agent: open-high. Proves: review of Owners.lean. Full text: [records/units/T040.md](records/units/T040.md).
  - Acceptance: ```console
$ just check-review owners unnamed
```

### U41 (T041) — 3h [open-high]
Paths: specs/051-workflow-invariants/reviews/speckitstart.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T041 Find the missing invariants of the start and the recovery of a run. Role: review. Agent: open-high. Proves: review of SpeckitStart.lean. Full text: [records/units/T041.md](records/units/T041.md).
  - Acceptance: ```console
$ just check-review speckitstart unnamed
```

### U42 (T042) — 3h [open-high]
Paths: specs/051-workflow-invariants/reviews/speckitlanes.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T042 Find the missing invariants of the published list of lanes. Role: review. Agent: open-high. Proves: review of SpeckitLanes.lean. Full text: [records/units/T042.md](records/units/T042.md).
  - Acceptance: ```console
$ just check-review speckitlanes unnamed
```

### U43 (T043) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/speckitorder.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T043 Find the missing invariants of the order of the units and the reasons for a refusal. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of SpeckitOrder.lean. Full text: [records/units/T043.md](records/units/T043.md).
  - Acceptance: ```console
$ just check-review speckitorder unnamed
```

### U44 (T044) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/speckitbase.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T044 Find the missing invariants of the common reads of a run. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of SpeckitBase.lean. Full text: [records/units/T044.md](records/units/T044.md).
  - Acceptance: ```console
$ just check-review speckitbase unnamed
```

### U45 (T045) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/researchreview.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T045 Find the missing invariants of the reviews of research work. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of ResearchReview.lean. Full text: [records/units/T045.md](records/units/T045.md).
  - Acceptance: ```console
$ just check-review researchreview unnamed
```

### U46 (T046) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/research.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T046 Find the missing invariants of the research tasks and their premises. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Research.lean. Full text: [records/units/T046.md](records/units/T046.md).
  - Acceptance: ```console
$ just check-review research unnamed
```

### U47 (T047) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/proof.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T047 Find the missing invariants of the checks of a formal proof. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Proof.lean. Full text: [records/units/T047.md](records/units/T047.md).
  - Acceptance: ```console
$ just check-review proof unnamed
```

### U48 (T048) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/tasks.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T048 Find the missing invariants of the reading of a task list. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Tasks.lean. Full text: [records/units/T048.md](records/units/T048.md).
  - Acceptance: ```console
$ just check-review tasks unnamed
```

### U49 (T049) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/contract.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T049 Find the missing invariants of the schemas of the records. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Contract.lean. Full text: [records/units/T049.md](records/units/T049.md).
  - Acceptance: ```console
$ just check-review contract unnamed
```

### U50 (T050) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/returns.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T050 Find the missing invariants of the results that a worker returns. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Returns.lean. Full text: [records/units/T050.md](records/units/T050.md).
  - Acceptance: ```console
$ just check-review returns unnamed
```

### U51 (T051) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/driver.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T051 Find the missing invariants of the cycle of the orchestrator. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Driver.lean. Full text: [records/units/T051.md](records/units/T051.md).
  - Acceptance: ```console
$ just check-review driver unnamed
```

### U52 (T052) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/orchestrator.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T052 Find the missing invariants of the choice of chats for work. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Orchestrator.lean. Full text: [records/units/T052.md](records/units/T052.md).
  - Acceptance: ```console
$ just check-review orchestrator unnamed
```

### U53 (T053) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/collect.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T053 Find the missing invariants of the observations that a cycle collects. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Collect.lean. Full text: [records/units/T053.md](records/units/T053.md).
  - Acceptance: ```console
$ just check-review collect unnamed
```

### U54 (T054) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/dispatch.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T054 Find the missing invariants of the messages to a chat and their proof of delivery. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Dispatch.lean. Full text: [records/units/T054.md](records/units/T054.md).
  - Acceptance: ```console
$ just check-review dispatch unnamed
```

### U55 (T055) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/reap.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T055 Find the missing invariants of the removal of old sessions and workspaces. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Reap.lean. Full text: [records/units/T055.md](records/units/T055.md).
  - Acceptance: ```console
$ just check-review reap unnamed
```

### U56 (T056) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/coordinate.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T056 Find the missing invariants of the workflow that coordinates several repositories. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Coordinate.lean. Full text: [records/units/T056.md](records/units/T056.md).
  - Acceptance: ```console
$ just check-review coordinate unnamed
```

### U57 (T057) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/hourly.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T057 Find the missing invariants of the hourly cycle of a repository's issues. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Hourly.lean. Full text: [records/units/T057.md](records/units/T057.md).
  - Acceptance: ```console
$ just check-review hourly unnamed
```

### U58 (T058) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/install.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T058 Find the missing invariants of the installation of the programs on a machine. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Install.lean. Full text: [records/units/T058.md](records/units/T058.md).
  - Acceptance: ```console
$ just check-review install unnamed
```

### U59 (T059) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/disk.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T059 Find the missing invariants of the limits of disk space. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Disk.lean. Full text: [records/units/T059.md](records/units/T059.md).
  - Acceptance: ```console
$ just check-review disk unnamed
```

### U60 (T060) — 3h [frontier]
Paths: specs/051-workflow-invariants/reviews/generate.tsv, specs/051-workflow-invariants/tasks.md
- [ ] T060 Find the missing invariants of the generator of the workflow definitions and proofs. Role: review. Agent: frontier. Deferred: no worker takes it, because the laws become theorems about every workflow of a typed step language, and this list of single invariants ends with it. Proves: review of Generate.lean. Full text: [records/units/T060.md](records/units/T060.md).
  - Acceptance: ```console
$ just check-review generate unnamed
```
