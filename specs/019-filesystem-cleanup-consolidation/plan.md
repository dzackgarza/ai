# Plan: One filesystem cleanup implementation with policy-local entry points

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- New `scripts/cleanup.py`: the single importable implementation of process-inventory gathering (including command arguments, cwd/exe/fd/maps and permission semantics), Git registration resolution/removal (lock, backlink, identity, removal) and batched removal. It exposes three policy entry functions.
- `scripts/worker-scratch-clean`: becomes a thin executable entry point for the worker policy, preserving its state directory, lock, scopes, mount checks, compiler-output reclamation, compatibility checks and reporting.
- `scripts/shm-clean`: becomes a thin executable entry point for the shared-memory policy, preserving `/dev/shm`, UID, active-path, expired-child and batched removal.
- `scripts/home-clean`: becomes a thin executable policy entry point and Sage dispatcher, using the shared module; its Sage container command mounts the module read-only into the same path used by the host script. Remove the duplicated process walk, registration resolver/remover and removal command construction.
- `scripts/tests/test_home_clean.py`, `scripts/tests/test_reclaim.py`, `justfile`, `specs/000-feedback-loop/spec.md`: add the fresh-versus-expired ordinary worker/shm cases, live-reference/mount fixtures, bounded focused recipe and feedback-loop inventory update. Keep the existing real host and read-only container cleanup cases.

## Design decisions

- The shared module owns operations, not cleanup policy. Home remains the dispatcher for its own policy and, on the host, calls the worker and shm policy functions directly only if subprocess failure/isolation semantics stay equivalent; thin subprocess entry points are acceptable where they preserve existing failure behavior.
- Home's fresh `.scratch` build and fresh matching hourly checkout behavior stays age-independent; worker scratch keeps its one-hour expiry, managed worktrees expire after three days of inactivity, while the one-day home expiry and `/dev/shm` expiry stay separate (AI-066-AGE-01). Do not replace all policies with one uniform TTL.
- The Sage fixture mounts `scripts/cleanup.py` at the same Python import path; no copied module is added to the image or fixture.

## Test boundary

The focused commands use real temporary directories, real Git worktrees/registrations and the existing read-only container fixture. One case per invocation:

- `just test-home-clean HomeCleanTest.test_home_recipe_preserves_recently_used_project_cache`
- `just test-home-clean HomeCleanTest.test_home_recipe_expires_inactive_temporary_checkouts`
- `just test-home-clean HomeCleanTest.test_cleanup_policies_retain_and_expire_at_their_own_boundaries`
- `just test-home-clean HomeCleanTest.test_sage_cleanup`
- `just test-reclaim ReclaimTest.test_hourly_cleanup_finds_abandoned_linked_work_without_a_final_dispatch`

The test recipe gets the repository's standard bounded pattern; its container case uses the existing image and mount, with any preparation separate from the focused bound. New worker/shm fixtures use disposable paths only.

## Order

T001 adds the missing focused recipe and new policy-boundary characterization fixtures, including the age-independent home cases separately from worker/shm expiry. T002 introduces `scripts/cleanup.py` and migrates the worker and shm entry points. T003 migrates the home/Sage path, updates the container mount and deletes the duplicated operations. Each unit keeps the full cleanup behavior passing after it lands.
