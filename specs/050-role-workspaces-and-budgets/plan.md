# Implementation Plan: Role workspaces, budgets and role checks

**Spec**: [spec.md](spec.md) | **Records**: [records/v1.1.md](records/v1.1.md)

## Summary

Three pushes. `v1.1p` lets a task wait for a published task of another repository; it is pushed alone because tasks of other repositories wait for it. `v1.1a` completes the budget mechanism in the Lean program `flow` and installs the watch timer. `v1.1b` adds the role table with three Python programs that read it: `roles.py`, `check_role_diff.py` and `protect.py`.

## Technical context

| Part | Language | Reason |
| --- | --- | --- |
| T008, T003, T009, T007 | Lean 4, in `spec-kit/workflows/formal/` | The Git stage program (`flow stage`) and the `speckit-flow` program (`flow speckit`) are Lean. `git-stage.py` and `scripts/speckit-flow` only start them. |
| `roles.py`, `check_role_diff.py`, `protect.py` (T004, T005, T006) | Python, standard library only: `tomllib` reads `roles.toml`, `git` and `gh` do the work | The CI guard on GitHub's runners and the hourly watch of `ai-review-ci` execute them from a plain checkout, in which `flow` is not built. |
| The call of the role check in the commit step (T005) | Lean, `Stage.commitIndex` | It is part of the Git stage program. |

| Command | When |
| --- | --- |
| `just generate-workflows` | after each change of `formal/*.lean`: it writes the source digests to `formal/manifest.json` |
| `just install-speckit-flow` | builds `flow` with `lake build flow`; the tests and the installed command use that build |
| `just check-workflow-definitions` | compiles with warnings as errors and compares the generated files |
| `just check-workflow-proofs` | the full proof and model check; the workflow `workflow-proofs.yml` runs it at each push |
| `just test-task-bound-commits TaskBoundCommitTest.<case>` | one case against a temporary repository with a native run |
| `just test-file FILE [case]` | one Python test file within 60 seconds |

- `flow` serves all repositories, so a change is live for every enrolled repository when the owner's checkout of `ai` is updated and built.
- These files execute the workflows themselves. A unit runs in an `owner-sdd` run bound to it; its native commit runs its own fixed acceptance, `just _accept-050 <task>`, which `test-native-unit-acceptance` calls for each unit of this feature, and the push follows the last unit of the milestone part.
- Tests are `unittest` classes in `scripts/tests/` and `spec-kit/workflows/`. Git remotes in tests are bare repositories in a temporary directory; the GitHub API is the local server of `scripts/tests/github_api.py`.

## Design

### Prerequisites in other repositories (T008)

`Tasks.published` reads the task lists of the other repository from the bare mirror that the allocator already keeps for each repository (`mirror`). The result is a table from each prerequisite to `published`, `open` or `absent`, and `Tasks.validate` stays a pure function of the documents and this table. A prerequisite that is `absent` stops its own unit only, as an `open` one does: the list that names it may be planned before the list that defines it is pushed.

### Used hours (T003)

`binding.json` has `budget: {milestone, hours, bound_at}`. The object gains two optional fields:

| Field | Written by |
| --- | --- |
| `stopped: {since, by}` | the open pause. `by` is `blocked` after `speckit-flow block`, and `idle` when a `speckit-flow` command that reads the run finds the last activity at least 60 minutes old. |
| `paused` | the seconds of all closed pauses. `unblock` closes a `blocked` pause; the next command that finds later activity closes an `idle` one at the time of that activity. |

An absent `paused` counts as zero seconds and an absent `stopped` leaves the clock running. `Clock.observe` uses the newest of `bound_at`, changes to the run's `state.json`, `commit-message.txt` and `commit-paths.txt`, changes to the index and modification times of existing files reported by `git --no-optional-locks status --porcelain -z --untracked-files=all`. A gap whose last-activity time is superseded before inspection counts as work. Blocking during an idle pause preserves its start and changes its reason. Only unblocking closes a blocked pause.

`SpeckitStart.describe` supplies `next` and `list`. `SpeckitLanes.lane` supplies `lanes` and `lanes.json`. Both expose `idle_since` only during an idle pause. The existing lane state keeps its meaning for cycle programs. Compute current hours with `Clock.used` and add any earlier hours once before comparing to the budget or recording the total. An overrun shows the two components separately.

### Milestone sum (T009)

The used hours of a milestone are the sum over the trailers `Spec-Kit-Budget: <milestone> …` of the commits that changed the task list of its feature, plus active hours and releases of unfinished units. An unbound unit contributes its releases, a bound unit contributes its earlier hours and current work, and a landed unit contributes only its trailer. A release event records only its own interval. When a push failure replaces a unit commit, the message and so the trailer is kept, and the old commit is no longer reachable.

At an overrun the unfinished units keep their tasks and acceptance, and the planning route decides anew how they are cut and budgeted. They are placed under a new milestone heading `<milestone>r` with its own budgets; the overrun milestone keeps its landed units. Budgets are never raised in place.

### Roles (T004, T005)

`roles.toml` is the only table. T004 copies its [exact contents](spec.md#role-boundaries) from the specification. The six role instructions are Markdown files in `docs/roles/`, one for each role. A repository that has a more specific `docs/roles/<role>.md` for a role that works in it takes precedence. `roles.py` copies the right one to `ROLE.md` of the working area.

A role receives another component as a built program or package and never as source: the leaf role `cas-peer`, the test role `cas-elaborator`, the core role the compiled leaf package that `just leaves` of cas-dsl writes.

### Checks after the commit

T005 supplies `check_role_diff.py` and its first caller, the native commit step in `Stage.commitIndex`. T006 needs both T004's key table and the native and range tests of T005 at milestone acceptance. The two later callers are planned in ai-review-ci. [005 T004](https://github.com/dzackgarza/ai-review-ci/blob/e806356a4c2594aa8b28101983a5b739648203dd/specs/005-lean-tiers-and-suite-guard/records/v1.1.md#L116-L139) runs the range check on a push. [005 T005](https://github.com/dzackgarza/ai-review-ci/blob/e806356a4c2594aa8b28101983a5b739648203dd/specs/005-lean-tiers-and-suite-guard/records/v1.1.md#L154-L172) checks history from the pins. Their [prerequisites](https://github.com/dzackgarza/ai-review-ci/blob/e806356a4c2594aa8b28101983a5b739648203dd/specs/005-lean-tiers-and-suite-guard/tasks.md#L91-L108) are 050 T005, then 005 T004 and 050 T006 respectively. Neither external caller is a premise of the local tests.

## Order

T008, T003, T009, T007, then T004, T005, T006. T009 reads the trailers of T003. T007 prints the hours of T003 and the decision of T009. T005 and T006 read the table of T004. The parts are v1.1p 4 hours, v1.1a 12 hours and v1.1b 11 hours.
