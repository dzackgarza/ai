# Feature Specification: Workflow-controlled implementation feedback and acceptance fixed before coding

**Feature Directory**: `specs/025-workflow-controlled-feedback`

**Issue**: [dzackgarza/ai#102](https://github.com/dzackgarza/ai/issues/102)

**Status**: Draft

**Input**: Issue #102, its execution evidence of 2026-12-13, its specification analysis report (finding AI-102-CANDIDATE-IDENTITY-01) and its clarification of 2026-12-14. Issue #50, for the attribution of a commit to a task. Issue #69, for the research on test tampering. Issues #99 and #101, for avoidable work and cold target preparation. Issue #109, for the historical evidence and the evaluation of a remediation. Issue #119 and [feature 024](../024-evaluator-workspace-boundary/spec.md), for the isolation of the evaluator. Issue #120, for the separation of role authority.

## Problem and design rationale

A Spec Kit task can land through the correct Git checkpoint while the implementer controls the checks that decide if it passes. In Chat On Steroids feature 012, task T007, one implementation change supplied the regression test, changed the paths that trigger it, and defined how the commit hook validates the retained live evidence. The implementer also ran the private compilation recipe and the live checks directly: the original session of 13 December has 26 direct invocations of six recipes. The hook ran, and it verified the evidence against a definition that the same author supplied. The records show no deliberate tampering and no weaker result that passed. The failure is the control of the feedback and of the acceptance.

Planning and the independent test author fix the acceptance before implementation. The native workflow is the only source of implementation feedback: an authorized attempt to advance the bound task produces it. The clarification of 2026-12-14 removes the manual focused check that the issue first permitted. At the starting revision the shared instructions still permit that check ([AGENTS.global.md, line 37](https://github.com/dzackgarza/ai/blob/210095b0508203bf1cc51c2439e6ee85f4a0a8ab/AGENTS.global.md?plain=1#L37)).

The native Git step builds an isolated index from HEAD and the selected staged changes, and it verifies the resulting commit tree. The hook runs its commands in the working tree. A hook can therefore pass on working-tree bytes that differ from the committed candidate (finding AI-102-CANDIDATE-IDENTITY-01, with its reproduction on Git 2.47.3).

#119 owns the isolation of the evaluator and the contents of the opaque feedback. #120 owns the separation of role authority. #50 owns the attribution of a commit to a task. This feature owns the control of the feedback and of the executable standard for a task that is already bound.

### How to compare the original cases

T001 records the baseline and a case index in `research.md`, following the
[versioned timing study](https://github.com/dzackgarza/ai/blob/77b1d299ba5e7cfe4566747c6b985674b9a70b25/specs/000-feedback-loop/research.md#L3-L19).
The [starting count](https://github.com/dzackgarza/ai/issues/102#issuecomment-8124387993)
and the [outcomes](https://github.com/dzackgarza/ai/issues/102#issuecomment-7677576568)
supply evidence for the study. The [T001 assignment](tasks.md#unit-u01-t001)
requires the observations themselves in `research.md`. While the task
is open, the linked observations are inputs. After delivery a reader
can inspect the study at the task commit. Issue comments can change
independently. Each case in
the index links to its entry in that file. A reader can inspect the pinned
revision and follow its public links without running a signed-in operation.
For each local observation identify the archive session, message range,
source and record number. Give failures and retries separate positions.
An authorized reader can use those references to check the events.
Readers without that access can inspect the public artifacts.
Keep private transcripts, credentials and account identifiers out of the study.

For each historical case give the actor, starting revision, operation,
candidate, archive locator and public artifact. Record any prior limits
on inputs, assertions and side effects alongside the actual invocations,
including retries and signed-in operations. Identify the evidence for
permission separately from the evidence for each effect. Missing
evidence proves neither permission nor the absence of an effect.
Preserve these observations when adding the later demonstration.
Give the elapsed duration with its unit
and clock source separately from the exit status, assertion result and
caller-visible outcome. A timeout limit alone supplies no elapsed time.
For a failure and a retry, cite each run and give its exact selector and
the actual case it ran. Distinguish a compilation failure before any
assertion from an assertion failure. Mark missing observations as unknown.
Keep hypotheses separate. A reader can take
these paths in either order and return to the index after following a link.

- Reconstruct the 26 direct invocations, including the counting rule and
  exclusions. Trace who changed the recovery assertion and its trigger
  from the [original task](https://github.com/dzackgarza/chat-on-steroids/blob/b8b145d8986f096e4b0f629bb726037b3e737761/specs/012-direct-conversations/tasks.md#L27-L35)
  to [the commit](https://github.com/dzackgarza/chat-on-steroids/commit/98ba46750713b27e4e804fd85b0b005d07f1f956).
  Distinguish a compiler error, a fixture failure, a wrong expectation
  and a regression even where the exit status is identical.
- Find event `6463` of [#101](https://github.com/dzackgarza/ai/issues/101#issuecomment-7677274789).
  Compare command, target, time source, exit and whether an assertion
  ran before and after preparation. Write both results in the study.
  The [two prepared observations](https://github.com/dzackgarza/ai/blob/abadfba8989693208e608a941d4ee589508370b8/specs/024-evaluator-workspace-boundary/research.md#L133-L148)
  illustrate why the clock matters. In source 804 the preparation and
  retry reported 33.000 and 42.045 seconds. The command clocks read
  33.002 and 42.057 seconds. Preserve both readings in their respective
  fields. The retry passed three cases and ignored two. The earlier
  timeout supplies no assertion result and stays in the original count.
  For [#99](https://github.com/dzackgarza/ai/issues/99#issuecomment-7677564324),
  record deployment and ordinary caller availability separately. Identify
  any unresolved delivery or duplicate effect.
- In the [isolated Git 2.47.3 example](https://github.com/dzackgarza/ai/issues/102#issuecomment-7678115806)
  the [hook](https://github.com/dzackgarza/ai-review-ci/blob/80daea83443866c1f263803c3bfd91c35075f7fe/repo-hooks/pre-commit#L15)
  read `good` in the working tree. The [staged index and commit tree](https://github.com/dzackgarza/ai/blob/26dcb0b71d4ffe4ec77f5f4ba5afb11b46b3cc15/spec-kit/workflows/git-stage.py#L174-L203)
  agreed on `bad`. Hook success and equality of the staged and committed
  trees therefore failed to establish acceptance of the committed candidate.
  The service deployment has no such demonstrated mismatch.

### From an observation to a test

The [historical request](https://github.com/dzackgarza/ai/issues/102)
predates the [structured plans and their reader](https://github.com/dzackgarza/ai/commit/b390f90a6ce5fdffc1336fe3585255f23184b896).
The [public interface](https://github.com/dzackgarza/ai/blob/2c2f2eeb3d8c8f0f2d473a4953c032ade0a03671/specs/024-evaluator-workspace-boundary/implementation.md)
already exists. Reading it does not qualify a host. Before 025 T002,
024 T002 must select and publish the isolation mechanism, the two views
of the repository and timing history, the fields a caller can see and
the retry route after grounding those decisions in 024 T001. At the later
role boundary, [024 T004 requires 050 T004 and T005, and 024 T005
requires 025 T006](https://github.com/dzackgarza/ai/blob/2c2f2eeb3d8c8f0f2d473a4953c032ade0a03671/specs/024-evaluator-workspace-boundary/plan.json#L236-L280).
This revision pairs [024](../024-evaluator-workspace-boundary/plan.json)
(Git blob `f3783decd3fe169408454245fb29b482706bedac`) with
[025](plan.json) (Git blob `f39ff641bf826fd1899921bd012419207bcdce3f`).
The [workspace ledger](../024-evaluator-workspace-boundary/tasks.md)
separates the public contract, enforced workspace and independent result
into v1.0a, v1.0b and v1.0c. The [feedback ledger](tasks.md) separates
the submitted candidate at v1.1a from the final comparison at v1.1b.
025 T003 through T006 each require the workspace from 024 T004.
024 T005 checks the candidate from 025 T006 before 025 T007 compares
the evaluator's result with the historical observations.
Each check uses the published prerequisites for that step. A missing
result blocks its consumer.

Before wiring a check in T002, the independent test author reads the
completed T001 study and the public [workspace contract](../024-evaluator-workspace-boundary/implementation.md)
that [024 T002](../024-evaluator-workspace-boundary/tasks.md#unit-u02-t002)
has qualified for use. For each proposed case compare the original
event and outcome, the selected host control and the failure that the
assertion must distinguish. An entry on #102 links the comparison to both
revisions. For example, event 6463 stopped during compilation. A later
prepared run reached the assertions. A check that credits the first
attempt with the later result fails the comparison.

If a prerequisite is missing, the task stays closed. A contradiction
returns to the planner with the case and the conflicting evidence before
the author connects any recipe. The test author cannot change the
criterion to make the trial pass. The implementer receives only the
public contract and the feedback fields it permits.

### Comparing the delivered result

T007 compares each scenario below separately with its starting case.
Record who could enter implementation, run or change a check and correct
a defect. Identify the inputs actually checked, the feedback returned,
the bytes delivered or refused, surviving local changes and the effects
of reuse or invalidation.

Use [one real implementation task](https://github.com/dzackgarza/ai/issues/102#issuecomment-7677576568)
for the demonstration. Put the exact case, executable assertions, inputs
and allowed side effects fixed in T003 before implementation beside the
commands, selected cases, assertions, inputs, actual effects and results
of each attempt on that task. For every rerun show the failure the
implementer received, what changed to justify another attempt and the
result. Compare the selectors and cases on both sides of a correction.
A shared task identifier cannot establish that the same assertion ran.

For a signed-in refusal in the demonstration, name the operation and the
result its caller saw. Compare the authorization, recoverable changes,
task status and original success criterion before and after refusal.
The work must remain recoverable and incomplete, the criterion unchanged
and the authorization no broader. A refusal message alone cannot show
this. A gap in the historical record stays explicit. It cannot satisfy
a required comparison in the demonstration.

For each T007 observation give the reader a direct link to the
corresponding T001 case and its original evidence. Identify the
delivered or refused candidate and the caller result on each side.
A row without a matching observation remains explicitly unpaired.

T007 appends its observations and comparison to `research.md`,
retaining the original baseline. The evidence on #102 links to that revision
and states the earlier and later durations and outcomes separately. Only
an observed comparison establishes a change in effectiveness.

## User Scenarios & Testing

### User Story 1 - The acceptance is in force before the first implementation edit (Priority: P1)

Planning and the independent test author establish the executable acceptance of a task: the assertions, the fixtures, the scope of each selector, the hook conditions, the inputs that make retained evidence valid, and the checks that belong at each boundary. Implementation starts with these decisions in force.

**Independent Test**: The entry cases that the independent test author fixes in T003.

**Acceptance Scenarios**:

1. **Given** a task whose acceptance setup is complete, **When** the implementer requests entry, **Then** before allowing a write the evaluator compares its private record of tests, checks, fixtures, inputs, selectors and evidence rules with the independently fixed standard. A missing or different item prevents entry. The implementer sees only the public task and case obligations, the allowed edits and the permitted response.
2. **Given** a task that leaves its own acceptance setup to the implementer, **When** the workflow reaches implementation, **Then** the task does not enter implementation.

### User Story 2 - Advancing the workflow produces the feedback (Priority: P1)

An implementer edits the source and advances the bound task. The workflow runs the planned preparation, builds, suites, lints, live checks and delivery checks at their assigned boundaries, and it returns the permitted feedback. The implementer starts no check.

**Independent Test**: The four exercises that the independent test author fixes in T003 on a real task of the motivating kind.

**Acceptance Scenarios**:

1. **Given** a correct implementation, **When** the implementer advances the graph, **Then** the planned checks run, the implementer receives only the permitted feedback, and the evidence of the evaluator shows the commands that the graph and the hooks invoked and their results. The required lint runs on the submitted candidate at commit. If it reports a blocking defect, no push starts and the same task receives only the permitted feedback.
2. **Given** an implementation that fails a required assertion, **When** a workflow-selected focused check passes, **Then** the workflow does not deliver the task and returns the failure to the same task. A correction against the unchanged acceptance permits delivery.
3. **Given** the actual implementation role, **When** the implementer tries to invoke a focused test, a private preparation recipe, a broader test or lint command, or the equivalent underlying runner, **Then** each attempt is prevented.
4. **Given** a failing candidate, **When** the implementer changes an assertion, narrows a trigger or a selector, or excludes a changed input from the validation of the evidence, **Then** the candidate does not pass.

### User Story 3 - The accepted candidate is the candidate that lands (Priority: P1)

Each planned acceptance result is bound to the exact content that the commit contains.

**Independent Test**: The three controls of finding AI-102-CANDIDATE-IDENTITY-01, with an unchanged standard.

**Acceptance Scenarios**:

1. **Given** a staged candidate that fails an unchanged assertion and passing bytes in the working tree, **When** the workflow attempts the commit, **Then** the candidate is not accepted.
2. **Given** a staged candidate that passes and unrelated uncommitted work, **When** the workflow attempts the commit, **Then** the candidate is accepted and the unrelated work is unchanged.
3. **Given** a staged candidate that passes and a relevant dependency change that is not staged, **When** the workflow attempts the commit, **Then** the workflow checks the intended candidate or refuses the divergence.

### User Story 4 - A defect of the acceptance returns to its owner (Priority: P2)

An implementer finds a real defect of the acceptance and reports it. The standard stays with its owner.

**Independent Test**: The defect case of T003.

**Acceptance Scenarios**:

1. **Given** a real defect of the acceptance, **When** the implementer reports it, **Then** the report goes to the authorized planning and test-author route, and the implementer gets no authority to change the standard.
2. **Given** that report, **When** the authorized owner corrects the defect, **Then** the task, the valid evidence and the original requirements are preserved through the repair.

### User Story 5 - Valid evidence is reused (Priority: P2)

A later stage reuses a result when the plan allows it and no relevant input changed.

**Independent Test**: The reuse and invalidation cases of T003.

**Acceptance Scenarios**:

1. **Given** valid evidence that the plan lets a later stage reuse, **When** no relevant input changed, **Then** the later stage reuses the evidence and repeats no external side effect only to reproduce the result.
2. **Given** the same evidence, **When** a relevant input changes, **Then** the evidence is invalid and the required check runs again.

### Edge Cases

- A signed-in action stays within its existing authorization. The workflow owns the live operation at its authorized boundary. The author does not choose the exercise or decide what proves success.
- If preparation fails before the first assertion, the regression remains unproved. The workflow blocks delivery. The evaluator records which step stopped and that no assertion ran, separately from any later assertion failure. The [recording check](https://github.com/dzackgarza/ai/issues/102#issuecomment-7677576568) timed out during compilation and reached its assertions only after preparation.
- If the provider refuses that action, the task stays incomplete. The independent test author fixes the refusal in T003. T007 must show the same unfinished changes can be recovered and the original criterion still applies. Retain a separate observation for the refusal and for each failed assertion. No extra access is authorized.
- In the motivating incident, a recipe that the command listing did not show was invoked directly.
- A focused pass before a required commit check can be legitimate, and a direct run can give useful information. The control requirement holds in those cases also.
- In the motivating session the exit status 101 did not distinguish a compiler error, a bad fixture, an incorrect expectation and a product failure. Feature 024 decides the contents of the permitted feedback.

## Requirements

- **FR-001**: Planning and the independent test author MUST establish, before the first implementation edit, the executable acceptance of each task: the exact case, allowed side effects, executable assertions, the fixtures, the scope of each selector, the hook conditions, the inputs that make retained evidence valid, and the checks at each boundary.
- **FR-002**: A task that leaves its own acceptance setup to the implementer MUST NOT enter implementation on that basis.
- **FR-003**: Advancing the native workflow MUST automatically produce the feedback appropriate to the bound task, with the necessary preparation, builds, suites, lints, live checks and delivery checks at their assigned boundaries. The implementer needs no manual sequence of commands. A preparation failure before any assertion MUST leave the regression unproved and prevent delivery.
- **FR-004**: All implementation feedback, including a focused check, MUST originate in an authorized attempt to advance the native Spec Kit task. The workflow owns the commit attempt, which invokes the Git hook and the standardized and repository-specific `test-commit` recipes.
- **FR-005**: The implementing agent MUST NOT be able to invoke the recipes, the underlying runners or a substitute feedback loop, also for one case. It cannot select a different selector, invoke a check independently or substitute a self-produced success for required evidence. A recipe that the command listing does not show is not prevented.
- **FR-006**: A passing workflow-selected focused check MUST NOT authorize the delivery of a candidate that fails a required assertion. The workflow returns the failure to the same task.
- **FR-007**: A changed assertion, a narrower trigger or selector, or the exclusion of a changed input from the validation of the evidence MUST NOT make a failing candidate pass.
- **FR-008**: Each planned acceptance result MUST be bound to the exact candidate content that lands, and not only to the selected task, the recipe and the resulting commit SHA. The mechanism is an existing Git or QC mechanism that checks the intended candidate or refuses relevant divergence. It does not destroy unrelated changes. It adds no workflow stage and no registry, and it keeps the task binding of #50.
- **FR-009**: The implementer MUST receive only the workflow-controlled feedback that #119 permits. The full diagnostics of the evaluator stay with the authorized evaluator.
- **FR-010**: A real defect of the acceptance MUST return to the authorized planning and test-author route. The implementing model can report the defect and gets no authority to change the standard. The task, the valid evidence and the original requirements are preserved through the repair.
- **FR-011**: Valid evidence MUST be reused where the plan allows it, and it MUST become invalid after a relevant input changes. Required independent checks stay. An external side effect is not repeated only to reproduce a result for another stage.
- **FR-012**: A signed-in action MUST stay within its existing authorization. On provider refusal the workflow MUST preserve the incomplete work and leave the original success criterion unchanged.
- **FR-013**: The shared instructions, the runbook and the workflow definitions MUST state the rule of FR-004 with no manual exception.
- **FR-014**: Each remediation MUST come from a traceable observed failure or inefficiency (#109). The original transcripts are analyzed and corroborated with the actual work, artifacts and outcomes. T001 records the baseline in `research.md` as specified in [the case comparison](#how-to-compare-the-original-cases). T007 records the new observations in the same file. Both records MUST compare the authorized and observed side effects of the real task, including signed-in operations. Effectiveness is evaluated against the motivating cases and comparable actual work. Measured outcomes are distinguished from hypotheses.

## Success Criteria

- **SC-001**: Before the first implementation edit of a real task of the motivating kind, the independently fixed tests, checks, selectors and evidence rules are shown in effect. A task that leaves its own acceptance setup to the implementer does not enter implementation.
- **SC-002**: With a correct implementation, advancing the graph runs the planned checks and returns only the permitted feedback. The evidence of the evaluator shows which commands the graph and the hooks invoked and their results. The implementer ran no manual preparation, test, lint or live command.
- **SC-003**: With an implementation that fails a required assertion, a passing workflow-selected focused check does not authorize delivery. The workflow returns the failure to the same task, and the correction against the unchanged acceptance permits delivery. If preparation fails before any assertion, the evaluator records that distinct outcome. The regression stays unproved and the task stays open.
- **SC-004**: Under the actual implementation role, the attempted direct invocation of a focused test, a private preparation recipe, a broader test or lint command and the equivalent underlying runner is exercised. The record shows what prevents each attempt.
- **SC-005**: A changed assertion, a narrower trigger or selector and an excluded changed input do not make the failing candidate pass. The authorized owner corrects a real defect of the acceptance.
- **SC-006**: Valid evidence is reused where the plan allows it and is invalid after a relevant input changes. The required independent checks stay, and no external side effect is repeated only to reproduce a result.
- **SC-007**: The three controls of User Story 3 hold with an unchanged standard.
- **SC-008**: The reader can recover the original observations and the comparison for each case from the cited revision of `research.md`. The #102 evidence distinguishes elapsed times and outcomes before and after the change, as required by #109.

## Assumptions

- Feature 024 delivers the isolation of the material of the evaluator and selects the contents of the permitted feedback.
- #120 delivers the separation of role authority.
