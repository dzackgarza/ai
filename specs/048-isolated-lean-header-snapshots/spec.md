# Feature Specification: Evaluate isolated Lean header snapshots for repeated proof attempts

**Feature Directory**: `specs/048-isolated-lean-header-snapshots`

**Issue**: [dzackgarza/ai#116](https://github.com/dzackgarza/ai/issues/116)

**Status**: Draft

**Input**: Issue #116 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Repeated isolated Lean scratch candidates against an unchanged imported environment may pay large import/elaboration initialization costs. Stock Lean's experimental `--incr-header-save`/`--incr-load` can share a header-only imported environment with dependency sidecars. The upstream leansnap demonstrator has correctness limitations identified by inspection: sorting -D arguments causes exact key collisions for repeated option assignments with different last values; stat metadata does not establish dependency byte identity under same-size mtime-restoring rewrites/changed Lake sidecars; and a shared .tmp filename/three separate replacements are not an atomic/serialized publication for concurrent writers. Current Lean upstream has changed to v4.37.0-rc2 with parallel safe/unsafe region reads and patched modules; the historical performance results must be remeasured. Sharing only an imported header must not weaken proof-state independence or replace authoritative acceptance.

## User Scenarios & Testing

### User Story 1 - Validate whether repeated scratch checks are a real bottleneck and share only an immutable imported header (Priority: P1)

**Independent Test**: Inspect current LSP/REPL and Lean optimizations first; if needed adapt official header snapshot with immutable resolved dependency closure and one trusted producer.

**Acceptance Scenarios**:

1. Given repeated genuinely independent scratch checks against the same resolved imported environment, When the worker uses a header snapshot, Then the lookup key distinguishes effective option order/configuration, verifies actual dependency closure identity (not just inode/mtime/Git), enforces a single producer/immutable publication and falls back to ordinary Lean on any mismatch/failure/unavailable flag.
2. Given a candidate containing tentative statements/assumptions/local proof state/another worker's findings, Then only the header is shared, scratch bodies/worktrees stay separate, and disk use is scoped to the actual common header/version.

### User Story 2 - Preserve authoritative uncached proof/Comparator acceptance (Priority: P1)

**Independent Test**: Compare ordinary workflow/persistent tools/snapshots on real formalization assignments with fixed goals/budgets and adversarial controls.

**Acceptance Scenarios**:

1. Given a final candidate, Then native target, reduction checks, independent semantic review, permitted-axiom policy and paranoid Comparator use uncached authoritative evidence from the actual candidate/dependencies.
2. Given changed imported declarations, reordered/repeated options, changed worktree resolution or concurrent generation, Then the cache is rejected or safe and the control behaves correctly; timing/workflow tests alone do not establish research efficacy.

### Edge Cases

- The released leansnap wrapper is a demonstrator, not a trusted proof checker; do not use it unchanged.
- The snapshot bundle (~322MB) is machine-dependent and does not accelerate ordinary interactive editor/Lake builds; the lazy-parts fork combination failed in the report.
- An exact -D key collision occurs for [autoImplicit=false, true] vs [true, false] due to sorting; options can load from header and override command line.
- Changed dependencies may occur after validation; restrict sharing to immutable resolved artifact closure and reject concurrent mutable cache population.

## Requirements

- **FR-001**: Read the full paper/release/evidence-audit and inspect current native incremental/LSP/REPL implementations before selecting an integration; establish whether repeated cold candidate checks are an actual bottleneck in real runs.
- **FR-002**: Reproduce the pertinent header snapshot method on the current pinned Lean/Mathlib environment (not a downgrade/fork headline), measuring snapshot construction, memory, disk, invalidation and failed checks as well as warm timing; include modified-option, changed-dependency, worktree-resolution and concurrent-generation controls.
- **FR-003**: On real difficult existing mathematical formalization assignments with identical fixed goals/budgets/independent review, compare ordinary workflow, persistent tooling and isolated header snapshots; a useful outcome completes the original result or materially improves the route under the same budget; timing/unit tests alone are not efficacy.
- **FR-004**: For any adapted tool, use an immutable read-only dependency closure and one trusted producer, preserve effective option/order/configuration and actual dependency identity, fall back to ordinary Lean on uncertainty, share only header not proof state/bodies/findings, and scope disk use to the common header/version.
- **FR-005**: Preserve final target, reduction checks, semantic review, permitted-axiom policy and uncached paranoid Comparator evidence; integrate only the simplest warranted existing tool/skill/recipe via Spec Kit or record the substantive comparative finding if existing tools suffice; no new verification trust root, compulsory stage or speculative infrastructure; preserve proof artifacts at owner. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: Current pinned environment/LSP bottleneck and snapshot controls (including option collision/dependency identity/concurrency) are measured or resolved on actual toolchain.
- **SC-002**: Real formalization comparison records complete original result/route improvement under fixed budgets with authoritative Comparator/verification on the final candidate.
- **SC-003**: Any integration preserves trust/independence and stays in existing tool/skill/recipe ownership; otherwise a substantive finding is recorded.

## Assumptions

- Current upstream Lean/LSP/REPL and existing scripts `lean_actions.py`/Comparator remain authoritative.
- Author-reported timings are engineering measurements, not evidence of more solved theorems or autonomous proof discovery.
