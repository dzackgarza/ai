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

The independent test author fixes the demonstration of T003 on a real task of the motivating kind. It has the entry cases of User Story 1, the four exercises of User Story 2, the three controls of User Story 3, the defect case, preparation stopping before any assertion, a provider refusing an authorized action, and the reuse and invalidation cases. T004 to T006 pass the unchanged demonstration. T007 runs it through the existing workflow.

## Order

T001 gives the observed cases and the baseline. T002 selects the mechanisms, together with T002 of feature 024. T003 lands the failing demonstration. T004 delivers the entry condition. T005 delivers the workflow-produced feedback and the prevention of direct invocation. T006 delivers the candidate binding, the defect route and the evidence rules. T007 runs the complete demonstration and evaluates effectiveness. If a selected mechanism needs a task of feature 024, the planner adds that prerequisite to [tasks.md](tasks.md) before T003 starts.
