# Tasks: configuration drift and permission retirement

`owner-sdd`, one commit per task.

- [ ] **T001** Give each item of `spec.md`, "Established facts", its class (FR-001), add any hit of `rg "/home/dzack"` over tracked files that the list lacks, and read the effective config of the running harness for each permission item. Acceptance: each item has a class; the table is in the commit body of T002.
- [ ] **T002** (after T001) Replace the class (a) paths (FR-002) and state the class (b) bindings at their owner (FR-003). Acceptance: the first check of `spec.md`, "Acceptance", holds; the portability checks of FR-006 pass in a temporary clone.
- [ ] **T003** (after T001) Delete the class (c) machinery with its docs and tests (FR-004, FR-005). Post the question of OD-2 with the `opencode debug agents` output. Acceptance: the build and test recipes pass.
- [ ] **T004** (after T002, T003) Run the host proof on `rack` and `bahamut` and record it on #31 (FR-007).
