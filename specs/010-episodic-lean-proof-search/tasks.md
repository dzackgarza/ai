<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks: episodic proof search

- **Feature:** `010-episodic-lean-proof-search`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks: episodic proof search
- **Deliverable:** Tasks: episodic proof search
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 5h

### U01 (T001) — 1h [standard]
- [ ] T001 Do the reading of FR-001; write the notes in `docs/episodic-proof-search.md`. Acceptance: the notes state what the basic agent keeps and what its validator checks, with section locators.
  - Acceptance: see spec.md and plan.md

### U02 (T002) — 1h [standard]
- [ ] T002 (after T001) Select the targets with the research programme's allocator (FR-004) and write the worker instructions for arm B (FR-002) as a text that a proof worker receives. Acceptance: each target has its statement run ID and budget recorded.
  - Acceptance: see spec.md and plan.md

### U03 (T003) — 1h [standard]
- [ ] T003 (after T002) Run both arms on each target and record the results (FR-004). Acceptance: the first and third checks of `spec.md`, "Acceptance", hold.
  - Acceptance: see spec.md and plan.md

### U04 (T004) — 1h [standard]
- [ ] T004 (after T003) Write the report and post the summary and the adoption question on #53 (FR-006, FR-007); run FR-005 when its condition holds.
  - Acceptance: see spec.md and plan.md

### U05 (T005) — 1h [standard]
- [ ] T005 (after the owner's decision to adopt) Edit `research-task.yml` and `speckit-implement` and run `just pin-research-blobs`.
  - Acceptance: see spec.md and plan.md
