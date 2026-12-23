# Tasks for [Incorporate source-faithful contracts and restricted proof integration into native workflows](https://github.com/dzackgarza/ai/issues/72)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/humanlean-source-faithful-contracts.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-007", "SC-003"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Inspect HumanLean artifacts/paper and existing native workflow/Lean/extension boundaries; write the source-faithful contract, instruction mapping and adversarial fixture plan."
    acceptance = "The report pins revisions/licenses, maps A\u2013F instructions to existing skill/workflow owners and lists each required adversarial mutation and companion specimen without creating a parallel workflow or ledger; the contract view preserves the complete original obligation and separates realization/source-proof/definition tasks."
### Unit 2: T002
Paths: scripts/lean_actions.py, spec-kit/workflows/research-plan.yml, spec-kit/workflows/research-task.yml, spec-kit/workflows/review-policies/registry.json, opencode/skills/mathematics/research/research.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-003", "FR-004", "FR-005", "FR-006", "SC-001", "SC-003"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Implement the native statement/definition fidelity and proof immutability/write-scope/trusted-integration changes, source-proof review binding and minimal skill instructions; add executable positive/negative fixtures."
    acceptance = "Every adversarial mutation (weakened hypothesis/conclusion, altered imported definition, hidden assumption/typeclass, custom axiom via helper, unapproved definition, incomplete construction, substitute source proof, checker modification) is rejected while valid reuse/generalization and sound realization proofs are accepted; focused parser/review/Lean checks pass and existing immutable runs remain intact."
### Unit 3: T003
Paths: docs/research/humanlean-source-faithful-contracts.md
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-008", "SC-002"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Demonstrate the changed workflow on the companion mathematical specimens and compare with the existing workflow under matched original obligations/pins/resources; record mathematical outcomes, correspondence, duplicates, assumptions and costs."
    acceptance = "The report records actual native proof/refutation/correspondence results for the fixed eligible population, demonstrates accepted valid work and rejected invalid work through the real boundary, completes the genuine mathematical specimens where claimed, and keeps unresolved obligations at their owner without lowering the denominator."
<!-- itree-task-document:v1:end -->
