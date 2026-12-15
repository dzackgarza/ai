# Tasks for [consolidate filesystem cleanup](https://github.com/dzackgarza/ai/issues/66)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: scripts/tests/test_home_clean.py, scripts/tests/test_reclaim.py, justfile, specs/000-feedback-loop/spec.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-007", "SC-002", "SC-004"]
    evidence = {"pending":"focused bounded cleanup recipe and policy fixtures"}
    goals = []
    description = "Add a bounded maintained cleanup test recipe using the repository feedback-loop pattern with exact case selection. Add disposable real process/filesystem fixtures for fresh versus expired ordinary worker-scratch and /dev/shm entries, live references, mounts and native Git registrations, while retaining the existing fresh .scratch build and fresh matching hourly home cases separately from one-day expiry. Update specs/000-feedback-loop/spec.md current-state inventory."
    acceptance = "The new bounded recipe runs one exact cleanup case at a time; the new worker and /dev/shm fresh-versus-expired and live-reference fixtures pass on the existing scripts; the existing home freshness/expiry and container cases remain reachable through the declared command."

### Unit 2: T002
Paths: scripts/cleanup.py, scripts/worker-scratch-clean, scripts/shm-clean, scripts/tests/test_home_clean.py, scripts/tests/test_reclaim.py
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-001", "FR-002", "FR-003", "FR-006", "SC-001", "SC-002", "SC-003"]
    evidence = {"pending":"focused worker and shm policy checks"}
    goals = []
    description = "Add the small importable cleanup module for process evidence, Git registration resolution/removal and trash batching/emptying, and migrate worker-scratch-clean and shm-clean to thin policy entry points. Keep worker and shm eligibility predicates, locks, scopes, mount/UID checks, compiler-output handling and reporting policy-local; delete their duplicated process walk, registration decoding and trash command construction."
    acceptance = "The T001 worker/shm fixtures and just test-reclaim ReclaimTest.test_hourly_cleanup_finds_abandoned_linked_work_without_a_final_dispatch and ReclaimTest.test_idle_builds_in_a_paused_worktree_are_reclaimed_without_removing_the_work pass through the shared module; both entry points keep their existing outputs and no duplicated process or trash construction remains in them."

### Unit 3: T003
Paths: scripts/cleanup.py, scripts/home-clean, scripts/worker-scratch-clean, scripts/shm-clean, scripts/tests/test_home_clean.py
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-002", "FR-003", "FR-004", "FR-005", "FR-008", "SC-001", "SC-003", "SC-004"]
    evidence = {"pending":"focused home and Sage cleanup checks"}
    goals = []
    description = "Migrate home-clean to the shared module while preserving its policy-specific age, mount/device, UID, nested checkout, cache signature, review-archive, temporary repository and trash behavior. Mount the shared module read-only in the Sage container invocation and fixture at the same import path, preserve rootless emptying and counts, and delete the remaining duplicated operations from home-clean."
    acceptance = "just test-home-clean passes one case at a time for HomeCleanTest.test_home_recipe_preserves_recently_used_project_cache, test_home_recipe_expires_inactive_temporary_checkouts, test_cleanup_policies_retain_and_expire_at_their_own_boundaries and test_sage_cleanup; the Sage container uses the mounted shared module; only one implementation of process evidence, Git registration handling and trash construction remains across the three entry points."
<!-- itree-task-document:v1:end -->
