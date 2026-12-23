# Tasks for [Evaluate proof-logged projected enumeration for exact finite mathematical classifications](https://github.com/dzackgarza/ai/issues/65)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/proof-logged-projected-enumeration.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read the cited paper/implementation and reproduce small projected-enumeration proofs plus the preserved-bit strengthening and blocker-deletion invalid controls; write the invariant and correspondence requirements."
    acceptance = "The report records pinned checker/source versions, actual small proof outcomes, the a+b=1 auxiliary-multiplicity control, and exact conditions for strengthening/blocker deletion; the mathematical encoding-to-object correspondence is stated for a candidate real assignment."
### Unit 2: T002
Paths: docs/research/proof-logged-projected-enumeration.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-004", "FR-005", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "On a real outstanding finite classification/counting assignment, run the projected-enumeration route and compare with the current method on the same fixed statement/domain, checking the actual complete-enumeration conclusion and Lean/encoder link."
    acceptance = "The entire original classification/count is established or the report records the unresolved outcome; every asserted object is valid, coverage is exhaustive, duplicates are absent, the checked conclusion and encoder implication are verified in the native Lean workflow where required, with independent review."
### Unit 3: T003
Paths: opencode/skills/mathematics/research/references/computation.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Implement the minimal warranted integration in existing computation/solver guidance or a focused recipe, run focused checks, and record the report."
    acceptance = "The report states the decision; any change stays in existing owners and focused checks pass with no new scheduler/role/ledger/stage."
<!-- itree-task-document:v1:end -->
