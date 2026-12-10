# Debt: task-bound commits

| Source | Finding | Owner |
| --- | --- | --- |
| Run 8b29fc63 design review 1, D1 | `speckit-flow bind` is a command that the agent runs; the workflow could bind when it enters `execute`, and nothing checks that `bind` ran before the edits. | Next revision of the `execute` gate. |
| Run 8b29fc63 design review 2, R2-D1 | `bind --feature` records the feature in a new run file `feature`; the existing `feature_directory` run input of `speckit-flow start --feature` (refused for owner-sdd) could carry it. | `speckit-flow start` for owner-sdd. |
| Run 8b29fc63 design review 2, R2-D3 | After `task_too_large` the binding of the replaced unit stays open, so `bind` refuses the first subtask until `binding.json` is removed. | The `execute` gate or `bind` (decomposition is out of scope of this feature). |
| Run 8b29fc63 analysis, C1 | The feature has no `plan.md`; `speckit-prerequisites --require-tasks` stops on it. | Plan stage of the next revision of this feature. |
| Run 8b29fc63 analysis, D1 | A unit of several tasks is one commit; `AGENTS.global.md` "Git delivery" says "One task, one commit", while #50 and the runbook allow grouping. | Owner, at #50. |
| Run 8b29fc63 analysis, D2 | No task names a private `just` recipe that runs its acceptance at the commit, and no task wires one into `test-commit`. | `justfile` of `~/ai` (Unit 4 owner). |
| Run 8b29fc63 analysis, D3 | The binding lifecycle and the three-case push merge are prose, not a TLC-checked `.tla` model. | Owner, at #50. |
| Run 8b29fc63 analysis, F1, F2, L2 | FR-004 cites `git commit -- <paths>` (work-tree content) while "The run's paths" takes the staged content; FR-003 read literally refuses the bound unit's own files. "Defaults" governs both. | Next spec revision: keep the rule only in "Defaults". |
| Run 8b29fc63 analysis, S1, E1, S13 | "The unit step" is not defined as `git-commit-execute` on the task-list routes; no test asserts that a commit of a route with no task list still lands without a binding; the `audit-contribution` commit of a task-list route publishes without a binding. | Next spec revision. |
| Run 8b29fc63 analysis, S2 | No gate is told to write a returned unit in the FR-001 form (converge, audit-contribution and deliver return `tasks_appended`). | Next revision of those gates. |
| Run 8b29fc63 analysis, S3, S9, S10, S11 | Closing a binding (the file is removed), `base_sha`, the field types of `binding.json` and `units.jsonl`, the trailer separators, the merge commit message and `bind` with no open unit are stated only in the implementation. | Next spec revision. |
| Run 8b29fc63 analysis, S5 | `Paths: (none in this repository)` of Unit 5 is not a path list. | Next spec revision. |
| Run 8b29fc63 analysis, S6 | A file that no unit declares lands with a trailer; #50 asks to reject "unrelated" changes. | Owner, at #50. |
| Run 8b29fc63 analysis, S7, S8 | The box-line form (`- [ ] T001` or `- [ ] **T001**`) and whether `Paths:` entries carry the `:(glob)` prefix are not stated. | Next spec revision. |
| Run 8b29fc63 analysis, E2, F5 | The runbook names only `SPECKIT_TRIVIAL=1 git commit`; the spec does not name `guard-commit`/`guard-push` of `git-stage.py` as the owner of FR-007. | Unit 3 follow-up. |
| Run 8b29fc63 analysis, F3 | Unit 4 declares `AGENTS.md`, a symlink to the owner-voiced `AGENTS.global.md`. | Unit 4. |
| Run 8b29fc63 analysis, F4 | Units 1 to 3 land before enrollment, outside the native unit step; `tasks.md` does not say so. | Next spec revision. |
| Run 8b29fc63 analysis, L1, L3, L4 | FR-010 precedes FR-009; the T001 parser test does not check the FR-001 text; no user stories or SC-IDs. | Next spec revision. |
