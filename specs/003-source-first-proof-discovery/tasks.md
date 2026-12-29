<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks: source-first proof discovery

- **Feature:** `003-source-first-proof-discovery`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks: source-first proof discovery
- **Deliverable:** Tasks: source-first proof discovery
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 4h

### U01 (T001) — 1h [standard]
- [x] T001 Write the section "Proof discovery" in `opencode/skills/mathematics/research/research.md` (FR-001). Acceptance: the six actions are present; the skill-link check passes.
  - Acceptance: see spec.md and plan.md

### U02 (T002) — 1h [standard]
- [x] T002 (after T001) Point `formalize-statement` (`research-plan.yml`) and `scout` (`research-task.yml`) to the section (FR-002, FR-003); run `just pin-research-blobs`. Acceptance: the parser test passes.
  - Acceptance: see spec.md and plan.md

### U03 (T003) — 1h [standard]
- [x] T003 (after T002) Add the return to scouting at `diagnose-attempt` (FR-004) with its test in `scripts/tests/test_research_task_workflow.py`; run `just pin-research-blobs`. Acceptance: the test fails before the edit and passes after it; the attempt count is unchanged by the return.
  - Acceptance: see spec.md and plan.md

### U04 (T004) — 1h [standard]
- [ ] T004 (after T003, when real assignments have run) Inspect one statement run and one proof run and post the comment of FR-007.
  - Acceptance: see spec.md and plan.md
