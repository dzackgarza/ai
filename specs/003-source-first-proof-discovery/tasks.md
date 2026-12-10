# Tasks: source-first proof discovery

One commit per task. T001 is skill prose; T002 and T003 edit workflow definitions.

- [x] **T001** Write the section "Proof discovery" in `opencode/skills/mathematics/research/research.md` (FR-001). Acceptance: the six actions are present; the skill-link check passes.
- [x] **T002** (after T001) Point `formalize-statement` (`research-plan.yml`) and `scout` (`research-task.yml`) to the section (FR-002, FR-003); run `just pin-research-blobs`. Acceptance: the parser test passes.
- [x] **T003** (after T002) Add the return to scouting at `diagnose-attempt` (FR-004) with its test in `scripts/tests/test_research_task_workflow.py`; run `just pin-research-blobs`. Acceptance: the test fails before the edit and passes after it; the attempt count is unchanged by the return.
- [ ] **T004** (after T003, when real assignments have run) Inspect one statement run and one proof run and post the comment of FR-007.
