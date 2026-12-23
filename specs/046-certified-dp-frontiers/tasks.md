# Tasks for [Evaluate certified dynamic-programming frontiers and backward support propagation](https://github.com/dzackgarza/ai/issues/106)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/certified-dp-frontiers.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read sources/implementation and reproduce the support-versus-optimum distinction, invalid coverage/merge/cross-term controls and pinned checker requirements; write the state/frontier method and select a real assignment with coupled transitions."
    acceptance = "The report cites pinned source/checker versions, records the dominance/prefix/cross-term negative controls, states the sufficient-state and backward-support proof obligations, and defines a real assignment with original finite/infinite target and state predicate."
### Unit 2: T002
Paths: docs/research/certified-dp-frontiers.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-004", "FR-005", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Run direct recurrence induction, existing exact solvers and proof-logged DP on the same real fixed assignment, checking the frontier proof and backward support against original objects and comparing outcomes/costs."
    acceptance = "The report establishes the complete original theorem/exhaustive result with independent review and kernel/Comparator verification where required, proves original-object correspondence, records whether backward implications materially reduce subsequent work, includes adversarial negative controls, and reports actual state growth/search/replay costs/failures."
### Unit 3: T003
Paths: opencode/skills/mathematics/research/references/computation.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Implement only the simplest warranted guidance/recipe integration, or record the finding; run focused checks."
    acceptance = "The report states the decision; any change stays in existing owners, passes focused checks and adds no persistent role/scheduler/ledger/compulsory decomposition."
<!-- itree-task-document:v1:end -->
