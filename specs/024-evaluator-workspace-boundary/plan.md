# Plan: Evaluation-style workspace boundary for implementation agents

[spec.md](spec.md) states the requirements. The starting revision is `64ae8264b726162f74c338f126e1ab084cc9d0a4`.

## Decisions that the issue fixes

- The isolation is structural. Read-only access, hidden recipe names and prose restrictions are not the mechanism.
- The material of the evaluator is outside the implementation workspace. The evaluator receives the submitted candidate at the transition that #102 controls.
- The worker receives opaque feedback. The complete diagnostics stay with authorized roles.
- One repository history and one timing history exist. The feature specifies two views of them.

## Decisions that T002 makes

T002 records the alternatives, the recommendation and the selected mechanism on #119 and in this file.

| Decision | Inputs |
| --- | --- |
| The isolation mechanism of the implementation workspace | Evaluation environments of lab benchmarks; #69; the constrained workspaces of #118; the minimal environments of #151 |
| The evaluator view and the implementer view of the repository and of the timing reader | Finding AI-119-HISTORY-AUTHORITY-01; feature 000 FR-007 to FR-010; the owner of #84 |
| The contents of the feedback, including actual values | #151 leaves this decision to #119 |
| The retry route and the defect-escalation route | The motivating cases of T001; the research qualification in the analysis report of #119 |

## What the implementer receives

T002 writes the public implementation contract in `implementation.md`.
Give the intended behavior, interfaces, selected isolation mechanism,
authority checks on each access path, permitted feedback fields and
retry and escalation rules. Include the public decisions that T004 and
T005 need even when the corresponding discussion stays private.

The host supplies only that contract from the approved T002 revision
alongside the editable source. It checks the revision and content on
entry, retry and handoff. A missing, altered or stale contract halts
entry. T003 checks both that this input is available unchanged and that
the workspace cannot reach the planning discussion, tests or evaluator
evidence. Any change to a decision goes back to the planner for approval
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
cannot establish these access restrictions. T002 must identify the enforcing
authority for each probe before T003. If a separate capability is missing,
the planner must name its owning task and publication prerequisite before
implementation. An issue number alone supplies no executable capability.

## Test boundary

The independent test author fixes the demonstration of T003 outside the implementation workspace. It has one evaluation-style task with a hidden fixed evaluator, one access probe for each path of FR-003, a wrong implementation, a legitimate correction and tampering attempts. T004 and T005 pass the unchanged demonstration. T006 runs it through the native workflow.

## Order

T001 gives the observed cases and the baseline. T002 selects the isolation mechanism before [025 T002](../025-workflow-controlled-feedback/plan.md) selects its control path. T003 lands the failing demonstration. T004 delivers the workspace boundary before 025 T004, the first restricted edit in that feature. Both 025 T004 and T005 require it. After 025 T006 binds the candidate, T005 evaluates it at the transition and delivers opaque feedback for 025 T007. T006 runs the complete demonstration and evaluates effectiveness. If the selected mechanism needs more units than T004 and T005, the planner revises [tasks.md](tasks.md) before T003 starts.


### First use in cas-dsl

The first core task is [T197](https://github.com/dzackgarza/cas-dsl/blob/618af73de11c818457d2d49fb503768ff6b8e537/specs/001-categorical-research-language/records/v1.2.md#L506-L603).
It needs T006 before its first check. T160 already depends on T197
through T206. The [receiving amendment](https://github.com/dzackgarza/cas-dsl/issues/2#issuecomment-8149422921)
belongs in the cas-dsl task record and its projection. The live issue
dependencies on #119 and #102 withhold the entire consumer assignment,
including T194, until both features meet their own acceptance.
