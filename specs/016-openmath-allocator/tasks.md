<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks: the driver allocates the next task of an itree-named unit

- **Feature:** `016-openmath-allocator`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks: the driver allocates the next task of an itree-named unit
- **Deliverable:** Tasks: the driver allocates the next task of an itree-named unit
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 6h

### U01 (T001) — 1h [standard]
Paths: scripts/tests/test_openmath_allocate.py, scripts/tests/fixtures/allocate/*, justfile, specs/016-openmath-allocator/*
- [x] T001 Write `scripts/tests/test_openmath_allocate.py` with the US1-4 method (a refused start is in the lane index), the fixtures of `scripts/tests/fixtures/allocate/` and the recipe `test-openmath-allocate case=""`. Acceptance: on the base revision 16a97ab3, `just test-openmath-allocate AllocateTest.test_a_refused_start_is_recorded_in_the_lane_index` fails at its assertion because the lane index has no entry for the refused work unit; the commit is the red commit.
  - Acceptance: see spec.md and plan.md

### U02 (T002) — 1h [standard]
Paths: scripts/speckit-flow, scripts/openmath-lanes, spec-kit/workflows/openmath-orchestrator.yml, spec-kit/workflows/README.md, spec-kit/workflows/allocator/*, scripts/tests/test_openmath_allocate.py, scripts/tests/fixtures/allocate/*, scripts/tests/fixtures/allocate-writing/*, justfile, specs/016-openmath-allocator/*
- [x] T002 Add the other seven methods of [plan.md](plan.md) and the fixtures of `scripts/tests/fixtures/allocate-writing/`; implement FR-001 to FR-011 as plan.md places them. Acceptance: `just check-allocator-model` exits 0; `just test-openmath-allocate CASE` passes for each of the eight methods, one method per run; the four cases of `just test-openmath-orchestrator` pass on the changed graph; `just test-research-task-workflow ResearchTaskWorkflowTest.test_mathematical_proof_requires_completed_statement_workflow` passes.
  - Acceptance: see spec.md and plan.md

### U03 (T003) — 1h [standard]
Paths: scripts/speckit-flow, spec-kit/workflows/research-review.py, scripts/tests/test_openmath_allocate.py, specs/016-openmath-allocator/*
- [x] T003 Apply the holding findings of contribution audit 1 (run 9c1ccba3): the US1-1 case holds the feature with a run of a task other than the next unchecked one (H1); the allocator returns each stop of FR-003 to FR-010 as an explicit result, `plan_check` returns its refusal as a value, and `git` and `gh` failures stop the command (H2, FR-002). Acceptance: `just test-openmath-allocate CASE` passes for each of the eight methods, one method per run; `just test-research-task-workflow ResearchTaskWorkflowTest.test_mathematical_proof_requires_completed_statement_workflow` passes.
  - Acceptance: see spec.md and plan.md

### U04 (T004) — 1h [standard]
Paths: scripts/tests/test_openmath_allocate.py, scripts/tests/fixtures/allocate-statement/*
- [x] T004 Add the US2-6 and US1-6 methods and the fixtures of `scripts/tests/fixtures/allocate-statement/`. Acceptance: on 01c8b0f7, `just test-openmath-allocate AllocateTest.test_a_mathematical_task_starts_on_its_completed_statement_run` and `just test-openmath-allocate AllocateTest.test_a_statement_run_without_its_proof_assignment_does_not_start_the_task` fail at their assertions because the entry is `not_ready` with the reason that no artifact states the Lean inputs; the commit is the red commit.
  - Acceptance: see spec.md and plan.md

### U05 (T005) — 1h [standard]
Paths: scripts/tests/test_openmath_allocate.py, scripts/tests/fixtures/allocate-statement/*, spec-kit/workflows/allocator/*, justfile
- [x] T005 Correct the red proof to the accepted design: the US1-6 method expects each listed statement run with its statement inputs (FR-001); add the US2-7 method with the captured frozen definition `statement-workflow.yml` of run d83af3d9; move US1-5 to a refused mathematical start that names its statement run; the fixture home installs `research-plan.yml`; Allocator.tla gains the statement phase with `StatementFirst` and the witnesses `NoStatementGate` and `NoStatementSuccessor`. Acceptance: on the parent revision, `just check-allocator-model` exits 0 with the expected witness codes; the US2-6, US1-6 and US2-7 methods fail at their assertions (`not_ready` with the Lean-input reason; no `statement_runs`; lane state `paused` for the retired run); US1-5 and the other seven methods pass.
  - Acceptance: see spec.md and plan.md

### U06 (T006) — 1h [standard]
Paths: scripts/tests/test_openmath_allocate.py, spec-kit/workflows/allocator/*, scripts/speckit-flow, scripts/lean_actions.py, spec-kit/workflows/research-plan.yml, spec-kit/workflows/openmath-orchestrator.yml, spec-kit/workflows/README.md, specs/016-openmath-allocator/*
- [ ] T006 Implement FR-012, the retirement of a mathematical research-plan run without `record-proof-assignment`, and the statement run and its successor of FR-005 as plan.md places them. Acceptance: `just test-openmath-allocate CASE` passes for each of the original eleven methods, one method per run; `just check-allocator-model` exits 0 with the expected witness codes; the four cases of `just test-openmath-orchestrator` pass on the changed graph; `just test-research-task-workflow ResearchTaskWorkflowTest.test_mathematical_proof_requires_completed_statement_workflow` passes; `just test-speckit-flow` (`specify workflow add --dev` of every shared definition) passes. Include FR-013, the legacy completed producer regression, refusal witnesses for both distinct bindings, predecessor identity and the actual producer and receiving proof run of SC-006. The T006 boundary requires the observed native consumption under the real approved authority.
  - Acceptance: see spec.md and plan.md
