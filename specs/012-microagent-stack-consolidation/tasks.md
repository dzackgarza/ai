<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks: microagent stack

- **Feature:** `012-microagent-stack-consolidation`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks: microagent stack
- **Deliverable:** Tasks: microagent stack
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 2h

### U01 (T001) — 1h [standard]
- [x] T001 Repeat the caller search on `bahamut` (FR-006), then remove the two dependencies, regenerate the lockfiles, delete `run-microagent` and correct the documents (FR-001 to FR-003). Acceptance: the three checks of `spec.md`, "Acceptance", hold.
  - Acceptance: see spec.md and plan.md

### U02 (T002) — 1h [standard]
- [ ] T002 (when `control-plane#24` delivers the transcript command) Move the two OpenCode transcript scripts to it (FR-005). Acceptance: one real OpenCode session parses with the new command.
  - Acceptance: see spec.md and plan.md
