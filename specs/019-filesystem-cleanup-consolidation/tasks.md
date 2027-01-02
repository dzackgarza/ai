# Tasks for consolidate filesystem cleanup [dzackgarza/ai#66](https://github.com/dzackgarza/ai/issues/66)
<!-- GENERATED FROM plan.json — DO NOT EDIT -->

- **Feature:** `019-filesystem-cleanup-consolidation`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks for consolidate filesystem cleanup
Deliverable: Tasks for consolidate filesystem cleanup
Inspect: see plan.md
Acceptance: just test

### Unit U01: T001
Paths: scripts/tests/test_home_clean.py, scripts/tests/test_reclaim.py, justfile, specs/000-feedback-loop/spec.md
Budget: 1h
Agent: standard
#### T001 · open

Add a bounded maintained cleanup test recipe using the repository feedback-loop pattern with exact case selection. Add disposable real process/filesystem fixtures for fresh versus expired ordinary worker-scratch and /dev/shm entries, live references, mounts and native Git registrations, while retaining the existing fresh .scratch build and fresh matching hourly home cases separately from one-day expiry. Update specs/000-feedback-loop/spec.md current-state inventory.

Acceptance: The new bounded recipe runs one exact cleanup case at a time; the new worker and /dev/shm fresh-versus-expired and live-reference fixtures pass on the existing scripts; the existing home freshness/expiry and container cases remain reachable through the declared command.
Evidence: focused bounded cleanup recipe and policy fixtures
Requirements: FR-007, SC-002, SC-004

### Unit U02: T002
Paths: scripts/cleanup.py, scripts/worker-scratch-clean, scripts/shm-clean, scripts/tests/test_home_clean.py, scripts/tests/test_reclaim.py
Budget: 1h
Agent: standard
#### T002 · open

Add the small importable cleanup module for process evidence, Git registration resolution/removal and batched removal, and migrate worker-scratch-clean and shm-clean to thin policy entry points. Keep worker and shm eligibility predicates, locks, scopes, mount/UID checks, compiler-output handling and reporting policy-local; delete their duplicated process walk, registration decoding and removal command construction.

Acceptance: The T001 worker/shm fixtures and just test-reclaim ReclaimTest.test_hourly_cleanup_finds_abandoned_linked_work_without_a_final_dispatch and ReclaimTest.test_idle_builds_in_a_paused_worktree_are_reclaimed_without_removing_the_work pass through the shared module; both entry points keep their existing outputs and no duplicated process or removal command construction remains in them.
Evidence: focused worker and shm policy checks
Requirements: FR-001, FR-002, FR-003, FR-006, SC-001, SC-002, SC-003
Requires: T001

### Unit U03: T003
Paths: scripts/cleanup.py, scripts/home-clean, scripts/worker-scratch-clean, scripts/shm-clean, scripts/tests/test_home_clean.py
Budget: 1h
Agent: standard
#### T003 · open

Migrate home-clean to the shared module while preserving its policy-specific age, mount/device, UID, nested checkout, cache signature, review-archive, temporary repository and direct removal behavior. Mount the shared module read-only in the Sage container invocation and fixture at the same import path, preserve rootless emptying and counts, and delete the remaining duplicated operations from home-clean.

Acceptance: just test-home-clean passes one case at a time for HomeCleanTest.test_home_recipe_preserves_recently_used_project_cache, test_home_recipe_expires_inactive_temporary_checkouts, test_cleanup_policies_retain_and_expire_at_their_own_boundaries and test_sage_cleanup; the Sage container uses the mounted shared module; only one implementation of process evidence, Git registration handling and removal command construction remains across the three entry points.
Evidence: focused home and Sage cleanup checks
Requirements: FR-002, FR-003, FR-004, FR-005, FR-008, SC-001, SC-003, SC-004
Requires: T002
