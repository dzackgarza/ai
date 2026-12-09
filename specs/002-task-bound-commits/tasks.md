# Tasks: task-bound commits

`owner-sdd`, one commit per unit. Tests run the real helper and hook in a temporary Git repository.

### Unit 1: T001
Paths: opencode/skills/speckit-tasks/**, spec-kit/workflows/owner-sdd.yml, spec-kit/workflows/README.md

- [ ] **T001** State the unit form of FR-001 in the `speckit-tasks` skill, the `tasks` gate and the runbook. Acceptance: the workflow parser test passes.

### Unit 2: T002, T003
Paths: scripts/speckit-flow, spec-kit/workflows/git-stage.py, spec-kit/workflows/owner-sdd.yml, scripts/tests/**

- [ ] **T002** Test first: a temporary repository with two units; assert the refusals and the records of FR-002 to FR-005. Acceptance: the test fails on the present helper for the stated reason.
- [ ] **T003** Implement `speckit-flow bind`, the commit check, the path-limited commit, `units.jsonl` and the push check (FR-002 to FR-005); the `execute` gate tells the agent to bind. Acceptance: the test of T002 passes; a red-regression commit still passes (FR-006).

### Unit 3: T004
Paths: scripts/git-hooks/**, scripts/tests/**

- [ ] **T004** The hook accepts the two commits of FR-007 in an enrolled repository; test both. Acceptance: both tests pass, and a raw commit with no run is still refused.

### Unit 4: T005
Paths: spec-kit/workflows/README.md, AGENTS.md

- [ ] **T005** (after Units 1 to 3) Enroll `~/ai` (FR-008) and land a real two-unit assignment as the demonstration of "Acceptance", first item. Record both SHAs and the remote readback on #50.

### Unit 5: T006
Paths: (none in this repository)

- [ ] **T006** Reproduce the headless publication failure in chat-on-steroids (FR-009) and record the result on #50; open the bug run there when it still occurs.
