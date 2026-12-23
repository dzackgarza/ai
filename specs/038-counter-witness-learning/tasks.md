# Tasks for [Evaluate counter-witness learning for quantified mathematical searches](https://github.com/dzackgarza/ai/issues/90)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/counter-witness-learning.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read cited sources/solver code and reproduce a tractable instance; write the exact-encoding and semantic-clause requirements, small exhaustive control and certificate-reconstruction plan."
    acceptance = "The report records pinned source behavior, the 14-vertex/Kochen\u2013Specker limits, reproduces a small instance with exact agreement to brute force, and specifies learned-clause semantic validity and master-UNSAT coverage obligations."
### Unit 2: T002
Paths: docs/research/counter-witness-learning.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-003", "FR-004", "FR-005", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Compare exact enumerate-and-filter with counter-witness incremental search on a real hard mathematical assignment, reconstructing and checking the original theorem/classification certificate and native proof."
    acceptance = "The same target/domain/sources/budget are used; the report establishes the complete original result or records unresolved outcome, verifies every learned clause/cube coverage and master certificate, satisfies native proof/Comparator requirements with independent review, and reports total resources including failures."
### Unit 3: T003
Paths: opencode/skills/mathematics/research/references/computation.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Implement only the simplest warranted computation guidance/example/recipe, or record the finding; run focused checks."
    acceptance = "The report states the decision; any change is in existing owners with focused checks and no new ledger/orchestrator/role/hook/mandatory decomposition."
<!-- itree-task-document:v1:end -->
