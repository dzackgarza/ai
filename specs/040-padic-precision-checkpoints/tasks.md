# Tasks for [Evaluate correlation-preserving p-adic computation checkpoints and precision certificates](https://github.com/dzackgarza/ai/issues/92)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/padic-precision-checkpoints.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "FR-005", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read sources and inspect installed Sage; reproduce correlated-value/pickle/joint-conversion examples and the shared-input Somos alias/singular-control behavior, writing the guidance design and real-obligation selection."
    acceptance = "The report pins sources/version, records actual Sage behavior and the shared-versus-independent uncertainty sets, specifies checkpoint replay/export and enclosure direction, and selects a real local-arithmetic obligation with a fixed statement."
### Unit 2: T002
Paths: docs/research/padic-precision-checkpoints.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-004", "FR-005", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Evaluate checkpoint/replay and precision-preserving computation on the real obligation with matched resources, certifying the finite local-arithmetic conclusion and native/independent verification where required."
    acceptance = "The report establishes the original local arithmetic result with exact congruence/precision certificates, compares time/precision and final certification against current approach, handles singular/non-full-rank controls, and does not count a toy round trip or numerical agreement as completion."
### Unit 3: T003
Paths: opencode/skills/mathematics/computation/sagemath/sagemath.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Implement the simplest warranted guidance/recipe addition, or record the finding; run focused checks."
    acceptance = "The report states the decision; any change stays in existing computation/Sage owners, passes focused checks and adds no scheduler/serialization platform/stage/hook."
<!-- itree-task-document:v1:end -->
