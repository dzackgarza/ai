# Plan: Evaluation-style workspace boundary for implementation agents

[spec.md](spec.md) states the requirements. The starting revision is `64ae8264b726162f74c338f126e1ab084cc9d0a4`.

## Decisions that the issue fixes

- The isolation is structural. Read-only access, hidden recipe names and prose restrictions are not the mechanism.
- The material of the evaluator is outside the implementation workspace. The evaluator receives the submitted candidate at the transition that #102 controls.
- The worker receives opaque feedback. The complete diagnostics stay with authorized roles.
- One repository history and one timing history exist. The feature specifies two views of them.

## Workspace and feedback decisions

After T001 records the baseline, T002 selects the isolation mechanism,
the two views of the repository and its timing history, the feedback
fields and the retry route. [The assignment on #119](https://github.com/dzackgarza/ai/issues/119#issuecomment-7778940935)
requires that order. For each decision compare the observed cases with
the benchmark environments and the evidence in [#69](https://github.com/dzackgarza/ai/issues/69).
Check every access path in FR-003 and qualify both views with the
timing owner. Compare withholding actual values with returning only
values demonstrably safe under FR-006, including repeated attempts.
Compare a bound retry with a fresh authorized session that preserves
the task, the standard and prior evidence. Reject any route that lets
the worker change its evaluation or inspect hidden material.

The candidate below uses a fresh directory containing only the assigned
source and a [draft public contract](implementation.md). It binds identity,
session and permissions on the host. T002 may select another mechanism
that meets all the requirements. [025](../025-workflow-controlled-feedback/plan.md#comparison-with-t001)
uses the approved result.

| Access | Enforcing owner and candidate | Risk to check |
| --- | --- | --- |
| Files, links and mounts | 050 T004 materializes the allowed files. 050 T005 checks submitted paths and changes. Here T004 admits only the assigned view, rejects link escapes and omits shared mounts. | A constrained checkout as in [#118](https://github.com/dzackgarza/ai/issues/118) still needs protection from other readable files. |
| Git, remotes, logs and timing reader | T004 gives the evaluator the full checkout and the existing authorized reader of [#84](https://github.com/dzackgarza/ai/issues/84). It gives the implementer no Git objects, remotes, logs, timing files or access to that reader. | Filtering the latest tree leaves the same selectors in tracked history. Removing that history would lose evidence. |
| Tools, harnesses and inherited context | T004 enforces a fresh identity and session with only the source editor and native assignment and submission operations. The host denies shell execution, tool overrides and inherited credentials. | A minimal environment as in [#151](https://github.com/dzackgarza/ai/issues/151) with an unrestricted shell still allows a replacement runner. |
| Results and retries | T005 applies the fixed diagnostic rules of FR-006 at the host. Omit actual as well as expected comparison values. Keep full diagnostics with the evaluator. On each bound retry recheck authority, remove hidden frames and keep case IDs stable. Route defects to the independent owner. | An actual value can echo a hidden input. Repeated comparisons can disclose more of it. Suppressing all diagnostics would also hide errors in editable files. |

The evaluator uses a separate checkout as in an external benchmark
evaluation. The source editor has no route to that checkout. T003
verifies the unchanged public input and the denials at every access path.
T002 records the evidence, recommendation, selection, enforcing
providers and reasons for rejecting each alternative here and on #119.
Any missing protection blocks approval.

## What the implementer receives

T002 writes the selected decisions into the public contract and
publishes its independently approved revision on #119. T003 checks
this exact input. The draft cannot authorize entry.

The host supplies only that contract from the approved T002 revision
alongside the editable source. It checks the revision and content on
entry, retry and handoff. A missing, altered or stale contract halts
entry. T003 checks both that this input is available unchanged and that
the workspace cannot reach the planning discussion, tests or evaluator
evidence. After publication, any change returns to the planner for approval
before the host supplies a new revision.

## Who can run the demonstration

[Role separation](https://github.com/dzackgarza/ai/issues/120) applies to
each assignment. The host binds identity and permissions before giving
access. It refuses an incompatible identity or session on entry, retry,
resume and handoff. A command, role string or environment override cannot
grant another role. Fail closed when the host cannot establish separation.

- The planner fixes the objective and acceptance. Only the independent test author in T003 writes the tests, fixtures and selection wiring in the evaluator checkout. Neither may implement this assignment.
- T004 and T005 edit only the permitted implementation inputs in a separate workspace. They have no mount, inherited credential or tool path to the evaluator, plan, review prompt or publication authority. Their changes to workflow code cannot alter the host evaluating this candidate.
- The evaluator alone runs the frozen checks against the submitted bytes, including focused probes through `ai-test-focus`. T006 records observations from that checkout without modifying the cases.
- Review and re-review use fresh identities and contexts with workflow-owned inputs. The reviewer cannot edit the candidate or become its implementer. The publisher alone updates the authoritative result. Defects return to the independent owner with the original goal and valid evidence.

T004 consumes [050 T004 and T005](https://github.com/dzackgarza/ai/blob/c486382d0e96112f4f56bc78c1c663b7e94620c2/specs/050-role-workspaces-and-budgets/tasks.md#L135-L159)
for materialization and change enforcement. [Sparse checkout alone](https://github.com/dzackgarza/ai/blob/c486382d0e96112f4f56bc78c1c663b7e94620c2/specs/050-role-workspaces-and-budgets/spec.md#L171-L173)
cannot establish these access restrictions. T002 checks the enforcing
authority for every probe against these providers before T003.

## Test boundary

The independent test author fixes the demonstration of T003 outside the implementation workspace. It has one evaluation-style task with a hidden fixed evaluator, one access probe for each path of FR-003, a wrong implementation, a legitimate correction and tampering attempts. T004 and T005 pass the unchanged demonstration. T006 runs it through the native workflow.

## Order

Each pair of units has two hours and a separate publication. The six
units retain their original checks and budgets. The [task list](tasks.md)
names the prerequisites for each unit.

1. At v1.0a, T001 records the original observations and T002 selects
   and publishes the [public contract](implementation.md). The independent
   author of [025 T002](../025-workflow-controlled-feedback/plan.md#milestone-and-order)
   compares that revision with the completed 025 T001 baseline before
   connecting the private checks.
2. At v1.0b, T003 fixes the failing demonstration against that verified
   contract. T004 publishes the workspace controls. In 025, T003 needs
   the separate evaluator checkout, T004 the identity and session check,
   T005 the tool restrictions on entry and resume, and T006 the checkout
   in which to verify the indexed candidate.
3. At v1.0c, T005 consumes the candidate published by 025 T006 at v1.1a.
   T006 repeats the unchanged demonstration and compares the results
   with the baseline. The publication supplies the permitted verdict
   for 025 T007. Holding T004 for this verdict would prevent the
   evaluator from receiving the candidate it must check.


### First use in cas-dsl

The first core task is [T197](https://github.com/dzackgarza/cas-dsl/blob/618af73de11c818457d2d49fb503768ff6b8e537/specs/001-categorical-research-language/records/v1.2.md#L506-L603).
It needs T006 before its first check. T160 already depends on T197
through T206. The [receiving amendment](https://github.com/dzackgarza/cas-dsl/issues/2#issuecomment-8149422921)
belongs in the cas-dsl task record and its projection. The live issue
dependencies on #119 and #102 withhold the entire consumer assignment,
including T194, until both features meet their own acceptance.
