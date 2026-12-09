# Tasks: microagent stack

Under 50 changed lines apart from the lockfiles: T001 and T002 are one trivial commit each.

- [ ] **T001** Repeat the caller search on `bahamut` (FR-006), then remove the two dependencies, regenerate the lockfiles, delete `run-microagent` and correct the documents (FR-001 to FR-003). Acceptance: the three checks of `spec.md`, "Acceptance", hold.
- [ ] **T002** (when `control-plane#24` delivers the transcript command) Move the two OpenCode transcript scripts to it (FR-005). Acceptance: one real OpenCode session parses with the new command.
