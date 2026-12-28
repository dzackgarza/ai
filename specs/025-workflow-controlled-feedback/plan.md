# Plan: Workflow-controlled implementation feedback and acceptance fixed before coding

[spec.md](spec.md) states the requirements. The starting revision is `210095b0508203bf1cc51c2439e6ee85f4a0a8ab`.

## Decisions that the issue fixes

- Planning and the independent test author fix the acceptance before the first implementation edit.
- Implementation feedback comes only from an authorized attempt to advance the bound task. The manual focused check is removed.
- The acceptance result is bound to the content that lands. The mechanism is an existing Git or QC mechanism, with no new workflow stage and no registry.
- A defect of the acceptance returns to the planning and test-author route.

## Decisions that T002 makes

T002 records the alternatives, the recommendation and the selected mechanism on #102 and in this file.

| Decision | Inputs |
| --- | --- |
| The entry condition that shows the fixed acceptance in force | The execution gate and the Git steps of owner-sdd; Chat On Steroids feature 012 T007 |
| The prevention of direct invocation under the actual implementation role | The isolation mechanism that T002 of feature 024 selects; #120; the motivating incident |
| The binding of the acceptance result to the candidate content | Finding AI-102-CANDIDATE-IDENTITY-01; `git-stage.py`; the shared pre-commit hook of ai-review-ci |
| The reuse and the invalidation of evidence | #50; #99; the focused feedback and evidence reuse rules of the runbook |
| The texts that still state the manual focused check | `AGENTS.global.md`; the runbook; the workflow definitions |

## Test boundary

The independent test author fixes the demonstration of T003 on a real task of the motivating kind. It has the entry cases of User Story 1, the four exercises of User Story 2, the three controls of User Story 3, the defect case, preparation stopping before any assertion, a provider refusing an authorized action, and the reuse and invalidation cases. The author fixes the exact case, executable assertions, inputs and permitted side effects before coding. The evaluator compares them with what ran and what changed, including each signed-in operation. T001 and T007 record the comparison, with explicit gaps for missing historical evidence.

Only T003 writes the demonstration and its recipe. The workflow keeps these in the evaluator checkout. It runs the frozen cases there against the submitted candidate. The restricted implementer of T004 to T006 cannot read or change those files or run the tests. The evaluator runs T007 through the existing workflow and writes the observations without editing the cases. The authority and isolation checks of [024](../024-evaluator-workspace-boundary/plan.md) apply to the actual identities and workspaces.

## Order

T001 gives the observed cases and the baseline. T002 takes the isolation decision of 024 T002 as an input to the control mechanism. T003 lands the failing demonstration. T004 delivers the entry condition. T005 uses the workspace of 024 T004 to prevent direct invocation and produce feedback through the workflow. T006 delivers the candidate binding, the defect route and the evidence rules to 024 T005. T007 runs the complete demonstration with that evaluator and evaluates effectiveness. The provider edges are in [tasks.md](tasks.md).
