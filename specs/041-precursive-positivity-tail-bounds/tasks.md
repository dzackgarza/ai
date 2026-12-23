# Tasks for [Evaluate effective singularity-analysis tail bounds for P-recursive positivity proofs](https://github.com/dzackgarza/ai/issues/93)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/precursive-positivity-tail-bounds.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read the sources/implementation and record the exact applicability conditions, unsafe modes and calibration computations/witnesses; select a real hard assignment whose target is genuinely all-index positivity/bound."
    acceptance = "The report cites pinned source behavior, records formal-vs-analytic and operator-regularity witnesses, the remainder/known_analytic/removable-singularity precautions, and defines the exact recurrence/operator/initial data/target for a real assignment."
### Unit 2: T002
Paths: docs/research/precursive-positivity-tail-bounds.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-004", "FR-005", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Execute the exact prefix+proved-tail route on the real assignment and compare with the current workflow on the same fixed statement, verifying the analytic bridge and native proof where required."
    acceptance = "The report proves all indices (or valid negation) with exact finite prefix, proved uniform tail, justified analytic/operator hypotheses and independently reviewed native proof where required; it reports full cost/outcomes and records failures without claiming completion from eventual positivity or runtime alone."
### Unit 3: T003
Paths: opencode/skills/mathematics/research/references/computation.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Implement only the simplest warranted conditional guidance/recipe/dependency change, or record the finding; run focused checks."
    acceptance = "The report states the decision; any change modifies existing guidance/tool owners only, passes focused checks and adds no stage/scheduler/plugin/hook/oracle."
<!-- itree-task-document:v1:end -->
