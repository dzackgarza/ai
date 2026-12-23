# Tasks for [Evaluate blind candidate-only Lean statement read-back before source-aware fidelity review](https://github.com/dzackgarza/ai/issues/55)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/blind-statement-readback.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read the upstream prompt/dispatch and cited calibration cases, define the narrow candidate-only input packet and leakage measurement, and specify the comparison on real statement assignments."
    acceptance = "The notes accurately record upstream mechanism and limitations with pinned sources; the candidate packet extracts the frozen proposition and needed definitions, strips intent comments, records host access limits/leakage, and the comparison targets real source-based statements."
### Unit 2: T002
Paths: docs/research/blind-statement-readback.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-004", "FR-005", "SC-002", "SC-003"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Run the paired review comparison on real statements and dependent formalizations, including the calibration cases; independently verify source fidelity and record outcome changes, costs and whether intended mathematics is proved."
    acceptance = "Each case records source-first alone and with read-back, the literal interpretation, source comparison, actual corrections/errors and cost; acceptance of resulting statements uses the existing producer/proof separation and kernel/Comparator checks, not agreement counts."
### Unit 3: T003
Paths: spec-kit/workflows/research-plan.yml, spec-kit/workflows/review.yml
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-006", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Adopt the smallest supported review/Lean-tool adaptation only if the comparison shows useful information; otherwise record keeping the current mechanism."
    acceptance = "The report states the measured finding and decision; if adopted, the change lives in the existing review instructions/tooling and relevant focused checks pass; if not, the current review mechanism is unchanged."
<!-- itree-task-document:v1:end -->
