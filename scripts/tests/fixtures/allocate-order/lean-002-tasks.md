# Tasks: The foundational corpus programme

**Input**: [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md),
[data-model.md](data-model.md), [units.md](units.md), [quickstart.md](quickstart.md)

**Tests**: each task's check is the selector command or the tier-1 elaboration that it names, and
the review of plan.md Contract R. Paths are relative to the repository root.

## Format: `[ID] [P?] [Story] Description`

`[P]` marks a task whose drafting can run beside its neighbours (other files, no open input). Lean
checks still run one at a time (constitution E10). Each task names its files, its inputs (earlier
tasks or units), its check and its decisions. The contracts S, D, C, R, M and T are in
[plan.md](plan.md#unit-contracts). A unit population is the live selector when the task starts;
[units.md](units.md) lists it at `fc549baa`.

## Repository-wide execution order

This is the work order of **all existing Spec Kit features**, not another issue queue. Each entry
below references the actual task checklist in the named feature; there are no duplicate completion
flags. A range means its inclusive ascending task IDs, in the stated row position. The phase
headings in the feature lists group user stories and retain their original IDs.

Under M11, take the first unchecked owning task in the first outstanding band, following actual
prerequisites to their owning tasks before returning. In the Groundwork band, **001 T364 is a
prerequisite of 001 T349–T360 and is listed before them**: it replaces the Beam lifecycle that the
resident-owner observations in T350/T351/T360 depend on, so the first-unchecked rule selects T364
first, and the row must not be read as an ascending-ID order. The initial task is 001 T001: the tier-1
loop is needed by every later task. Set `.specify/feature.json` to the feature of the task actually
being executed. If a definition needs a proof in a later row, do that specific proof, not its
entire phase. For example, 005 T010 requires 001 T035 and T086; 006 T009 requires 006 T008;
002 T121 needs the gallery proof T136 for its fan laws. These are dependencies, not permission
for independent theorem work. If a mixed task's source comparison exposes an independent proof
not required to construct the definition, preserve it as its own later owning task and update
this order before authoring it. Do not weaken acceptance, duplicate the task, or mark it complete
merely because its definition is written. New definition-bearing intake is inserted in the
definition band before independent proof selection. Whole-feature milestones never bar execution
of their definition-bearing tasks; tier-1 and independent source review still apply.

| Band | Owning feature | Task IDs in selection order |
| --- | --- | --- |
| Groundwork | [001](../001-catalogue-inputs-for-the-cas/tasks.md) | T001–T003, T084, T364, T342–T361, T362, T363, T088 |
| Definitions | [005](../005-catalogue-foundation-and-release/tasks.md) | T001–T018 |
