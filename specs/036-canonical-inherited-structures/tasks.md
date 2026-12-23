# Tasks for [Evaluate canonical inherited structures before freezing shared Lean interfaces](https://github.com/dzackgarza/ai/issues/88)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/canonical-inherited-structures.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read the papers/source and reproduce the pinned product-instance/constructor behavior and relevant lean-categories history; write the diagnosis guidance and a real-assignment selection plan."
    acceptance = "The report cites exact pinned declarations/limits, records the product-instance/control checks and actual historical evidence, and selects a real development with dependent consumers and fixed definitions/hypotheses for comparison."
### Unit 2: T002
Paths: docs/research/canonical-inherited-structures.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-003", "FR-004", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Compare current workflow against targeted inherited-structure guidance on the real assignment with a complete theorem and consumer integration, including an intentionally different-structure control and proof-work mismatch case."
    acceptance = "The original complete theorem(s)/consumers verify under the restricted-axiom kernel with independent mathematical review; the report records intended definitional coherence where required, correct handling of genuine differences, and actual outcomes/costs rather than error counts alone."
### Unit 3: T003
Paths: opencode/skills/lean4/skills/lean4/lean4.md, opencode/skills/lean4/skills/lean4/**, opencode/skills/mathematics/research/**, justfile
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Implement the smallest evidence-supported guidance/diagnostic change (or objective focused recipe only if justified), or record no change; preserve frozen targets and native acceptance."
    acceptance = "The report states the decision; any change modifies existing owners only, passes focused Lean/workflow checks, and adds no hierarchy generator/general linter/scheduler/hook/role."
<!-- itree-task-document:v1:end -->
