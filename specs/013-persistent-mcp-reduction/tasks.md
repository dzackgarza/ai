<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks: persistent MCP reduction

- **Feature:** `013-persistent-mcp-reduction`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks: persistent MCP reduction
- **Deliverable:** Tasks: persistent MCP reduction
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 4h

### U01 (T001) — 1h [standard]
- [x] T001 The inventory of FR-001 is `spec.md`, "Established facts". Measure the baseline (FR-002). Known defects to correct in T003: the stale `sdl-mcp` entries on `rack`, the old `improved-webtools` repository name, and editor servers on a host with no editor. Acceptance: each local process has its two measurements.
  - Acceptance: see spec.md and plan.md

### U02 (T002) — 1h [standard]
- [x] T002 (after T001) Run the six symbol operations through the current tool surface (FR-004). Acceptance: each has a real invocation and result, or a named gap.
  - Acceptance: see spec.md and plan.md

### U03 (T003) — 1h [standard]
- [ ] T003 (after T001, T002) Add the `projects` field to the sync with its test, and apply the table: `mcp/mcp-servers.yml`, the harness configs, the consumers and the tool-discovery text (FR-006); supply the replacement for each gap of T002. Acceptance: a new session on each host starts without the removed processes, and each kept tool answers one real call.
  - Acceptance: see spec.md and plan.md

### U04 (T004) — 1h [standard]
- [ ] T004 (after T003) Repeat the measurement and post the comment on #2 (FR-007).
  - Acceptance: see spec.md and plan.md
