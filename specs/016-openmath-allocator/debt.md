# Debt: the driver allocates the next task of an itree-named unit

| Source | Debt | Owner |
| --- | --- | --- |
| Design review 2, D4 | `bindings.json` is rebuilt from the checkouts that exist. When `speckit-flow reclaim` removes a linked worktree, the binding records of its runs go with it, and a feature whose only runs were there has no recorded domain. | speckit-flow `publish_lanes` |
| Design review 2, D6 | A `not_ready` reason (no Authority line, no acceptance comment, no domain, or two domains) is written only to the cycle's `allocations.json`. No artifact exists that a planner writes to settle a feature's domain. | The planning workflow (research-plan) of each project |
| Design review 3, D14 | `allocations.json` is computed once per cycle. A repository whose tree the cycle repairs gets its next start in the next cycle, not in the same one. | openmath-orchestrator.yml repair-tree |
| Spec review 2, D17 | An unheld stale run of a later task is handed before an earlier unchecked task that has no run. Handing only the run of the first unchecked task would let a second open run of the feature start beside the unheld one, against the one-open-run rule; the order rule of the runbook (resume the earlier prescribed task) and the one-open-run rule conflict here. | The owner of the OpenMath orchestration rules |
| Analysis 1, S10 | A task's `After:` prerequisite in another feature or repository is not read; the measured task lists name only earlier tasks of the same list. | The planning workflow (research-plan) of each project |
| Analysis 1, C1 | No test case covers the `hand` action, the mathematical-domain stop, the `not_ready` branches of FR-010, `no_index` or `tree_error`. | `scripts/tests/test_openmath_allocate.py` |
| Analysis 1, S2 | A refusal entry stays in the lane index as `blocked` until a run of its work unit is created, also after a new planning acceptance has released its start. It holds nothing. | speckit-flow `publish_lanes` |
| Contribution audit 1, D2 | When every artifact of a per-artifact task has a completed `writing` run and the task is not checked, the entry is `not_ready`; the plan's range result review under the parent task has no route from the allocator. | The planning workflow (research-plan) of new-qual-site feature 200 |
| Specification correction 3, D3 | Describe the actual mathematical inputs and refusal bindings at the consumer when the implementation lands. | T006, FR-008 |
