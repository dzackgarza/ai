# Tasks for [Evaluate error-tolerant modular reconstruction of exact rational certificate data](https://github.com/dzackgarza/ai/issues/91)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/modular-rational-reconstruction.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read the primary sources and inspect available CAS/Hecke/Nemo behavior; reproduce Example 5.12 and injected-bad-prime/error-tolerant controls, recording exact reconstruction/verification and normalization/retry caveats."
    acceptance = "The report cites pinned APIs/semantics, records the equal-leading-monoid/different-ideal control and a tolerant reconstruction test, states the weighted retry condition and ambient-ring normalization requirements, and selects a real coefficient-swell obligation."
### Unit 2: T002
Paths: docs/research/modular-rational-reconstruction.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-004", "FR-005", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Compare ordinary versus tolerant modular extraction on the real obligation with the original fixed statement, verifying the full characteristic-zero result/certificate and total cost."
    acceptance = "The report establishes or records the exact original result with independent mathematical examination and machine checking where required, verifies the full residual/inclusions/GB/normalization conditions, documents cost including reconstruction/checking and treats failed candidates correctly."
### Unit 3: T003
Paths: opencode/skills/mathematics/research/references/computation.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Implement only the smallest warranted addition to existing computation guidance/tool interop, or record no change; run focused checks."
    acceptance = "The report states the decision; any change stays in existing owners, passes focused checks and adds no mandatory stage/scheduler/hook/duplicated CRT library."
<!-- itree-task-document:v1:end -->
