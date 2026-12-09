# Tasks: episodic proof search

Research route. One commit per task.

- [ ] **T001** Do the reading and the replay of FR-001; write the notes in `docs/episodic-proof-search.md`. Acceptance: the notes state what the basic agent keeps and what its validator checks, with section locators.
- [ ] **T002** (after T001) Select the targets with the research programme's allocator (FR-004) and write the worker instructions for arm B (FR-002) as a text that a proof worker receives. Acceptance: each target has its statement run ID and budget recorded.
- [ ] **T003** (after T002) Run both arms on each target and record the results (FR-004). Acceptance: the first and third checks of `spec.md`, "Acceptance", hold.
- [ ] **T004** (after T003) Write the report and post the summary and the adoption question on #53 (FR-006, FR-007); run FR-005 when its condition holds.
- [ ] **T005** (after the owner's decision to adopt) Edit `research-task.yml` and `speckit-implement` and run `just pin-research-blobs`.
