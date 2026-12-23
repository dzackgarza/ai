# Repair contract: independent shared-memory cleanup candidates

## Defect and design basis

On rack, `scripts/shm-clean` treated an active descendant of a top-level directory as a reason to preserve every descendant. It discarded none of the unrelated expired children, leaving 3.8 GB in use. Its recursive expiry check also allowed ENAMETOOLONG from one `Path.lstat()` to abort the command. The evidence is `/tmp/opencode/repair2/rack-shm-clean.log` and `/tmp/opencode/repair2/rack-shm-children-clean.log`.

The behavior statement attached to the initial implementation in `9256979973a6729dc6c9ef9eb0491b72ca440995` selects expired entries or eligible expired direct children, preserves active paths, and uses the per-user trash. The request and the independently accepted design in run `a0d7782f` restore candidate-local selection within that contract. This repair adds no feature, entry point, configuration, dependency, direct-deletion path or live-state cleanup operation.

## Required behavior

- **R1 Dependency protection.** Preserve an active candidate and each ancestor needed to contain it. Do not extend that protection to unrelated descendants of an active ancestor. Evaluate each independent child using the existing process evidence.
- **R2 Mounted and other protected paths.** Preserve mounted candidates. Retain the existing exclusions for the per-user trash directory, symlinks, and paths owned by another UID. No active or mounted path may be deleted.
- **R3 Expiry.** A candidate is expired only when the existing recursive inspection establishes that every inspected entry is older than one day. Preserve recent candidates and allow independent expired children to proceed when the parent contains newer material.
- **R4 Inspection failure.** If expiry inspection raises `OSError`, including ENAMETOOLONG or a permission failure, treat expiry as unestablished for that candidate. Preserve it and continue cleanup of other candidates. Do not interpret an inspection failure as proof of expiry.
- **R5 Removal semantics.** Continue batching eligible candidates through `trash` and emptying through the existing per-user `trash-empty` invocation. Keep existing output and exit behavior for a successful pass.
- **R6 Ordinary delivery.** The direct `scripts/shm-clean` and existing `scripts/home-clean` caller use the same repaired source. Verification and delivery must not run cleanup against live `/dev/shm`, invoke an OpenMath cycle, or send OpenMath chat/wake operations.

## Acceptance

Run each unchanged exact selector once after implementation through the repository's 60-second focused recipe. The red checkpoint `d2969ddf6e4a061316d86107e3ade452900a4a8b` contains both regressions and is their only unfixed evidence boundary.

1. `just test-file scripts/tests/test_shm_clean.py ShmCleanTest.test_live_child_preserves_only_its_dependencies_and_recent_siblings`
   - Before repair: `/tmp/opencode/repair2/shm-live-red.log` records one test, exit 1, with the unrelated expired sibling retained.
   - After repair: the same fixture completes successfully. The expired sibling is absent. The open file, its required ancestors, mounted payload and recent payload retain their exact contents.
2. `just test-file scripts/tests/test_shm_clean.py ShmCleanTest.test_overlong_candidate_does_not_abort_other_cleanup`
   - Before repair: `/tmp/opencode/repair2/shm-overlong-red.log` records one test, exit 1, with `OSError` 36 escaping `Path.lstat()` at `shm-clean:29`.
   - After repair: the same fixture completes successfully. The separate expired entry is absent, while the overlong tree and recent payload remain.
3. Green evidence must be `/tmp/opencode/repair2/shm-live-green.log` and `/tmp/opencode/repair2/shm-overlong-green.log`, with each exact command, complete stdout/stderr, exit status and elapsed time.

The fixtures execute the unmodified production executable in a mount namespace with fixture-only `/dev/shm`, real process descriptors, bind mounts and trash commands. No mock or live cleanup may replace that boundary.

## Publication and rack delivery

The same tested repair revision must be published on `origin/main`. After publication, start the existing `production-sync.service` on rack and compare rack's resolved `scripts/shm-clean` blob with the delivered Git blob. This establishes source delivery without running rack cleanup. Existing rack crash and full-filesystem logs remain original-operation evidence; no new live failure is provoked.
