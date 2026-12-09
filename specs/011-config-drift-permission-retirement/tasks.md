# Tasks: configuration drift and permission retirement

`owner-sdd`, one commit per task.

- [ ] **T001** Build the inventory of FR-001 (`rg` over tracked files, then the caller of each hit; the effective config of the running harness for each permission item). Acceptance: each hit has a class; the table is in the commit body of T002.
- [ ] **T002** (after T001) Replace the class (a) paths (FR-002) and state the class (b) bindings at their owner (FR-003). Acceptance: the first check of `spec.md`, "Acceptance", holds; the portability checks of FR-006 pass in a temporary clone.
- [ ] **T003** (after T001) Delete the class (c) machinery with its docs and tests (FR-004, FR-005). Acceptance: the build and test recipes pass; the read-only agent is still refused a write.
- [ ] **T004** (after T002, T003) Run the host proof on `rack` and `bahamut` and record it on #31 (FR-007).
