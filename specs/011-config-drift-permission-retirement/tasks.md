<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks: configuration drift and permission retirement

- **Feature:** `011-config-drift-permission-retirement`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks: configuration drift and permission retirement
- **Deliverable:** Tasks: configuration drift and permission retirement
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 4h

### U01 (T001) — 1h [standard]
- [x] T001 The inventory of FR-001 is the table of `spec.md`, "Action for each item". Read `opencode debug agents` for the three agents of OD-2 and post the question on #31. Acceptance: the comment exists.
  - Acceptance: see spec.md and plan.md

### U02 (T002) — 1h [standard]
- [ ] T002 (after T001) Replace the class (a) paths (FR-002) and state the class (b) bindings at their owner (FR-003). Acceptance: the first check of `spec.md`, "Acceptance", holds; the portability checks of FR-006 pass in a temporary clone.
  - Acceptance: see spec.md and plan.md

### U03 (T003) — 1h [standard]
- [x] T003 (after T001) Delete the class (c) machinery with its docs and tests (FR-004, FR-005). Acceptance: the build and test recipes pass.
  - Acceptance: see spec.md and plan.md

### U04 (T004) — 1h [standard]
- [ ] T004 (after T002, T003) Run the host proof on `rack` and `bahamut` and record it on #31 (FR-007).
  - Acceptance: see spec.md and plan.md
