# Tasks: the driver allocates the next task of an itree-named unit

`owner-sdd`, one commit for each unit, T001 before T002.

### Unit 1: T001
Paths: scripts/tests/test_openmath_allocate.py, scripts/tests/fixtures/allocate/*, justfile, specs/016-openmath-allocator/*

The commit of T001 holds, of these paths, only T001's content: the US1-4 method with the helpers it calls, the fixtures of `scripts/tests/fixtures/allocate/`, the `test-openmath-allocate` recipe of the justfile, and the feature directory.

- [x] T001 Write `scripts/tests/test_openmath_allocate.py` with the US1-4 method (a refused start is in the lane index), the fixtures of `scripts/tests/fixtures/allocate/` and the recipe `test-openmath-allocate case=""`. Acceptance: on the base revision 16a97ab3, `just test-openmath-allocate AllocateTest.test_a_refused_start_is_recorded_in_the_lane_index` fails at its assertion because the lane index has no entry for the refused work unit; the commit is the red commit.

### Unit 2: T002
Paths: scripts/speckit-flow, scripts/openmath-lanes, spec-kit/workflows/openmath-orchestrator.yml, spec-kit/workflows/README.md, spec-kit/workflows/allocator/*, scripts/tests/test_openmath_allocate.py, scripts/tests/fixtures/allocate/*, scripts/tests/fixtures/allocate-writing/*, justfile, specs/016-openmath-allocator/*

- [x] T002 Add the other seven methods of [plan.md](plan.md) and the fixtures of `scripts/tests/fixtures/allocate-writing/`; implement FR-001 to FR-011 as plan.md places them. Acceptance: `just check-allocator-model` exits 0; `just test-openmath-allocate CASE` passes for each of the eight methods, one method per run; the four cases of `just test-openmath-orchestrator` pass on the changed graph; `just test-research-task-workflow ResearchTaskWorkflowTest.test_mathematical_proof_requires_completed_statement_workflow` passes.

### Unit 3: T003
Paths: scripts/speckit-flow, spec-kit/workflows/research-review.py, scripts/tests/test_openmath_allocate.py, specs/016-openmath-allocator/*

- [x] T003 Apply the holding findings of contribution audit 1 (run 9c1ccba3): the US1-1 case holds the feature with a run of a task other than the next unchecked one (H1); the allocator returns each stop of FR-003 to FR-010 as an explicit result, `plan_check` returns its refusal as a value, and `git` and `gh` failures stop the command (H2, FR-002). Acceptance: `just test-openmath-allocate CASE` passes for each of the eight methods, one method per run; `just test-research-task-workflow ResearchTaskWorkflowTest.test_mathematical_proof_requires_completed_statement_workflow` passes.
