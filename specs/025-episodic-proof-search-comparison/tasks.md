# Tasks for [Execute the episodic proof-search comparison with a supported arm-binding interface](https://github.com/dzackgarza/ai/issues/53)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/episodic-proof-search.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "FR-004", "SC-002", "SC-003"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read the cited sections/artifacts and the follow-up comments, record the basic mechanism and review the native statement/proof interfaces to specify and exercise a concrete supported two-arm comparison interface with separate candidate accounting and Comparator checks."
    acceptance = "The research notes cite the paper sections/artifacts accurately; the experiment uses two isolated equally budgeted arms bound to the same accepted statement export and toolchain, neither sees the other's solution before recording, and each accepted candidate has an actual Comparator check while intermediate checks stay outside authoritative imports."
### Unit 2: T002
Paths: docs/episodic-proof-search.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-005", "FR-006", "SC-001"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Select targets with the existing programme allocator and run both arms on the real assignments, recording per-arm outcomes, costs including failures, and transferred arguments or lemmas; run the conditional population comparison only if its condition holds."
    acceptance = "Every target has accepted P, accepted Not P or unsettled for each arm with Comparator logs, fixed identical producer-approved P/dependencies/budget, a report of actual resources/failures and transferred mathematics, and no scratch artifact in a solution module, dependency export or main commit."
### Unit 3: T003
Paths: docs/episodic-proof-search.md, spec-kit/workflows/research-task.yml
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-007", "FR-008", "SC-004"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Write the report with reading notes, targets, per-arm results and no verdict; state the adoption question on #53 and implement the simplest evidence-supported change only on the owner's adoption decision."
    acceptance = "The report links a summary on #53 and no adoption is recorded by default; if the owner adopts, the minimal change lands in the named existing gate/skill and `just pin-research-blobs` passes."
<!-- itree-task-document:v1:end -->
