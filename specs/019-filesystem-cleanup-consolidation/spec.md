# Feature Specification: One filesystem cleanup implementation with policy-local entry points

**Feature Directory**: `specs/019-filesystem-cleanup-consolidation`

**Issue**: [dzackgarza/ai#66](https://github.com/dzackgarza/ai/issues/66)

**Status**: Draft

**Input**: Issue #66, its specification-analysis comment (AI-066-AGE-01 and AI-066-TEST-02), and the current `scripts/home-clean`, `scripts/worker-scratch-clean`, `scripts/shm-clean`, `scripts/tests/test_home_clean.py`, `scripts/tests/test_reclaim.py` and `home-justfile`.

## Problem and design rationale

The three cleanup scripts independently walk `/proc`, resolve process paths, decode Git worktree registrations, validate backlinks and locks, check mounts/owners, and construct removal commands. Their policies differ, but the shared operations are duplicated. `home-clean` also dispatches the worker and `/dev/shm` policies and runs inside the Sage container, while `worker-scratch-clean` and `shm-clean` have separate age, mount, UID and evidence semantics.

The target is one small importable cleanup module alongside the scripts with three explicitly named policy entry functions. Thin executable paths and `home-justfile clean` remain. Shared operations own process-inventory projection, Git registration resolution and batched removal; each policy keeps its own eligibility predicates and ordering where behavior actually differs. The existing cleanup capabilities and failure semantics remain; deletion of duplicated machinery is part of acceptance.

## User Scenarios & Testing

### User Story 1 - Each cleanup path keeps its own policy through one implementation (Priority: P1)

A maintainer runs `just --justfile ~/ai/home-justfile clean`, `scripts/worker-scratch-clean` or `scripts/shm-clean`. Each entry point selects its existing policy and evidence sources, performs the same deletion and preservation behavior, and uses one shared implementation for common operations.

**Independent Test**: The focused cleanup recipe runs the existing host/filesystem cases and the new fresh-versus-expired policy discriminator one case at a time.

**Acceptance Scenarios**:

1. **Given** a fresh `.scratch` build worktree and a fresh matching `hourly-issue-*` checkout under home, **When** the home cleanup runs, **Then** both are removed with their Git registrations as the current fixture requires. The age-independent home cases remain distinct from the one-day home and `/dev/shm` expiry cases.
2. **Given** fresh and expired ordinary worker-scratch entries, a fresh and expired `/dev/shm` entry, live process references and a mount boundary, **When** each policy runs in a disposable fixture, **Then** only its own expired/unused entries are removed and live or mounted entries are kept.
3. **Given** the Sage-mode container fixture, **When** `home-clean --sage` runs with the read-only mounted shared module, **Then** the existing temporary download/metadata/cache/object behavior works without a copied second implementation.
4. **Given** a script change, **When** a maintainer runs the declared focused recipe, **Then** the cleanup suite is reachable through a bounded maintained command rather than only a manual run.

### Edge Cases

- Permission errors, rootless UID/device checks, locked worktrees, nested worktrees, temporary bare repositories, cache signatures, review archive equality, process arguments and open/mapped paths retain their distinct existing handling.
- Worker cleanup keeps its lock/serialization and exit/reporting behavior; shm keeps its batched removal.
- The home policy keeps immediate deletion of eligible known caches, repository `.scratch` entries and matching hourly checkouts while other home/shm age rules stay one day.
- The Sage container invocation and test fixture must mount the shared module; copying it into a second source path is not accepted.

## Requirements

- **FR-001**: Add one small importable cleanup implementation located alongside the existing scripts. It MUST provide process-inventory handling (cwd, exe, fd, mapped files, absolute command arguments and permission-error semantics), a single Git worktree registration resolver/removal sequence (lock/backlink/identity/removal) and one direct removal implementation with explicit namespace selection.
- **FR-002**: Keep three explicit policy entry functions for home/Sage, worker scratch and shared memory, selected by their existing entry points. Keep eligibility predicates policy-local where they differ: age, mount/device, nested checkout, owner, exclusions, cache signature, archive equality and current process evidence. Do not add a generic rule engine, daemon, new framework or fallback implementation.
- **FR-003**: Reuse existing `pathlib`, `os`, Git, `find`, `lsof` and `rm`. Preserve per-policy lock and cleanup ordering, exit status and reporting. Delete the duplicated process walk, registration decoding and removal command construction from the scripts.
- **FR-004**: Preserve the Sage mode's use of the same shared module inside the container, including dependency availability in the mounted/read-only fixture; update the container invocation and test mount so no second copy exists.
- **FR-005**: Preserve all existing cleanup capabilities: one-hour worker-scratch expiry and three-day managed worktree expiry, one-day home and `/dev/shm` expiry, age-independent home cache/scratch/hourly cases, preserved/playwright exclusions, UID/device/mount restrictions, command arguments, open/mapped paths and lsof, locked/nested worktrees, temporary bare repositories, cache signatures and access time, verified review archive matching, Sage temporary downloads/metadata and safe packing, package-cache pruning, removal in the rootless user namespace and per-command counts.
- **FR-006**: Add disposable real process/filesystem fixtures comparing worker and `/dev/shm` results at their policy boundaries, including live references, mounts, fresh versus expired entries and native Git registrations. Retain the existing real host and read-only container cleanup tests. Do not invoke cleanup against live user data.
- **FR-007**: Make the cleanup suite reachable through a maintained bounded test recipe using the repository feedback-loop mechanism, with the real host and container fixtures; if new fixtures are in a separate file, include them in the same declared acceptance boundary. Record the recipe and current state in `specs/000-feedback-loop/spec.md`.
- **FR-008**: The end state has one owned implementation for process evidence, worktree registration handling and direct removal, no duplicated shell-command construction for those operations, and no new runtime dependency. Issue #60 disk-measurement correctness and #2 MCP scope stay separate.

## Success Criteria

- **SC-001**: All existing host/container cleanup behaviors pass through the shared implementation and the declared focused recipe.
- **SC-002**: The new worker/shm fresh-versus-expired, live-reference and mount fixtures pass at their policy boundaries.
- **SC-003**: The site has one implementation of process evidence, Git registration handling and removal command construction; no old copies remain in the three scripts.
- **SC-004**: A maintainer can run the bounded cleanup acceptance command through the repository feedback-loop route.

## Assumptions

- The three existing executable names and `home-justfile clean` remain the public entry points.
- The Sage container image and read-only mount can include one extra read-only file path for the shared module; no new package is added.
