# Tasks: SearXNG resilience

`owner-sdd`, one commit per task. Changes of the deployment on `rack` need the owner for any `sudo` step.

- [ ] **T001** Write the measurement script (FR-001) as a `just` recipe and run it against the live deployment. Acceptance: the output classifies each enabled engine for each of the three queries.
- [ ] **T002** (after T001) Assess the alternatives of FR-004 with live requests. Acceptance: each has "adopt" or a reason with evidence.
- [ ] **T003** (after T001, T002) Set the engine defaults and the blocking and quota handling in the tracked SearXNG configuration and deploy it (FR-002, FR-003); write the operations notes (FR-005). Acceptance: the run of T001 with `braveapi` disabled has relevant results for each query.
- [ ] **T004** (after T003) Run the harness search of FR-006 and record it with both measurements on #1.
