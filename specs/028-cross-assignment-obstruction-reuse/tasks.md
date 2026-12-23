# Tasks for [Evaluate scoped reuse of evidence-backed mathematical obstructions across assignments](https://github.com/dzackgarza/ai/issues/58)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/cross-assignment-obstruction-reuse.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Inspect upstream KB/Ansatz and current agent-memory scope/query semantics; write the bounded recall design and calibration cases (matching counterexample, altered hypotheses, failed tactic, informal lead)."
    acceptance = "The notes cite pinned implementations and record exact claim/domain/hypotheses/provenance fields; calibration cases distinguish valid exclusion from non-transferable recall and treat failed tactics/timeouts separately."
### Unit 2: T002
Paths: docs/research/cross-assignment-obstruction-reuse.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-004", "FR-005", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Compare native scout/diagnosis with scoped recall on genuinely related assignments including the two required cases, with fixed targets/resources and held-out answer exclusion."
    acceptance = "Each trial has the same fixed target/binding/allowed sources/budget; the report records whether recall changed the argument, avoided a disproved claim or recovered a technique, with independent verification of original P or Not P and total costs including failures."
### Unit 3: T003
Paths: opencode/skills/mathematics/research/research.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "If evidence supports recall, implement the minimal change in existing research prompts/skill and agent-memory integration; otherwise record the substantive finding without adding machinery."
    acceptance = "The report states the decision; any change is confined to existing owners, passes relevant focused checks and adds no second memory store, hook, ledger or scheduler."
<!-- itree-task-document:v1:end -->
