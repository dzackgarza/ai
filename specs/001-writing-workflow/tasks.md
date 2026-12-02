# Tasks: Writing workflow

**Input**: [spec.md](spec.md), [plan.md](plan.md)

## Phase 1: The test, red

- [ ] T001 Move the disposable-project setup out of
  `spec-kit/workflows/test_owner_sdd.py` into
  `spec-kit/workflows/flow_project.py`; `test_owner_sdd.py` uses it. Its
  assertions do not change.
- [ ] T002 [US1] [US2] [US3] [US4] Write `spec-kit/workflows/test_writing.py`
  for every acceptance scenario and edge case of the spec. Run it once; it fails
  because `start` has no workflow argument.

## Phase 2: One command for both workflows (US4)

- [ ] T003 [US4] `scripts/speckit-flow`: `start --workflow ID`, default
  `owner-sdd`; identifiers from the `*.yml` files in `spec-kit/workflows/`;
  match an existing run inside the selected workflow only; every other command
  accepts a run of any shared workflow.

## Phase 3: The definition (US1, US2, US3)

- [ ] T004 [US1] [US2] [US3] `spec-kit/workflows/writing.yml` with the stages,
  routes, results and instructions of the plan's stage table.
- [ ] T005 `justfile`: `test-speckit-flow` takes the workflow name and runs its
  test file.
- [ ] T006 Run `test_writing.py` once; it passes.

## Phase 4: The instructions (FR-012)

- [ ] T007 `spec-kit/workflows/README.md`: two shared definitions; a "Writing
  workflow" section; the skills that the independent reader of a text applies.
- [ ] T008 `AGENTS.global.md`, section "Spec Kit workflows": route writing
  assignments to the writing workflow. `.specify/memory/constitution.md`: the
  sentence that names the workflow.

## Phase 5: Delivery

- [ ] T009 Run `test_owner_sdd.py` once (its setup and the command changed) and
  `just test` once.

## Dependencies

T002 needs T001. T003 and T004 make T002 pass; T006 needs both. T007 and T008
need T004 for the stage names.
