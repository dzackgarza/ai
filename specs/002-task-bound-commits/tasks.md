# Tasks: task-bound commits

`owner-sdd`, one commit per unit. Tests run the real helper and hook in a temporary Git repository.

### Unit 1: T001
Paths: opencode/skills/speckit-tasks/**, spec-kit/workflows/owner-sdd.yml, spec-kit/workflows/README.md

- [x] **T001** State the unit form of FR-001 in the `speckit-tasks` skill, the `tasks` gate and the runbook. Acceptance: the workflow parser test passes.

### Unit 2: T002, T003
Paths: scripts/speckit-flow, spec-kit/workflows/git-stage.py, spec-kit/workflows/owner-sdd.yml, spec-kit/workflows/README.md, scripts/tests/**

- [x] **T002** Test first: a temporary repository with two units, another agent's staged file and a remote that moves before the second push; assert the refusals and the records of FR-002 to FR-005 and FR-010's `tasks.md` rule. Acceptance: the test fails on the present helper for the stated reason.
- [x] **T003** Implement `speckit-flow bind`, the commit check, the listed-file commit, `units.jsonl` and the merge without a clean index (FR-002 to FR-005, FR-010, Defaults); the `execute` gate tells the agent to bind and to list its files; the runbook section "Native Git checkpoints" states the same. Acceptance: the test of T002 passes; a red-regression commit still passes (FR-006).

### Unit 3: T004
Paths: spec-kit/workflows/git-stage.py, scripts/tests/**

- [ ] **T004** The hook accepts the two commits of FR-007 and their push ("Own pushes" default) in an enrolled repository; the push refusal names `SPECKIT_TRIVIAL=1 git push`; test each. Acceptance: the tests pass, and a raw commit and a raw push with no run are still refused.

### Unit 4: T005
Paths: spec-kit/workflows/README.md, AGENTS.md, justfile

- [ ] **T005** (after Units 1 to 3) Enroll `~/ai` (FR-008) and land a real two-unit assignment as the demonstration of "Acceptance", first item. Record both SHAs and the remote readback on #50.

### Unit 5: T006
Paths: (none in this repository)

- [ ] **T006** Reproduce the headless publication failure in chat-on-steroids (FR-009) and record the result on #50. Acceptance: the reproduction shows that the failure no longer occurs, or the chat-on-steroids bug run lands the repair (the push gate checks and does not install; `install` succeeds headless; QC and authorization stay on); its SHAs are recorded on #50.
