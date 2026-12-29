<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks for consolidate filesystem cleanup (dzackgarza/ai#66)

- **Feature:** `019-filesystem-cleanup-consolidation`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks for consolidate filesystem cleanup
- **Deliverable:** Tasks for consolidate filesystem cleanup
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 3h

### U01 (T001) — 1h [standard]
Paths: scripts/tests/test_home_clean.py, scripts/tests/test_reclaim.py, justfile, specs/000-feedback-loop/spec.md
- [ ] T001 Add a bounded maintained cleanup test recipe using the repository feedback-loop pattern with exact case selection. Add disposable real process/filesystem fixtures for fresh versus expired ordinary worker-scratch and /dev/shm entries, live references, mounts and native Git registrations, while retaining the existing fresh .scratch build and fresh matching hourly home cases separately from one-day expiry. Update specs/000-feedback-loop/spec.md current-state inventory.
  - Acceptance: The new bounded recipe runs one exact cleanup case at a time; the new worker and /dev/shm fresh-versus-expired and live-reference fixtures pass on the existing scripts; the existing home freshness/expiry and container cases remain reachable through the declared command.

### U02 (T002) — 1h [standard]
Paths: scripts/cleanup.py, scripts/worker-scratch-clean, scripts/shm-clean, scripts/tests/test_home_clean.py, scripts/tests/test_reclaim.py
- [ ] T002 Add the small importable cleanup module for process evidence, Git registration resolution/removal and trash batching/emptying, and migrate worker-scratch-clean and shm-clean to thin policy entry points. Keep worker and shm eligibility predicates, locks, scopes, mount/UID checks, compiler-output handling and reporting policy-local; delete their duplicated process walk, registration decoding and trash command construction. *(after: T001)*
  - Acceptance: The T001 worker/shm fixtures and just test-reclaim ReclaimTest.test_hourly_cleanup_finds_abandoned_linked_work_without_a_final_dispatch and ReclaimTest.test_idle_builds_in_a_paused_worktree_are_reclaimed_without_removing_the_work pass through the shared module; both entry points keep their existing outputs and no duplicated process or trash construction remains in them.

### U03 (T003) — 1h [standard]
Paths: scripts/cleanup.py, scripts/home-clean, scripts/worker-scratch-clean, scripts/shm-clean, scripts/tests/test_home_clean.py
- [ ] T003 Migrate home-clean to the shared module while preserving its policy-specific age, mount/device, UID, nested checkout, cache signature, review-archive, temporary repository and trash behavior. Mount the shared module read-only in the Sage container invocation and fixture at the same import path, preserve rootless emptying and counts, and delete the remaining duplicated operations from home-clean. *(after: T002)*
  - Acceptance: just test-home-clean passes one case at a time for HomeCleanTest.test_home_recipe_preserves_recently_used_project_cache, test_home_recipe_expires_inactive_temporary_checkouts, test_cleanup_policies_retain_and_expire_at_their_own_boundaries and test_sage_cleanup; the Sage container uses the mounted shared module; only one implementation of process evidence, Git registration handling and trash construction remains across the three entry points.
