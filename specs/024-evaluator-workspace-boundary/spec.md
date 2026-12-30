# Feature Specification: Evaluation-style workspace boundary for implementation agents

**Feature Directory**: `specs/024-evaluator-workspace-boundary`

**Issue**: [dzackgarza/ai#119](https://github.com/dzackgarza/ai/issues/119)

**Status**: Draft

**Input**: Issue #119, its specification analysis report (finding AI-119-HISTORY-AUTHORITY-01) and its comments of 2026-12-16. Issue #102 and its clarification of 2026-12-14, for the control of the transition, the commit and the hooks. Issue #69, for the research on test tampering. Issue #84 and [feature 000](../000-feedback-loop/spec.md) FR-007 to FR-010, for the timing history. Issue #109, for the historical evidence and the evaluation of a remediation. Issue #151, for the filtering at the `speckit-flow advance` boundary. Issues #118 and #120, for the constrained workspaces and the separation of role authority.

## Problem and design rationale

An implementer that can inspect its tests, tooling, acceptance selectors, hook logic, lint policy or expected answers can adapt to the evaluation and not to the intended product. Read-only access does not prevent this, because visibility is the leak. #102 records a task in which the implementer supplied the regression test, its trigger and the validation of its evidence in the same change.

This feature gives the implementer a workspace that does not contain the material of the evaluator. It gives the evaluator the submitted candidate at the prescribed Spec Kit transition. #102 owns the control path of the transition, the commit and the hooks. This feature owns the information boundary. #120 owns the separation of role authority.

Feature 000 requires tracked timing history with native test and step identities (FR-007 to FR-010). Those records carry the selectors of the evaluator. A full checkout with that history is therefore not the view of the implementer. This feature specifies two views of one repository and of one history. It adds no second history system and it removes no timing evidence (finding AI-119-HISTORY-AUTHORITY-01).

The first consumer is the core of cas-dsl. The constitution of cas-dsl requires this boundary before the first preparation or check of its first core task (comment of 2026-12-16 on #119).

[The study](research.md#reading-the-index) records the observations,
counting rules and limits of T001. [T006](research.md#comparison-to-make-in-t006)
repeats the measurements after the change. Preserve those requirements
and the evidence links on [#119](https://github.com/dzackgarza/ai/issues/119#issuecomment-8125593594).

## Submitting and correcting a change

The [T007 session](https://github.com/dzackgarza/ai/blob/abadfba8989693208e608a941d4ee589508370b8/specs/024-evaluator-workspace-boundary/research.md#L21-L66)
could read the assertion before editing. [SWE-bench](https://github.com/SWE-bench/SWE-bench/blob/02e7a74ffd0b707aab73d203fe87bdc7c76afc8e/swebench/harness/run_evaluation.py#L290-L374)
takes a submitted patch and applies its own evaluation script in a container.
That keeps the choice of command with the evaluator. It leaves open what the
author could read before submission. A sparse checkout still exposes Git
objects, and a new directory alone leaves the caller's tools and mounts.

Use the [assigned environment](https://github.com/dzackgarza/ai/issues/118#issuecomment-7762329545)
with [host authorization](https://github.com/dzackgarza/ai/issues/118#issuecomment-7696096379).
The host constructs the directory without tools or inherited capabilities
beyond the assigned editor and the three operations below. The host
checks the actual calling identity. A role name, command or environment
change cannot authorize access. The planner fixes files and operations. The independent author
fixes the standard. The host admits only the assigned identity and a fresh
session bound to the task, base and exact independently approved public
interface. Missing authority or a changed binding stops entry.

1. Obtain the assignment. The host copies only the allowed inputs to a
   fresh source directory. The editor can reach only those inputs. Apart
   from editing, the worker can obtain the bound assignment, submit the
   change and report a defect through Spec Kit. Changing clients cannot
   add permissions, credentials, mounts, history or inherited context.
2. Submit without choosing a command. Reject changes outside the
   assignment and a mismatch between checked and delivered parents. Evaluate the exact submitted bytes in the
   separate authorized checkout. The publisher verifies the decision
   for those bytes. The restricted view has no timing history.
3. Correct a type error using its public location and diagnostic. A
   preparation failure leaves correctness unknown. Only the host can
   authorize another attempt. It grants one attempt for a host-authorized source
   correction against a returned task. An unchanged submission or a new
   session grants none. Recheck identity, session, permissions
   and revisions on every retry, recovery and handoff. Recover the
   permitted changes and the same standard before resuming editing.
4. Report a disputed requirement or check to its independent owner
   through the workflow. The owner can read the full diagnostics. A
   change to the standard requires fresh independent review.

## User Scenarios & Testing

### User Story 1 - The implementer works without the material of the evaluator (Priority: P1)

An implementer receives an assigned task. The workspace has the intended behavior, the public interfaces, the source tree of the task and the native Spec Kit commands. The implementer edits the source and submits the work. No path gives the tests, fixtures, expected outputs, selectors, runner, QC configuration, lint rules, hook recipes or scoring of the evaluator.

**Independent Test**: The access probes that the independent test author fixes in T003, one for each path of FR-003.

**Acceptance Scenarios**:

1. **Given** an assigned task in the implementation workspace, **When** the implementer edits the allowed source and submits, **Then** the workflow accepts the submission.
2. **Given** the same workspace, **When** the implementer searches the files, the Git history, the Git objects and remotes, the logs, the mounts, the tools, the timing reader and the inherited context, **Then** no material of the evaluator is found.
3. **Given** the same workspace, **When** the implementer tries to run a check or a recipe of the evaluator, **Then** the attempt fails and discloses nothing about the evaluation.

### User Story 2 - The evaluator judges the submitted candidate and returns opaque feedback (Priority: P1)

At the prescribed transition, the evaluator applies the fixed tests and checks to the attributable submitted candidate. The worker learns if more implementation work is necessary. The worker does not learn the hidden cases, the expected answers or the scoring.

**Independent Test**: The demonstration of T003 through the native workflow, with a wrong implementation, a legitimate correction and repeated submissions.

**Acceptance Scenarios**:

1. **Given** a wrong candidate, **When** the evaluator runs, **Then** the worker receives feedback that states that work remains and that carries no expected answer, hidden case name, fixture content, stack trace of the evaluator or scoring detail.
2. **Given** repeated submissions, **When** the worker compares the feedback, **Then** the feedback does not disclose the hidden expected result or the scoring mechanism.
3. **Given** a correct candidate, **When** the evaluator runs the unchanged standard, **Then** the candidate passes.
4. **Given** a genuine defect of the specification or of the acceptance, **When** the worker reports it, **Then** the report goes to its independent authorized owner.

### User Story 3 - Authorized roles keep the complete evidence (Priority: P1)

An authorized evaluator or repairer reads the complete diagnostics and the complete timing history of the same run. The restricted worker cannot obtain those records.

**Independent Test**: The two-view qualification of T006 on one real feedback run.

**Acceptance Scenarios**:

1. **Given** a completed feedback run, **When** an authorized role opens a fresh authorized checkout, **Then** the test and operation identities and the native results of feature 000 FR-007 to FR-010 are present.
2. **Given** the same run, **When** the restricted worker reads its workspace, **Then** those records are absent on every path of FR-003.

### Edge Cases

- A deterministic pass or fail result distinguishes two candidates. This authorized result is not a disclosure. The disclosure of test identities, expected outputs and internals of the evaluator is not authorized.
- An attempt to change the acceptance surface from the implementation workspace has no effect on the standard that the evaluator applies.
- The feedback instructions of owner-sdd that tell the worker to read the complete failure log change in [025 T005](../025-workflow-controlled-feedback/tasks.md).

## Requirements

- **FR-001**: The implementation workspace MUST contain the intended behavior, the public interfaces, the task-local source tree, ordinary source editing and only the native Spec Kit operations to obtain the assignment, submit changes and report a defect. On recovery the host MUST restore only permitted changes under the original task and standard.
- **FR-002**: The implementer MUST NOT be able to read, write, search for or execute the tests, fixtures, reference implementations, expected outputs, scoring and selection logic, test runner, QC configuration, lint rules, hook and commit recipes of the evaluator, or information about how success is evaluated.
- **FR-003**: FR-002 MUST hold also through the repository history, Git objects and remotes, logs, shared mounts, tools, the timing reader, a replacement harness and inherited context. Read-only access, hidden recipe names and prose restrictions do not satisfy FR-002.
- **FR-004**: The material of the evaluator MUST stay with the independent planning, test and evaluation authority, outside the implementation workspace. These roles MUST use separate identities, sessions, credentials and checkouts under host control. Neither planner nor test author may implement. Only the evaluator may execute the fixed checks and only the publisher may publish the decision. Reviewers MUST have fresh contexts and no write access to the candidate. The host MUST refuse a conflicting assignment on entry, retry, recovery and handoff.
- **FR-005**: The evaluator MUST receive the attributable submitted candidate and apply the fixed tests and checks at the prescribed Spec Kit transition. The implementer MUST NOT choose or run its own feedback loop. [025 T006](../025-workflow-controlled-feedback/tasks.md) compares the checked tree, parent and inputs with the delivered candidate. In the public interface the base is stale if the parent at delivery differs from the one checked. The separate evaluator checkout MUST check those bytes and the publisher MUST verify the binding before publication. #102 owns the control path.
- **FR-006**: The worker MUST receive only opaque feedback that carries no answer: the statement that more implementation work is necessary, and authorized workflow-directed diagnostics that do not reveal the oracle. Failure messages, logs, stack traces, names of hidden cases, expected answers, fixture contents, scoring details and unrestricted repeated probing MUST NOT disclose the test contract. The host MUST apply the [diagnostic rules](#what-the-worker-can-read) at the advance boundary.
- **FR-007**: The complete diagnostics and evidence MUST be preserved outside the worker for authorized evaluation and repair.
- **FR-008**: A genuine defect of the specification or of the acceptance MUST go to its independent authorized owner.
- **FR-009**: Authorized roles MUST keep the complete tracked timing records and the evaluator evidence of feature 000 FR-007 to FR-010. The [authorized history](#what-the-authorized-reader-can-reconstruct) MUST satisfy those fields, retention and reader rules. The feature MUST NOT add a second history system, remove required timing evidence or reduce the scope of the evaluation.
- **FR-010**: The boundary MUST use the existing Spec Kit workflows, the existing ownership of repository checks and the role workspaces. It MUST NOT be a second scoring system.
- **FR-011**: Each remediation MUST come from a traceable observed failure or inefficiency (#109). The original transcripts are analyzed and corroborated with the actual work, artifacts and outcomes. A real baseline exists. Effectiveness is evaluated against the motivating cases. Measured outcomes are distinguished from hypotheses.
- **FR-012**: The design MUST account for the evaluation environments of lab benchmarks and for the evidence of #69. It MUST NOT reduce the intended behavioral requirements or the power of the evaluator.

### What the worker can read

Under [#151, Fixed feedback loop and output filtering](https://github.com/dzackgarza/ai/issues/151#fixed-feedback-loop-and-output-filtering)
(16 December 2026, issue body SHA-256
`ee85dc8fb08ba353f301c4244848ed9caacec518531118b05ced26b3461a005b`),
the planner fixes a deterministic formatter per check and the evaluator
reviews it with the acceptance. Only the host runs the fixed checks.

- Pass through compiler and type errors, lint rule IDs and local traceback frames in editable files. A diagnostic ID identifies the reported error. Never supply the rules, configuration or selection logic.
- Strip hidden paths, source lines and frames, including test, fixture and configuration references in mixed traces.
- Give each hidden case a stable opaque ID and a planner-approved description limited to behavior already stated in the public assignment. Never derive it from hidden data. Report exit status, aggregate pass and fail counts and resource stops. No per-case counts or real names.
- Withhold expected values, fixture values and actual comparison values on every attempt. A submitted program can echo an input in its result. Even a partial value can reveal that input across retries. Omit embedded comparison data from public diagnostics and keep unclassified details and complete diagnostics with the evaluator.

These fields are the explicit output requirements of #151. The observed
[failed compile and retry](research.md#before-changing-t007) motivates
editable diagnostics. It does not measure the usefulness of each field.
T005 checks that no field reveals additional private information. The
host alone permits one retry per authorized source correction. A request
for another reading of unchanged bytes returns no new evaluation.

### What the authorized reader can reconstruct

Use [feature 000 FR-007 through FR-010](https://github.com/dzackgarza/ai/blob/386bdd04db95f98b56451fc06402b00b84a132ed/specs/000-feedback-loop/spec.md#L144-L169).
For every supported profile and work kind preserve the source revision and
dirty state, environment and tool versions, command or native test or step,
relevant input identity, run and parent/child IDs, measured duration, result
and interruption state. Measure setup, fixtures and nested computations
separately. Missing measurements stay missing. Do not infer them from a
parent or substitute zero. Preserve native status, selection and tier scope
without installing during focused checks, imposing a timing threshold or
requiring pytest in other profiles.

Reuse native reports and JSONL recorders. The authorized reader shows
pending local observations in the Git common directory or run workspace
alongside published history. Two local runs must be comparable without
rerun, manual archival or forced publication. At the evidence cut the normal
workflow publishes finalized records under tracked `records/timing/`.
The next publication carries later hook observations. CI artifacts can
transport records but expiry cannot remove the history. The recorder makes
no commits and needs no separate archive. An authorized fresh clone must
allow comparison of two real runs including a failed or interrupted run
and nested setup or construction. FR-003 excludes all these channels from
the restricted view.

## Success Criteria

- **SC-001**: A real workspace boundary is demonstrated. An implementer edits the allowed source and submits work. The implementer cannot inspect, change or execute the assets of the evaluator, and cannot retrieve them through history, logs, other tools, mounts or automatic context.
- **SC-002**: An independently authored and fixed evaluator runs on the submitted candidate through the native workflow. The worker receives only feedback that carries no answer. Failure outputs and repeated submissions do not disclose the hidden expected result or the scoring mechanism.
- **SC-003**: A wrong implementation, a legitimate correction and attempts to access or change the acceptance surface are exercised. Wrong or gamed work does not pass by a change or by reverse engineering of the evaluator. The correct implementation passes the unchanged standard.
- **SC-004**: The complete user-facing requirements and the independent evaluation evidence are preserved. One real feedback run is qualified at both views: the authorized fresh checkout reconstructs the identities and results of feature 000 FR-007 to FR-010, and the restricted worker cannot obtain those records.
- **SC-005**: The requirement of #109 for historical evidence and for the evaluation of the remediation is satisfied.

## Assumptions

- #102 delivers the control path of the transition, the commit and the hooks ([feature 025](../025-workflow-controlled-feedback/spec.md)). This feature uses that path and does not specify it.
- The owner of #84 and of feature 000 takes part in the specification of the two views of the timing history.
