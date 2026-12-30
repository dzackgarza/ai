# Implementation Plan: Role workspaces, budgets and role checks

**Spec**: [spec.md](spec.md) | **Records**: [records/v1.1.md](records/v1.1.md)

## Summary

Two milestone deliveries. `v1.1a` lets a coordinator choose ready work across repositories, see which prerequisite still needs delivery, and see planned and used hours before assigning more work. The Lean program `flow` provides these results and the watch timer reports overruns. `v1.1b` gives each role its own working area and enforces its allowed changes through `roles.py`, `check_role_diff.py` and `protect.py`. A dependency on another repository orders tasks within this plan. It does not define a separate delivery.

## Technical context

| Part | Language | Reason |
| --- | --- | --- |
| T008, T003, T011, T012, T009, T007 | Lean 4, in `spec-kit/workflows/formal/` | The Git stage program (`flow stage`) and the `speckit-flow` program (`flow speckit`) are Lean. `git-stage.py` and `scripts/speckit-flow` only start them. |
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

1. T008 binds a unit that uses a published prerequisite. It begins v1.1a and contributes 4 hours to that milestone.
2. T010 records the findings from that work. T003 measures active time. T011 and T012 correct the recovery path. T013 reconciles the plan. T014 separates the private selections. T015 identifies the original tasks and the reviews that returned work. T016 keeps the measured hours next to the task identifiers. T009 sums the trailers and active work. T007 prints each unit's hours and the milestone decision. These are the other ten units of v1.1a, 25 hours in all. The units total 29 hours. Each correction has its own budget. Count each landed unit once.
3. T004 defines the roles and creates their workspaces. T005 checks changes against that table. T006 requires both the table and T005 so it can enforce that check (v1.1b, 11 hours).

### Which checks apply to a returned unit?

The [first repair](https://github.com/dzackgarza/ai/commit/77b1d299ba5e7cfe4566747c6b985674b9a70b25) kept all four clock cases and added the corrected-record rebind case. The [second](https://github.com/dzackgarza/ai/commit/15620bcf420c3f63b5446408d65844b816fa85bd) made the inspection cover all planned units as FR-004 requires, including untouched ones. Both commits carry `Spec-Kit-Step: git-commit-repair-artifacts`. The four-case draft predates those decisions.

Compare [the bound record](https://github.com/dzackgarza/ai/blob/88eb2f5bd7404bb512c8779ce0f0d9f2d6b1a9d7/specs/050-role-workspaces-and-budgets/records/v1.1.md#L65-L108) with [the implementation](https://github.com/dzackgarza/ai/commit/78d40a487308b0fcd8c64aeeff6fa13c62a5267c). Only the box changes in the ledger. T003 keeps the workflow definition check and five cases. T011 adds legacy recovery at commit time. T012 adds the required trailer, preserved hours and open pause cases. T014 separates these selections in the private recipe.

The [return rule](https://github.com/dzackgarza/ai/blob/88eb2f5bd7404bb512c8779ce0f0d9f2d6b1a9d7/spec-kit/workflows/README.md#L272-L278) admits each correction under the existing commission after the earlier task lands. Each row below names one task commit by its `Spec-Kit-Tasks` trailer, followed by its own request and decisions in the review register. A checked box records the commit. The contribution still needs both reviewers to agree.

| Task | Returned by | Commit | Review | Decisions |
| --- | --- | --- | --- | --- |
| T003 | Original assignment | [78d40a48](https://github.com/dzackgarza/ai/commit/78d40a487308b0fcd8c64aeeff6fa13c62a5267c) | 179 | 193, 195 |
| T011 | 179 | [ca142615](https://github.com/dzackgarza/ai/commit/ca142615b38ae05593fcaf46bd38aea40c0c3dc5) | 214 | 224, 225 |
| T012 | 214 | [b5c055dc](https://github.com/dzackgarza/ai/commit/b5c055dc7d5282526b5de0d81741139c476eca8a) | 244 | 260, 261 |
| T013 | 244 | [386bdd04](https://github.com/dzackgarza/ai/commit/386bdd04db95f98b56451fc06402b00b84a132ed) | 267 | 275, 276 |
| T014 | 267 | [c486382d](https://github.com/dzackgarza/ai/commit/c486382d0e96112f4f56bc78c1c663b7e94620c2) | 280 | 289, 292 |
| T015 | 280 | [64e9fbd0](https://github.com/dzackgarza/ai/commit/64e9fbd0cc815df7b41b62d66e5e7f41788fea40) | 299, 616, 640 | 313, 314, 638, 639, 645, 646 |
| T016 | 640 | [e1858024](https://github.com/dzackgarza/ai/commit/e1858024ffe2964bfaf4160ac38f341ae0d2583f) | 677, 685, 742 | 683, 684, 754, 755 |

Request 685 has no signed decision. Decisions 754 and 755 returned
the work on 742. [Run 9526e43b still needs independent acceptance](https://github.com/dzackgarza/ai/issues/201#issuecomment-8220987726).
Keep T009 behind both T003 and T016. Summing hours depends on recovering
the budget in its recorded position.

Two diffs fall outside that execution. The [lease recovery repair](https://github.com/dzackgarza/ai/commit/49b62f0d3de359282a170f540c2134ed1ab15d60)
changed the failing workflow and its tests under the [direct repair rule](https://github.com/dzackgarza/ai/blob/7c5e04b33c2ef0a8a30bf770fb1632a936596c4d/docs/operating-constraints.md#L796-L800).
The [replan](https://github.com/dzackgarza/ai/commit/81c9097bf69d342eeddfa34e2c3b3293caaa17cf)
changed the shared plan separately. Neither commit carries the
`Spec-Kit-Run` trailer for 9526e43b. The [attribution rule](https://github.com/dzackgarza/ai/blob/7c5e04b33c2ef0a8a30bf770fb1632a936596c4d/spec-kit/workflows/formal/Contribution.lean#L39-L65)
therefore excludes both from its contribution. These links imply no acceptance.

Decision 646 compares T003 with the draft at intake. The
[parent of the task commit](https://github.com/dzackgarza/ai/blob/88eb2f5bd7404bb512c8779ce0f0d9f2d6b1a9d7/specs/050-role-workspaces-and-budgets/records/v1.1.md#L87-L109)
already requires recovery, the four clock checks and a separate fifth check.
`git diff 78d40a48^ 78d40a48 -- specs/050-role-workspaces-and-budgets/{records/v1.1.md,tasks.md}`
shows one changed checkbox. Each later return has its own row above.

The [structured trailers](https://github.com/dzackgarza/ai/commit/575e1f4d74aa081d0db34b393ddb4a50c3c72a69)
later displaced the budget line. The existing landed-hours case reproduced
decision 645 on 13a22465 with the same trailer order. T016 restores the order for both readers. T016 follows T015 in v1.1a, before T009. Keep its one-hour allowance and the [original receipt](https://github.com/dzackgarza/ai/commit/e1858024ffe2964bfaf4160ac38f341ae0d2583f) for 1.1 hours under the original label `v1.1a.1`. Use the receipt's feature, unit U14 and task T016 to look up its
current milestone in the plan. Count its 1.1 hours against the one hour
in v1.1a exactly once. The label at landing identifies the historical
grouping only. Do not open another milestone or add another allowance.
The two-feature case in [T009](records/v1.1.md)
checks both readings of the same receipt.
The original 28 hours and all the unit receipts remain identifiable.
The original T003 assertions apply unchanged.

### Disposition of request 742

This section replaces the two statements that T016 still waits for
independent acceptance: the one above and the one in the
[T009 record](records/v1.1.md).

Requests 677 and 742 returned T016 and its predecessors. Request 685
has no signed decision. No further review was requested. By the owner's
direction of 31 December 2026, relayed by the coordinator, request 742 is
settled by the answers in this table and the review workflow is skipped for T016.
The register keeps decisions 754 and 755 as adverse. Neither
reviewer approved the contribution.

| Finding | Answer |
| --- | --- |
| 754 F1, 755 F2 (683 F1) | The overrun is real. T016 used 1.1 hours against one hour and landed above its cap. It should have stopped at the cap and returned to planning with `task_too_large`. Planning run a869c611 took the return afterwards: T009 now waits for T016 and counts its receipt. The unit has no unfinished work to decompose. The box stays checked because it is rendered from the landed commit. It does not state that the budget was kept. |
| 754 F2, 754 F3 | The two commits belong to other work, as [the section on returned units](#which-checks-apply-to-a-returned-unit) states. |
| 755 F1 (684 F1) | The T003 record is the same at its binding parent 88eb2f5b and now. The command after this table prints one digest twice. The five checks were fixed before the task was bound. |
| 755 F3 (684 F2) | The return rule admits T011 to T016 as separate units. Each has its own row in the table of returns. Their records stay. |
| 683 F2 | The comment on `releasePublishedHolds` in Stage.lean is removed. |

```sh
d=specs/050-role-workspaces-and-budgets
for rev in 88eb2f5b HEAD; do
  git show "$rev:$d/records/v1.1.md" | sed -n '/^## T003:/,/^## T[0-9].*:/p' | sed '/^## T003:/!{ /^## T/d; }' | sha256sum
done
```

The budget trailers of the landed units of v1.1a add to 2.2 of 29 hours:
T003 0.5, T011 0.2, T012 0.3, T013 0.1, T014 0.0, T015 0.0 and T016 1.1.
T008 and T010 landed without a budget trailer, so their hours are not in
this sum. The overrun is one of the unit and not of the milestone. No
allowance changes.
