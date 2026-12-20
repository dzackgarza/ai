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

## Test boundary

The independent test author fixes the demonstration of T003 outside the implementation workspace. It has one evaluation-style task with a hidden fixed evaluator, one access probe for each path of FR-003, a wrong implementation, a legitimate correction and tampering attempts. T004 and T005 pass the unchanged demonstration. T006 runs it through the native workflow.

## Order

T001 gives the observed cases and the baseline. T002 selects the mechanism, together with T002 of [feature 025](../025-workflow-controlled-feedback/plan.md). T003 lands the failing demonstration. T004 delivers the workspace boundary. T005 delivers the evaluation at the transition and the opaque feedback. T006 runs the complete demonstration and evaluates effectiveness. If the selected mechanism needs more units than T004 and T005, the planner revises [tasks.md](tasks.md) before T003 starts.
