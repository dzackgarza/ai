# Tasks for [Validate source-first proof discovery on real mathematical assignments](https://github.com/dzackgarza/ai/issues/51)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/source-first-proof-discovery-validation.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "FR-007", "SC-001", "SC-002"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground the inspection in traceable previously observed concrete failures and establish a real baseline on real assignments. Inspect the real statement assignment and select a proof assignment that reached the obstruction path; write the corrected evidence report with exact source/context and `scout.md`/`attempts.md` locators, actual mathematical outcomes and resource evidence."
    acceptance = "The report records original transcript analysis, concrete observed-failure grounding and a real baseline; it names a real statement run with its existing source context, definitions and source/library locators and a real proof run that actually reached `diagnose-attempt`/`new_obstruction`, records whether pertinent mathematics was found and used or adapted and whether the route changed, and does not cite a nonexistent statement `attempts.md` or a first-candidate proof run as obstruction evidence."
### Unit 2: T002
Paths: opencode/skills/mathematics/research/research.md, spec-kit/workflows/research-task.yml, spec-kit/workflows/research-plan.yml
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-004", "FR-005", "FR-006", "FR-007", "SC-003"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "When the inspection warrants a change, make only the smallest change to the existing mathematics skill and/or research gates, then run `just pin-research-blobs` and the focused research-task parser check; when it does not, record the no-change finding with evidence. Evaluate effectiveness against the real baseline and compare the motivating actual assignment, distinguishing measured outcomes from hypotheses. Record the final outcome on #51."
    acceptance = "Either the no-change decision is stated with the observed baseline/effectiveness evidence, or the changed skill/workflow owner contains the minimal correction and the focused checks pass without changing P or native acceptance; any separate new method is named as its own work unit rather than silently added."
<!-- itree-task-document:v1:end -->
