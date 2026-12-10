# Debt: task-bound commits

| Source | Finding | Owner |
| --- | --- | --- |
| Run 8b29fc63 design review 1, D1 | `speckit-flow bind` is a command that the agent runs; the workflow could bind when it enters `execute`, and nothing checks that `bind` ran before the edits. | Next revision of the `execute` gate. |
| Run 8b29fc63 design review 1, D3 | Unit 3 `Paths:` names `scripts/git-hooks/**`; the FR-007 change is in `spec-kit/workflows/git-stage.py` (`guard_commit`, `guard_push`), which Unit 2 declares. | Task list of this feature. |
| Run 8b29fc63 design review 2, R2-D1 | `bind --feature` records the feature in a new run file `feature`; the existing `feature_directory` run input of `speckit-flow start --feature` (refused for owner-sdd) could carry it. | `speckit-flow start` for owner-sdd. |
| Run 8b29fc63 design review 2, R2-D3 | After `task_too_large` the binding of the replaced unit stays open, so `bind` refuses the first subtask until `binding.json` is removed. | The `execute` gate or `bind` (decomposition is out of scope of this feature). |
