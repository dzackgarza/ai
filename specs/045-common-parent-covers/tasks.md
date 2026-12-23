# Tasks for [Evaluate common-parent covers for complete pairwise mathematical exclusion](https://github.com/dzackgarza/ai/issues/97)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/common-parent-covers.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read McKay/source and reproduce the graph-atlas n=3..6 plus P3 positive control; write the generic pair-coverage lemma, parent-fiber requirements and select a real fixed uniqueness/classification assignment with a mathematically justified parent relation."
    acceptance = "The report cites pinned sources, reproduces the exact table/collision behavior including the n=3 positive control, states the pair-coverage proof and limitations (hash candidates, restricted-class scope), and specifies a real assignment with original definitions and comparison obligation."
### Unit 2: T002
Paths: docs/research/common-parent-covers.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-003", "FR-004", "FR-005", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Implement/prove the actual common-parent cover and run complete independently verifiable parent batches on the real assignment, comparing with a global exact join and controls under comparable compute."
    acceptance = "The report verifies complete exclusion/uniqueness or a valid counterexample for every relevant pair/parent with the original definitions, cross-shard and class-boundary controls behave correctly, generic/task-specific coverage is formalized in Lean where feasible, and cost is compared with global join."
### Unit 3: T003
Paths: opencode/skills/mathematics/research/references/computation.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Add only the smallest warranted conditional guidance/recipe if the real assignment supports benefit; otherwise record no change."
    acceptance = "The report states the decision; any change stays in existing owners/tools, passes focused checks and adds no scheduler/stage/hook/bespoke tool."
<!-- itree-task-document:v1:end -->
