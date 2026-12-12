# Feature Specification: Development feedback loop

**Feature Branch**: `000-feedback-loop`
**Created**: 2026-12-12
**Status**: Draft (records the measured current state; unmet requirements are marked)
**Input**: The constitution defaults in
[spec-kit/workflows/README.md](../../spec-kit/workflows/README.md) (feedback-loop
specification, feedback cadence, logging, timing history) applied to this
repository's `justfile` and test files.

This is the one specification of how a change to this repository is exercised
while it is being made, and the only one that states timing.

## Current state (measured at 9b1a011)

Focused recipes (public unless marked), one per tested area:

| Recipe | Runs | Bound |
| --- | --- | --- |
| `test-skill-cli case=""` | `opencode/skill-cli` `tests/test_cli.py` through `ai-test-focus --runner pytest` | shared 60 s focused bound |
| `test-task-bound-commits case=""` | `scripts/tests/test_task_bound_commits.py` | `timeout --kill-after=5s 60s` |
| `test-tmux-opencode-restore` | `opencode/scripts/tests/test_tmux_opencode_restore.py` | 60 s |
| `test-fallback-runtime` | one case of `test_rate_limit_fallback_runtime.py` | 60 s |
| `test-lit-search` | `opencode/scripts/tests/test_lit_search.py` | 60 s |
| `test-speckit-recovery case=…` | `scripts/tests/test_owner_sdd_gate_options.py` | none |
| `test-research-task-workflow case=""` | `scripts/tests/test_research_task_workflow.py` | none |
| `test-openmath-orchestrator`, `test-openmath-allocate`, `test-openmath-disk-due`, `test-disk-repair`, `test-reclaim` (`case=""`) | the matching `scripts/tests/test_*.py` | none |
| `test-lean-reduction`, `test-research-premises` | the matching `scripts/tests/test_*.py` | none |
| `test-searxng-measure case=""` | `scripts/tests/test_searxng_measure.py` | none |
| `test-stop-hooks case=""` | `scripts/tests/test_stop_hooks.py` | none |
| `test-speckit-flow` (private) | `spec-kit/workflows/test_owner_sdd.py` | none |

`scripts/tests/test_home_clean.py`, `test_own_commits.py` and
`test_sync_mcp_projects.py` have no recipe.

Checkpoint and CI recipes (private):

| Recipe | Runs |
| --- | --- |
| `test-commit` | `check-plan-task-dirs`, then `ai-review-ci local-check --scope staged` |
| `test-push` | `build-config` (`uv run … opencode/scripts/build_config.py`), then `ai-review-ci local-check --scope push` |
| `test` | Markdown entrypoint checks, skill WikiLink and front-matter checks, the skill CLI tests, `test_rate_limit_fallback.py` |
| `test-ci` | `build`, `check-plan-task-dirs`, `test`, then `ci-triage.py docs-and-configs` with Python lint, TypeScript lint and mypy as caller checks |

The repository has no `.github/workflows`: no workflow runs `test-ci`, on push
or otherwise.

## User Scenarios & Testing

### User Story 1 - Exercise one area while editing (Priority: P1)

A contributor changing one script runs the recipe for its test file, or one
case of it, and gets a bounded pass/fail answer with a log.

**Independent Test**: `just test-task-bound-commits <case>` runs one case and
is killed after 60 s if it hangs.

### User Story 2 - Hooks gate only what is leaving (Priority: P1)

**Independent Test**: stage a Python file with a syntax error and run
`just test-commit`; the commit tier rejects it naming the file.

### User Story 3 - The complete checks run at a declared boundary (Priority: P1)

**Independent Test**: push a commit to `main` that breaks a skill's front
matter; a workflow run on that commit fails.

## Requirements

- **FR-001**: Every focused recipe MUST have a process bound. *Current state:
  partly met; 5 of the 17 focused recipes are bounded at 60 s (four by
  `timeout`, one by `ai-test-focus`); the other 12 have no bound.*
- **FR-002**: Every test file MUST be reachable from a focused recipe or the
  complete checks. *Current state: not met for `test_home_clean.py`,
  `test_own_commits.py` and `test_sync_mcp_projects.py`.*
- **FR-003**: `test-commit` and `test-push` MUST NOT run builds or installs
  (Feedback cadence). *Current state: `test-commit` met; `test-push` not met:
  it runs `build-config`, which compiles the OpenCode config under `uv run`.*
- **FR-004**: The complete checks (`test-ci`) MUST run at a declared CI
  boundary for every change to `main`. *Current state: not met; there is no
  workflow, and `test` covers only the skill CLI tests and
  `test_rate_limit_fallback.py` among the test files.*
- **FR-005**: Each focused run MUST keep a durable log and timing record
  (Logging, Timing history). *Current state: met only for `test-skill-cli`,
  through `ai-test-focus`, whose logs are kept under the Git common
  directory; the other recipes print to the terminal only.*
- **FR-006**: Timing history MUST ship with the repository (Timing history).
  *Current state: not met. The conflict between this default and the
  central implementation, which keeps history out of Git, is
  [#84](https://github.com/dzackgarza/ai/issues/84).*

## Success Criteria

- **SC-001**: Every test file runs with a single bounded public command.
- **SC-002**: No hook builds or installs.
- **SC-003**: A broken skill or script pushed to `main` fails a workflow run
  (not met while FR-004 is not met).

## Assumptions

- `ai-review-ci` is installed as a tool on the machine running the hooks.
