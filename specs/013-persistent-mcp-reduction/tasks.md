# Tasks: persistent MCP reduction

`owner-sdd`, one commit per task.

- [ ] **T001** Confirm the inventory of `spec.md`, "Established facts", against the hosts and measure the baseline (FR-001, FR-002). Known defects to correct in T003: the stale `sdl-mcp` entries on `rack`, the old `improved-webtools` repository name, and editor servers on a host with no editor. Acceptance: each definition has its source, kind and, for a local process, its two measurements.
- [ ] **T002** (after T001) Run the six symbol operations through the current tool surface (FR-004). Acceptance: each has a real invocation and result, or a named gap.
- [ ] **T003** (after T001, T002) Correct the proposed decision table of `spec.md` from the measurements (FR-003), add the `projects` field to the sync with its test, and apply the table: `mcp/mcp-servers.yml`, the harness configs, the consumers and the tool-discovery text (FR-006); supply the replacement for each gap of T002. Acceptance: a new session on each host starts without the removed processes, and each kept tool answers one real call.
- [ ] **T004** (after T003) Repeat the measurement and post the comment on #2 (FR-007).
