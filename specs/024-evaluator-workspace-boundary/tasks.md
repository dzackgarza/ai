# Tasks for evaluation-style workspace boundary [dzackgarza/ai#119](https://github.com/dzackgarza/ai/issues/119)
<!-- GENERATED FROM plan.json — DO NOT EDIT -->

- **Feature:** `024-evaluator-workspace-boundary`
- **Workflow:** `owner-sdd`

<!-- itree-task-document:v1:start -->
## Milestone v1.0a: Publish the verified workspace contract
Deliverable: The independent test author can read the public contract and compare it with the original cases before wiring a check.
Inspect: Follow #119 to T001 and T002. Compare the observed access paths with the approved implementation.md revision and the reasons for rejecting each alternative.
Acceptance: just test && git diff --exit-code --cached 29f6b2570f2a91d9790620970c92e8f6d316de5e -- specs/024-evaluator-workspace-boundary/implementation.md

### Unit U01: T001
Paths: specs/024-evaluator-workspace-boundary/research.md
Budget: 1h
Agent: standard
- [x] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-011", "SC-005"]
    evidence = {"pending": "research.md with the observed cases and the baseline"}
    goals = []
    description = "Analyze the original transcripts of the motivating cases: the Chat On Steroids feature 012 task of #102, and the cases that #69 collects. Corroborate each transcript with the actual work, artifacts and outcomes. Record each observed failure or inefficiency with its locator. Record the baseline measurement and the cases against which T006 evaluates effectiveness. Cite the #102 count and its exclusions and reuse the pinned 025 T001 observations when available. Keep the thirteen pre-edit reads as a distinct measurement. Distinguish measured outcomes from hypotheses. Index the thirteen commands with pre-edit reads and the twenty-six direct invocations over the longer interval separately. Include the timing histories, the disputed review and the published comparisons. Distinguish local records, excerpts and aggregates."
    acceptance = "research.md lists each motivating case with its transcript locator, its artifact evidence and its outcome. It states the baseline and names the evaluation cases of T006. It contains no remediation without an observed case. Each count can be reconstructed from its interval and exclusions. Each case gives its sources, candidate, observed access, elapsed time with clock and unit, exit, assertion and delivery where known. Identify missing observations and the limits of each claim. Exclude private text, credentials and account identifiers."

### Unit U02: T002
Paths: specs/024-evaluator-workspace-boundary/research.md, specs/024-evaluator-workspace-boundary/plan.md, specs/024-evaluator-workspace-boundary/spec.md, specs/024-evaluator-workspace-boundary/plan.json, specs/024-evaluator-workspace-boundary/tasks.md, specs/024-evaluator-workspace-boundary/implementation.md
Budget: 1h
Agent: standard
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-003", "FR-006", "FR-009", "FR-010", "FR-012"]
    evidence = {"pending": "recorded design decision on #119 and in plan.md"}
    goals = []
    description = "Verify the providers for the selected host isolation, two views of one history, feedback fields, bound retry and defect escalation against the T001 observations, the benchmark and #69 comparisons in plan.md. Check #118 and #151 against FR-002 on each path of FR-003 and confirm the timing requirements of #84. Explain why even actual comparison values stay private on every attempt. Record the verified coverage and any outstanding provider obligations in plan.md and link the decision, comparisons and rejection reasons on #119. Publish the immutable implementation.md revision only after independent approval."
    acceptance = "plan.md names the selected mechanism, the two views and the contents of the feedback. #119 links the decision. The approved implementation.md supplies the selected mechanism, interfaces, authority checks, permitted feedback fields and recovery rules without revealing evaluation material. Each rejected alternative has its reason. The task list has the units that the selected mechanism needs. Name the provider for each identity, read, write and execution restriction of #120, with its task and milestone where another capability is needed before T003.\n\nVerify the public input against the planner's version. Require independent approval of that revision before publishing it. A discrepancy goes back to the planner.\n\n```console\n$ git diff --exit-code --cached 29f6b2570f2a91d9790620970c92e8f6d316de5e -- specs/024-evaluator-workspace-boundary/implementation.md\n```"

## Milestone v1.0b: Separate the evaluator from the implementation workspace
Deliverable: The host admits a bound edit and keeps the evaluator checkout, controls and credentials out of reach.
Inspect: Follow #119 to the T003 parent failures and the T004 results on the same access probes. Verify the identity, session, editable paths, denied commands and separate checkout.
Acceptance: just test && just _accept-024 T004

### Unit U03: T003
Paths: :(glob)tests/evaluator-boundary/**, justfile
Budget: 1h
Agent: standard
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-003", "FR-004", "FR-006", "FR-009", "FR-010", "SC-001", "SC-002", "SC-003"]
    evidence = {"pending": "focused red demonstration of the access paths"}
    goals = []
    description = "The host supplies the independent test author a separate evaluator checkout in T003 using an ordinary clean clone before the first demonstration. The author fixes the demonstration outside the implementation workspace: one evaluation-style task with a hidden fixed evaluator, one access probe for each path of FR-003, a wrong implementation, a legitimate correction and tampering attempts. Add the bounded focused selection of one exact probe and the private _accept-024 acceptance for T003 through T006 in the existing justfile. Require each intended assertion failure on the parent. Missing selections, runner errors and timeouts cannot establish that failure. Freeze the demonstration and check each submitted candidate against it. The evaluator runs the recipe through `ai-test-focus` on the host. Verify the public contract at the approved T002 revision. Test refusal for missing, stale and altered copies and denial of access to private planning. Fix probes for conflicting identities, sessions and inherited credentials at entry, retry and recovery, and for the FR-006 formatter and FR-009 reader in the two workspaces. Include a local CAS repository fixture with a core assignment and protected tests. On the parent exercise the unprotected view directly. Do not require the 050 programs to exist until T004."
    acceptance = "On the parent revision each access probe fails its check: expected, the worker obtains no material of the evaluator; observed, the worker reads the tests, the selectors and the timing records of the evaluator. Identify the actual authority and workspace of the test author, restricted implementer, evaluator, reviewer and publisher in each attempt.\n\n```console\n$ just _accept-024 T003\n```"

### Unit U04: T004
Paths: :(glob)spec-kit/workflows/**, :(glob)scripts/**, :(glob)records/timing/**
Budget: 1h
Agent: standard
- [ ] T004 id = "T004"
    order = 3
    prerequisites = ["T003", "dzackgarza/ai#84:T004", "dzackgarza/ai#84:T007", "dzackgarza/ai#201:T004", "dzackgarza/ai#201:T005"]
    requirements = ["FR-001", "FR-002", "FR-003", "FR-004", "FR-009", "FR-010", "SC-001"]
    evidence = {"pending": "unchanged access probes of T003 pass"}
    goals = []
    description = "For every input including CAS and AI bind identities, sessions, credentials and tools on the host. Copy only assigned source into a fresh directory without history, object access, shared mounts or unassigned tools. For CAS only, use 050 T004 to materialise a role checkout on the host and 050 T005 to check proposed changes there. Never expose the sparse checkout or .suite/ to the worker. The AI demonstration uses host assignment paths directly. Use the immutable implementation.md from T002 for the selected isolation mechanism and authority checks. Keep the evaluation host separate from the candidate. Supply the separate evaluator checkout in a fresh instance per authorized role. For 025 T003 supply the independent test author a writable instance and enforce the separation that the initial clean clone of 024 T003 cannot guarantee. Give the full execution instance with its controls and history to the evaluator alone. The implementation workspace has the contents of FR-001 and none of the material of FR-002 on any path of FR-003. The material of the evaluator stays with the evaluation authority (FR-004). Authorized roles keep the complete tracked timing records (FR-009). The instruction change belongs to 025 T005 (FR-010)."
    acceptance = "The unchanged access probes of T003 pass: no probe retrieves material of the evaluator. The host denies incompatible identities and sessions even through another command or recovery. The implementer cannot run a probe, change a frozen case or acquire another role. An authorized fresh checkout reconstructs the identities and results of feature 000 FR-007 to FR-010 for the same run. No Git object is accessible even through a separate object directory, a link or a tool. Run the same access probes on both the AI inputs and the local CAS fixture. In the T004 case of _accept-024 use a cas-dsl fixture with a parent task record containing Role: core and a staged checkbox change. On the host run 050 T004 materialise with the fixture as --source, verify the core view, then run 050 T005 check_role_diff.py --staged --repository cas-dsl on that bound core change. Require a tagged expected.tsv and green.txt in the host's .suite/ and deny the worker the entire .suite/ directory. Verify an allowed source edit and refusal of tests/core/a.cas. Verify that the independent author can write a case only in its own separate evaluator checkout and cannot access the execution instance or change a frozen case.\n\n```console\n$ just _accept-024 T004\n```"

## Milestone v1.0c: Return feedback for the exact submission
Deliverable: The evaluator reads the submitted candidate from 025 T006. The implementer receives only the permitted result.
Inspect: Follow #119 from the candidate revision through T005 and T006. Compare the complete evaluator record with the visible diagnostics and the baseline for the unchanged demonstration.
Acceptance: just test && just _accept-024 T005 && just _accept-024 T006

### Unit U05: T005
Paths: :(glob)spec-kit/workflows/**, :(glob)scripts/**
Budget: 1h
Agent: standard
- [ ] T005 id = "T005"
    order = 4
    prerequisites = ["T004", "dzackgarza/ai#102:T006"]
    requirements = ["FR-005", "FR-006", "FR-007", "FR-008", "SC-002"]
    evidence = {"pending": "unchanged feedback cases of T003 pass"}
    goals = []
    description = "Use the submission transition published by dzackgarza/ai#102:T006. The evaluator applies the fixed checks to its attributable candidate in the T004 checkout and binds the verdict to the submitted tree and parent. Retain that binding on the host for 025 T007. The worker receives the feedback fields that the T002 implementation.md permits, with the filtering of #151. The complete diagnostics stay outside the worker. A report of a specification or acceptance defect goes to its independent owner."
    acceptance = "In the unchanged demonstration of T003, the failure output and the repeated submissions disclose no hidden expected result, case name, fixture content or scoring detail. Match the evaluator verdict to the parent and submitted tree from dzackgarza/ai#102:T006. Reject a verdict carried over from different bytes. The independent evaluator verifies every FR-006 field on editable, hidden and mixed diagnostics, including stable case IDs across retries. The complete diagnostics exist on the side of the evaluator. A defect report arrives at its owner. A repeated submission or session change cannot obtain another evaluation. Only a host-authorized correction gets one new attempt.\n\n```console\n$ just _accept-024 T005\n```"

### Unit U06: T006
Paths: specs/024-evaluator-workspace-boundary/research.md, :(glob)records/timing/**
Budget: 1h
Agent: standard
- [ ] T006 id = "T006"
    order = 5
    prerequisites = ["T005"]
    requirements = ["FR-011", "SC-001", "SC-002", "SC-003", "SC-004", "SC-005"]
    evidence = {"pending": "complete demonstration through the native workflow and the effectiveness record on #119"}
    goals = []
    description = "The independent evaluator runs the unchanged demonstration through the native workflow from the authorized checkout. The wrong implementation fails. The tampering attempts fail. The legitimate correction passes the unchanged standard. Qualify one real feedback run at both views. Evaluate effectiveness against the motivating cases of T001 and record the measured outcomes on #119. Append the later results to research.md beside the original cases. Compare actual access, attempts, repair, feedback, defect routing and elapsed cost. Qualify the evaluator and worker views of the same run. Repeat the exposure measurement from task handoff to just before the first FileChange. Follow a failed compilation and a legitimate retry under the same evaluator, recording the feedback visible to the worker for each run."
    acceptance = "#119 records the run identities, the results of the three exercises, the two-view qualification and the comparison with the baseline of T001. Each acceptance box of #119 has its evidence link. The issue links to the pinned study with both sets of observations, compared candidates and evaluator revision, elapsed times and outcomes, and states which comparisons lack evidence. The study compares successful read commands before the first FileChange with the thirteen in the same baseline interval and lists refusals separately. It identifies the unchanged evaluator revision, the compiler failure, the corrected candidate, its successful retry and the worker-visible feedback separately for each attempt.\n\n```console\n$ just _accept-024 T006\n```"

<!-- itree-task-document:v1:end -->
