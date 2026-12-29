<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks: SearXNG resilience

- **Feature:** `015-searxng-deployment-resilience`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks: SearXNG resilience
- **Deliverable:** Tasks: SearXNG resilience
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 4h

### U01 (T001) — 1h [standard]
- [x] T001 Write the measurement script (FR-001) as a `just` recipe and run it against the live deployment. The facts of `spec.md` are the baseline; the script exists for the later runs. Acceptance: the output classifies each enabled general engine for each of the three queries.
  - Acceptance: see spec.md and plan.md

### U02 (T002) — 1h [standard]
- [x] T002 (after T001) Assess the alternatives of FR-004 with live requests. Acceptance: each has "adopt", a deferral under FR-007 (measured only if T003 shows FR-002 fails without it), or a reason with evidence.
  - Acceptance: see spec.md and plan.md

### U03 (T003) — 1h [standard]
- [ ] T003 (after T001, T002) Take the candidates in the order of FR-007 (the merge is a Git merge, not the upstream update command); `mwmbl` is the first engine to measure; `bing` follows OD-1. Set the engine defaults and the blocking and quota handling in the host file `/etc/searxng/settings.yml` and deploy it (FR-002, FR-003); write the operations notes and add `deploy/rack/searxng.conf` (FR-005); remove the two SearXNG locations from `nginx.conf` of `ai` (Owners). Acceptance: the run of T001 with `braveapi` disabled has relevant default results for each query and at least two independent engines with relevant results for each query (FR-002); the notes state the FR-003 values, and the settings record shows `limiter: false` and no `suspended_times` override. Under OD-2 the task stays open.
  - Acceptance: see spec.md and plan.md

### U04 (T004) — 1h [standard]
- [ ] T004 (after T003) Run the harness search of FR-006 and record it with both measurements on #1.
  - Acceptance: see spec.md and plan.md
