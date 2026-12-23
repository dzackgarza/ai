# Tasks for [Evaluate adaptive constraint and PSD-direction generation for global exact certificates](https://github.com/dzackgarza/ai/issues/61)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/adaptive-global-certificates.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "SC-002"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read the cited paper/implementation and inspect the exact certificate criterion, global domain evaluation, exactification and trust behavior; write the notes and select a real hard assignment with a justified PSD/certificate model."
    acceptance = "The report cites pinned source behavior, distinguishes float discovery from exact evidence, records the upstream trust-axiom limitation, and defines fixed target/model/budget and an independently checkable certificate-criterion implication."
### Unit 2: T002
Paths: docs/research/adaptive-global-certificates.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-003", "FR-004", "SC-001"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Run the real comparison of direct SDP versus constraint-only, direction-only and joint adaptation where appropriate, independently verifying exact certificates and auditing target-to-certificate coverage and native acceptance."
    acceptance = "The same original target/model/resources are used; the report records whether the exact original P or negation is established with valid certificate implication and independent checking, total resources and bottlenecks, and treats insufficient bounds/numerical exhaustion correctly."
### Unit 3: T003
Paths: opencode/skills/mathematics/research/references/computation.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Adopt only the simplest warranted integration in existing research skill/tooling and run focused checks; otherwise record the finding."
    acceptance = "The report states the decision; any adoption uses existing owners and focused checks, preserves native trust policy and adds no new scheduler/role/stage/ledger."
<!-- itree-task-document:v1:end -->
