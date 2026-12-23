# Tasks for [Evaluate trajectory-conditioned retry allocation within a fixed proof assignment](https://github.com/dzackgarza/ai/issues/81)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/trajectory-conditioned-retry-allocation.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read the v4 paper and upstream estimator/replay code, inspect current native failure artifacts on real runs, and write baseline notes distinguishing repeated samples, informative attempts and route obstructions."
    acceptance = "The notes cite pinned source/replay details and actual current failure patterns; they define the fixed-target/split comparison and confirm existing attempt limits/native acceptance remain authoritative."
### Unit 2: T002
Paths: docs/research/trajectory-conditioned-retry-allocation.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-003", "FR-004", "FR-005", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Run matched trials of the current native method, simple diagnosis-driven retry and conditionally the fitted model on real difficult assignments, recording exact P/Not P acceptance and total resources including failures."
    acceptance = "Each trial uses fixed theorem/dependencies/tools/budget and a theorem-family calibration/evaluation split; the report gives independently accepted original P/Not P and mathematical reasons for changed actions, with no credit for cheaper unresolved or gate-compliant outcomes."
### Unit 3: T003
Paths: spec-kit/workflows/research-task.yml, opencode/skills/mathematics/research/research.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Implement the simplest evidence-supported change in existing gates/skills, or record no change; run focused checks if changed."
    acceptance = "The report states the decision; any change stays within existing owners, preserves attempt limits/native acceptance and adds no scheduler/role/ledger/hook."
<!-- itree-task-document:v1:end -->
