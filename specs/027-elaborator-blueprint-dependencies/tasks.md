# Tasks for [Evaluate elaborator-derived blueprint dependencies for source-proof formalization](https://github.com/dzackgarza/ai/issues/57)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/elaborator-blueprint-dependencies.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read pinned sources/schemas and replay a real blueprint; compare projected graph, boundary edges and full semantic dependencies, including the audit's definition-mediated example and explicit dependency encoding for unfinished nodes."
    acceptance = "The report records pinned source versions, actual extraction results, the definition-mediated projection test, how proposed edges are separated from verified dependencies, and whether extraction without a second graph is feasible on the delivered blueprint."
### Unit 2: T002
Paths: docs/research/elaborator-blueprint-dependencies.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-003", "FR-004", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "On a real multi-theorem source formalization with fixed approved targets, compare current workflow versus dependency-informed context/readiness and repair-impact use under comparable resources, including independent fidelity review and native Comparator checks."
    acceptance = "The comparison uses the same fixed producer-approved statements/definitions/ordering, measures circular or premature lemma use, correct definition repair, complete intended theorems and actual resources/human interventions, and verifies exact targets with native Comparator and statement fidelity."
### Unit 3: T003
Paths: opencode/skills/lean4/skills/lean4/lean4.md, opencode/skills/lean4/skills/lean4/**, opencode/skills/mathematics/research/**, spec-kit/workflows/research-task.yml, spec-kit/workflows/research-plan.yml, justfile
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Implement the simplest evidence-supported integration in existing workflow/Lean tooling if warranted; otherwise record the substantive finding. Preserve allocator, reduction and acceptance authority."
    acceptance = "The report states the decision; if adopted, only existing owner paths change, the focused replay/checks pass and no new scheduler/decomposition/ledger/hook is added."
<!-- itree-task-document:v1:end -->
