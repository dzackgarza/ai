# Tasks for [workflow-controlled implementation feedback](https://github.com/dzackgarza/ai/issues/102)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: specs/025-workflow-controlled-feedback/research.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-014","SC-008"]
    evidence = {"pending":"research.md with the observed cases and the baseline"}
    goals = []
    description = "Corroborate the analysis of the original implementation session of 13 December in #102 (the 26 direct invocations and the execution evidence of 2026-12-13) with the actual work, artifacts and outcomes of Chat On Steroids feature 012. Add the comparable cases of #99 and #101. Record each observed failure or inefficiency with its locator. Record the baseline measurement and the cases against which T007 evaluates effectiveness. Distinguish measured outcomes from hypotheses. Write the observations themselves in research.md. Reconstruct the count and exclusions, case selection and correction, event 6463 and its prepared comparison from #101, deployment and caller availability in #99, and the different working-tree and committed inputs of AI-102-CANDIDATE-IDENTITY-01. Treat issue comments as sources. Record the allowed and observed side effects of each attempt."
    acceptance = "research.md lists each motivating case with its transcript locator, its artifact evidence and its outcome. It states the baseline and names the evaluation cases of T007. Each locator identifies the non-content archive position, including separate positions for failure and retry. Keep private text, raw logs, credentials and account identifiers out of the study. It contains no remediation without an observed case. For #101 event 6463 and its comparison and for the separate #99 outcomes the study gives the observations and their locators. It distinguishes elapsed duration, unit and clock from exit, assertion and caller outcomes. Each failing run and retry has its own locator, exact selector and case actually run, or an explicit evidence gap. In the Git case it identifies the working-tree bytes (`good`) and the staged and committed bytes (`bad`), and explains why hook success and tree equality left the committed candidate unchecked. Compare the exact case, executable assertions, inputs and allowed side effects fixed before coding for the real task with what the workflow ran and the effects it produced. Include signed-in operations and retries. Mark any missing evidence explicitly."

### Unit 2: T002
Paths: specs/025-workflow-controlled-feedback/research.md, specs/025-workflow-controlled-feedback/plan.md, specs/025-workflow-controlled-feedback/spec.md, specs/025-workflow-controlled-feedback/tasks.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001","dzackgarza/ai#119:T002"]
    requirements = ["FR-002","FR-005","FR-008","FR-011","FR-013"]
    evidence = {"pending":"recorded design decision on #102 and in plan.md"}
    goals = []
    description = "Decide the entry condition that shows the fixed acceptance in force before the first implementation edit. Decide what prevents direct invocation under the actual implementation role, using the isolation mechanism selected by T002 of feature 024 and the role separation of #120. Decide the binding of each acceptance result to the exact candidate content, with an existing Git or QC mechanism (finding AI-102-CANDIDATE-IDENTITY-01). Decide the reuse and the invalidation of evidence. List the texts that still state the manual focused check. Record the alternatives, the recommendation and each selected mechanism on #102 and in plan.md."
    acceptance = "plan.md names each selected mechanism. #102 links the decision. Each rejected alternative has its reason. The task list has the units and the prerequisites on feature 024 that the selection needs."

### Unit 3: T003
Paths: :(glob)tests/workflow-feedback/**, justfile
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-001","FR-003","FR-012","FR-014","SC-001","SC-002","SC-003","SC-004","SC-005","SC-006","SC-007"]
    evidence = {"pending":"focused red demonstration on a real task"}
    goals = []
    description = "The independent test author fixes the demonstration on a real task of the motivating kind: the entry cases of User Story 1, the four exercises of User Story 2, the three controls of User Story 3, the defect case, preparation failing before any assertion, a provider refusal within the signed-in authorization, and the reuse and invalidation cases. Fix the exact case, executable assertions, inputs and allowed side effects before coding, including signed-in operations. Add the bounded focused recipe for one case in the evaluator checkout."
    acceptance = "Compare the exact case, executable assertions, inputs and allowed side effects fixed before coding for the real task with what the workflow ran and the effects it produced. Include signed-in operations and retries. On the parent revision the demonstration fails its checks: expected, the implementer starts no check and the failing staged candidate is not accepted; observed, a direct invocation runs and the hook passes on working-tree bytes that differ from the staged candidate. The independent preparation case must show that no assertion ran, the regression remains unproved and delivery is blocked. The evaluator distinguishes this outcome from a failed assertion. The independent refusal case compares the unfinished changes and success criterion across the refusal. It requires recoverable work, an incomplete task and an unchanged standard under the existing authorization."

### Unit 4: T004
Paths: :(glob)spec-kit/workflows/**
- [ ] T004 id = "T004"
    order = 3
    prerequisites = ["T003"]
    requirements = ["FR-001","FR-002","FR-003","SC-001"]
    evidence = {"pending":"unchanged entry cases of T003 pass"}
    goals = []
    description = "Implement the entry condition that T002 selected. Before the first implementation edit the workflow shows the independently fixed tests, checks, selectors and evidence rules in effect. A task that leaves its own acceptance setup to the implementer does not enter implementation."
    acceptance = "The evaluator verifies the unchanged entry cases of T003, including the fixed side effects. A preparation failure before any assertion blocks delivery and leaves the regression unproved."

### Unit 5: T005
Paths: :(glob)spec-kit/workflows/**, :(glob)scripts/**, AGENTS.global.md
- [ ] T005 id = "T005"
    order = 4
    prerequisites = ["T004","dzackgarza/ai#119:T004"]
    requirements = ["FR-003","FR-004","FR-005","FR-006","FR-007","FR-009","FR-012","FR-013","SC-002","SC-003","SC-004","SC-005","SC-006"]
    evidence = {"pending":"unchanged exercises of User Story 2 pass"}
    goals = []
    description = "Advancing the bound task produces the planned feedback at each boundary. Implement the prevention of direct invocation that T002 selected. A passing workflow-selected focused check does not deliver a candidate that fails a required assertion. A changed assertion, a narrower trigger or selector and an excluded input do not make the failing candidate pass. Remove the manual focused check from the shared instructions, the runbook and the workflow definitions."
    acceptance = "The unchanged exercises of User Story 2 in the demonstration of T003 pass. The preparation case blocks delivery with the regression unproved when no assertion ran. After a provider refusal the unfinished changes remain recoverable, the task incomplete and its success criterion and authorization unchanged. The evidence of the evaluator shows the commands that the graph and the hooks invoked and their results. No text of the shared instructions, the runbook or the workflow definitions permits a manual check."

### Unit 6: T006
Paths: :(glob)spec-kit/workflows/**, :(glob)scripts/**
- [ ] T006 id = "T006"
    order = 5
    prerequisites = ["T005"]
    requirements = ["FR-008","FR-010","FR-011","SC-005","SC-006","SC-007"]
    evidence = {"pending":"unchanged controls of User Story 3 and the defect and reuse cases pass"}
    goals = []
    description = "Bind each acceptance result to the exact candidate content with the mechanism that T002 selected. Implement the route of an acceptance defect to its authorized owner. Implement the reuse and the invalidation of evidence."
    acceptance = "The three unchanged controls of User Story 3 pass and leave unrelated uncommitted work unchanged. The defect case arrives at its owner and the standard is unchanged. The reuse and invalidation cases pass."

### Unit 7: T007
Paths: specs/025-workflow-controlled-feedback/research.md, :(glob)records/timing/**
- [ ] T007 id = "T007"
    order = 6
    prerequisites = ["T006","dzackgarza/ai#119:T005"]
    requirements = ["FR-012","FR-014","SC-001","SC-002","SC-003","SC-004","SC-005","SC-006","SC-007","SC-008"]
    evidence = {"pending":"complete demonstration through the existing workflow and the effectiveness record on #102"}
    goals = []
    description = "The independent evaluator runs the unchanged demonstration through the existing workflow on a real task of the motivating kind. Evaluate effectiveness against the motivating cases of T001 and comparable actual work, and record the measured outcomes on #102. Append the observed comparison to research.md without replacing the baseline. Compare the fixed T003 preparation failure with the recording timeout and the subsequent assertion result. Check the signed-in refusal against the fixed T003 case and compare it with the baseline. Compare the exact selectors and actual cases at failure and after correction with a locator per run. Record any missing observation explicitly."
    acceptance = "#102 records the run identities, the result of each exercise and the comparison with the baseline of T001. Each box of the section Evidence for resolution of #102 has its evidence link. The pinned research.md retains T001 and gives the new observations, time sources and comparison for each case. The #102 record links to it and separately states the original and later elapsed durations with units, process exits, assertion results and caller-visible outcomes. The comparison identifies the failed preparation step, shows that no assertion ran and delivery stayed blocked, and distinguishes the unproved regression from a failed assertion. Compare the exact case, executable assertions, inputs and allowed side effects fixed before coding for the real task with what the workflow ran and the effects it produced. Include signed-in operations and retries. It identifies the refused operation and demonstrates that the incomplete work survives with its original success criterion and authorization intact."
<!-- itree-task-document:v1:end -->
