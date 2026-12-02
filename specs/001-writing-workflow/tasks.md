# Tasks: Writing workflow

**Input**: [spec.md](spec.md), [plan.md](plan.md)

## Phase 1: One command for both workflows (US4)

- [x] T003 [US4] `scripts/speckit-flow`: `start --workflow ID`, default
  `owner-sdd`; identifiers from the `*.yml` files in `spec-kit/workflows/`;
  match an existing run inside the selected workflow only; every other command
  accepts a run of any shared workflow.

## Phase 2: The definition (US1, US2, US3)

- [x] T004 [US1] [US2] [US3] `spec-kit/workflows/writing.yml` with the stages,
  routes, results and instructions of the plan's stage table.

## Phase 3: The instructions (FR-012)

- [x] T007 `spec-kit/workflows/README.md`: two shared definitions; a "Writing
  workflow" section; the skills that the independent reader of a text applies.
- [x] T008 `AGENTS.global.md`, section "Spec Kit workflows": route writing
  assignments to the writing workflow. `.specify/memory/constitution.md`: the
  sentence that names the workflow.

## Dependencies

T007 and T008 need T004 for the stage names.
