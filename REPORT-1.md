# Deliverable 1: today's continuation rules and their dead ends

File: `spec-kit/workflows/formal/Continuation.lean` (namespace `OpenMath.Continuation`), uncommitted.
`lakefile.toml`: `"Continuation"` added to `roots` and `globs` of `Workflows`. `lake build Continuation` passes
(no `sorry`, no `native_decide`, no axiom; every counterexample is `decide`).

## Model

- `State`: the plan at HEAD as `done` (checked units) and `todo` (unchecked units, in order); a unit (`Work`) is
  `name`, `tasks`, `paths` (version of what the commit check compares: paths and preparation) and `budget`;
  `assigned` (task_ids; `[]` is a feature-wide run); `bound` (the copied unit, and whether it is an inserted
  returned unit); `landed`; `draft` (a returned unit in the work tree); `staged`; `refusedPush`, `correction`,
  `defect`; `revision` (a planner commit after the base exists); `returned` (review returned: `some true` with a
  file change, `some false` with none); `findings`, `rounds`; `spent`, `carried`, `oversized`; `files`
  (versions of the governing plan, debt.md, task-owned files); `accepted`, `approved` (digests); `gate`.
- Guards of today, each total, `State → Except (Option Act) State` (the refusal carries the step its message
  names, or `none`): `Today.order` (requireRunOrder + requireLocalOrder + planCheck), `Today.bind`, `Today.stage`,
  `Today.commit` (boundUnit, unitPaths, checkUnit), `Today.advance` (execute gate of `SpeckitMain.step`),
  `Today.resume` (with the push correction of `replaceUnit`), `Today.release` (releaseUnit), `Today.tooLarge`
  (decompositionUnit), `Today.planDefect`, `Today.revise`, `Today.advice` (over-budget route).
- `Today.apply : Act → State → Option State` is the transition function over every act (agent, planner,
  reviewer, outside). `Reachable` is reachability from a start state by any acts.
- `Today.moves`: the permitted steps: every accepted act of the agent, and an act of planner or reviewer only
  where the rules send the work there (`Today.sent`: the review gate, await-plan, await-decomposition, or a
  refusal that names such an act; no refusal of today does).
- `Progresses moves s := ∃ t, Path moves s t ∧ advanced s t`, with `advanced s t := t.gate = done ∨
  s.done.length < t.done.length`: a permitted path to a state where a further unit is checked at HEAD or the
  run is finished. A retry that returns to the same state gives neither. Reachability of a better state was
  chosen for today's rules because a refutation needs only a finite closed set (`dead_end`: a pool that
  contains `s`, is closed under `moves` and holds no advanced state).
- `Continues apply moves := ∀ s, Reachable apply s → s.gate ≠ done → Progresses moves s`.

## Theorems (exact names)

- `today_does_not_continue : ¬ Continues Today.apply Today.moves`
- ai#210 `corrected_record_binding_refused`, `corrected_record_dead_end`: history `[bind, correct]`. bind refuses
  (binding open), release refuses (HEAD lists the unit with that name and tasks), commit refuses (record
  differs). The only accepted way on is `tooLarge`, which the decomposition review ends as a planning flaw.
- ai#204 `push_correction_refused`, `push_correction_dead_end`: `[bind, stage, refusePush, advance, amend]`.
- ai#194 `returned_assignment_refused`, `returned_assignment_dead_end`: `[bind, stage, advance, find,
  returnNoChange]`.
- ai#205: `revision_after_review_accepted_feature_wide` (main's repair holds for a feature-wide run, task_ids
  empty, as the test `test_planning_revision_after_a_review_without_a_binding` runs it) and
  `revision_after_review_dead_end` (the same history with an exact assignment is still refused: the order
  guard runs before `releaseUnit`).
- ai#209 `debt_change_dead_end`, `owned_file_change_dead_end`: the governing version is unchanged, every advance
  is refused, also `plan_defect`.

## Further dead ends (bounded search, depth 6, four start states, about 90,000 states)

| Case | History | Theorem | Real code |
| --- | --- | --- | --- |
| The planner replaces the bound unit's tasks (the case FR-017 item 3 names). The order guard refuses before `releaseUnit` runs. | `[bind, decompose]` | `replaced_unit_release_dead_end` | SpeckitMain.lean:117 before :225; SpeckitAllocate.lean:63-72 |
| A unit is inserted ahead of a bound unit. | `[bind, insertAhead]` | `unit_ahead_of_binding_dead_end` | SpeckitAllocate.lean:63-72; Stage.lean:1700-1703 |
| Feature-wide run, review returns with no file change, no unit left. | `[bind, stage, advance, find, returnNoChange]` from one unit, no task_ids | `feature_wide_return_dead_end` | Stage.lean:1139-1141, 1416-1419 |
| The governing plan really changes under a run with an accepted plan: `plan_defect` is refused too, so the run cannot reach await-plan. | `[bind, amendPlan]` | `governing_change_dead_end` | SpeckitAllocate.lean:88-92; SpeckitMain.lean:117 |
| A unit of another owner is ahead of an unbound exact assignment; bind names no step. | `[insertAhead]` | none (search only) | Stage.lean:1157 |
| Push refusal in the middle of a multi-task assignment: resume is refused; it passes only after the next unit is bound, which an implementation-only worker may not do at that step. | `[bind, stage, refusePush, advance]`, task_ids `1,2` | none (not a dead end for an unrestricted worker in the model) | SpeckitAllocate.lean:59-66; Stage.lean:1113-1115 |
| Ten returns end the run (`delivery-not-complete-failure`); the three-review rule is prose only. | not reached at depth 6 | none | owner-sdd.yml:726-734 |
| Not a dead end: after the planner raises a budget the binding keeps the old one, and `next` reports `task_too_large`. | `[bind, tick, tick, tick, rebudget]` | `stale_budget_advice` | SpeckitStart.lean:150-157 |

## Not covered

Commissions, the native-main preflight, milestone holds, merge conflicts, the no-remote delivery path,
`prepare_focused`, artifact (prose) assignments, prerequisites other than list order, several runs at once
(another run appears only as `otherLands`), the intake and planning stages. `tooLarge` is accepted as the
real guard accepts it; the decomposition answers `decomposed` only for an oversized unit (assumption).
