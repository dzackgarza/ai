# Tasks: microagent stack

`owner-sdd`, one commit per task.

- [ ] **T001** Build the caller inventory of FR-001. Acceptance: each of the seven projects has its callers or "no caller in the searched files", with the search command.
- [ ] **T002** (after T001) Delete the dead callers and the plugin references with their manifest and lock entries (FR-002, FR-005). Acceptance: `just install` and the build recipes succeed.
- [ ] **T003** (after T001) For each live caller: save its present output, move it to its current owner with the prompt content that it needs (FR-003, FR-004), and compare. Acceptance: the output contract is the same; the first two checks of `spec.md`, "Acceptance", hold.
- [ ] **T004** (after T002, T003) Run the proof of FR-007 on both hosts and record it on #52.
- [ ] **T005** (when control-plane#24 delivers the transcript command) Move the two OpenCode transcript scripts to it (FR-006). Acceptance: one real OpenCode session parses with the new command.
