# Contract: delegation, operation bounds and delivery

## Native commit acceptance input

`commit_index()` writes its exact message to the absolute path from `git rev-parse --path-format=absolute --git-path speckit-unit-message`, uses it as the argument of `git commit -F`, and exports that absolute path as `SPECKIT_COMMIT_MESSAGE_FILE` to the Git process. `commit_paths()` retains that environment, and `commit_unit()` keeps the binding until after the commit succeeds. The message file is removed in `finally`.

The installed pre-commit hook invokes private `just test-commit`, whose T001 dispatcher recognizes exact `SPECKIT_GIT_STEP=git-commit-execute`. It reads that message file and matches its `Spec-Kit-Run`, `Spec-Kit-Step` and `Spec-Kit-Tasks` to the supplied run and current binding. Planning steps and no-task routes without a bound trailer dispatch nothing. Missing file/run/binding/trailer or any mismatch fails before HEAD movement. A valid 049 trailer selects exactly `_accept-049-tNNN`; the unrelated feature control invokes none of those recipes. `TaskBoundCommitTest.test_commit_message_file_selects_and_blocks_native_unit_acceptance` proves the contract through the native advance/commit/hook path, including a selected failing acceptance retaining HEAD/index/binding/ledger.

## Guarded native boundaries

The shared admission adapter applies to plain implementation-owning `start` with no investigation or with only an investigation lacking a valid matching commission, to holder-bearing `start` and `next`, failed-implementation `resume`, `bind`, focused preparation, checkpoint preparation and implementation advance. Plain start takes the exact investigation route before creating the implementation run and preserves existing native state. Current graphs enforce the same contract at their implementation transition; historical frozen graphs keep their definitions and use the CLI guard.

`NativeRoute` is `start` or `next`; recovery of an interrupted/failed engine step is `resume`. A delegated implementation occurrence also requires its current operation contract before any holder assignment. Detached native-main preflight occurs only when `destination()!=None` and the selected frozen graph contains actual native Git commit/push steps. It precedes start/next-holder/bind/failed-resume mutations.

## Declared operation contract

T002 validates and persists the initial operation contract before any create/holder/handed/binding/interruption mutation. Its fields include work type, run/occurrence, holder, checkout, required orientation, one owner surface, assigned paths, exact advance argv, expected result, log locator and existing bound. Insufficient input refuses delegation with no operation artifact or assignment. The valid assignment carries its locator/digest, and the Worker receipt preserves that identity. T002 also constructs any later corrective contract from the retained hook failure. T005 reads and validates the persisted record; it never creates or replaces it and treats a missing/invalid record as unknown ownership.

| Work type | Contract outcome and bound |
| --- | --- |
| Initial implementation | Required repository-content-dependent orientation, one named-surface inspection, one scoped write, current advance, complete result or explicit native blocker. The advance argv, expected stage result, existing native bound and log are fixed before delegation. |
| Corrective implementation | Inspect retained failure and surface, one corrective write, same advance or failed-step resume, complete new result. Two materially different failures use existing `task_too_large`. |
| Specification/planning/prose | Required artifact, specified validation and gate result through finite declared operations and existing loop limits. |
| Independent review | Complete fixed report and actual verdict after all required inputs; existing fresh-reviewer and review-count rules apply. |
| Focused check/test | Selected real result in the 60-second default or an accepted measured slower bound. T002 uses 60 seconds for gate-options selectors except the recipe-default exhausted-writing case, which explicitly keeps its existing per-call 30-second `flow()` bound without an aggregate timeout. The full research-task cases use 180 seconds for the complete start/advance/review/publication path; external delivery measured 134.217s under unittest and 134.43s including launcher overhead. Repository-assignment keeps 120 seconds for its full Git lifecycle. Research-task guards sit outside `proof-attempts`; obstruction handling and attempt accounting do not shift. Shared CLI fixture setup must produce a real matching commission and preserve the independent review/publication owners. |
| Native preparation | Declared recipe result in the existing 300-second budget, with the 310-second graph guard. |
| Build/export/proof/native shell | Declared result in the frozen graph timeout or accepted measured bound. Mathematical candidate limits count candidates, not elapsed time. |

Result means the declared outcome, changed native occurrence or resolved prerequisite. Message age, repeated rewrites, tool output, token totals, silence and bare `running` status do not reset a bound.

After orientation, inspection and one write, an initial contract is exhausted without its result when unrelated/repeated activity replaces the remaining advance, or when the child becomes idle/ends with that advance unattempted and no result, blocker or valid in-bound operation. The latter needs no message or inactivity interval.

## API ownership and cleanup

| Operation | Consumed contract |
| --- | --- |
| `GET /api/session`, `/api/session/{id}` | Exact ID, optional `parentID`, title/agent, `location.directory`, created/updated/busy/idle/archived times. General roots require exact title `Repository issue cycle: OWNER/REPO`, exact checkout and `agent=orchestrator`. Descendants require `parentID`. |
| `GET /api/session/active` | Current live-turn evidence; not task progress. |
| `GET /api/session/{id}/message` | Actual attempted operations/results used to evaluate the declared contract. |
| `GET /api/experimental/job` | Actual `id`, `sessionID`, optional `childSessionID`, `kind`, `status` and `time.started`. The field is evidence for elapsed-time calculation only. It does not identify the declared operation. |

T005 constructs the internal job relation by joining the bound assignment to native message/tool evidence of an actual attempted command and then to the job's session, child session and start time. It does not invent an external `operation` field. Preservation requires exact holder/run/current-occurrence identity and the complete `NativeCommand` (argv, expected result, result log and bound), with elapsed seconds below the bound. Negative fixtures vary argv, expected result and result log independently at the same bound and add a wrong current occurrence. Valid exact in-bound work is preserved; a wrong or exhausted operation is reclaimed through the current occurrence's guarded recovery route.
| `GET /api/experimental/automation`, `DELETE /api/experimental/automation/{id}` | Only selected unfinished automations in the owned lineage. |
| `POST /api/session/{id}/interrupt` | Only the selected turn, immediately after live-turn evidence confirms it is still running. |

The T005 adapter constructs `ActualJob` only from a T002 contract plus native message/tool evidence tying its actual invocation and job to one holder, run and current occurrence. Preservation then requires every `NativeCommand` field to match (argv, expected result, result log and bound) and derived elapsed seconds to remain below the bound. There is no external job-level `operation` field. Separate negative fixtures change argv, expected result and result log independently while retaining the same bound, and another keeps a valid exact in-bound job. A wrong operation supplies no protection; cleanup follows the exhaustion decision. The ended-turn control still makes no interrupt POST.

Malformed JSON, HTTP failure, unknown required status or missing mutation response fails visibly. No mutation response is inferred successful. Cleanup preserves session history, source, worktree, run/occurrence, retained output and review evidence. Unknown ownership disables mutation and creates an investigation input. An ended turn receives no interrupt call.

Recovery uses guarded `next RUN_ID --holder NEW_CHILD_ID` at a paused gate or guarded `resume RUN_ID` for an interrupted/failed engine step. Source checkout and operation contract remain unchanged. A new causal failure returns to `systemic-investigation` before another patch.

## Delivery and worktree reclamation

A native receipt names the run, occurrence, tasks and tested revision; the native push result publishes the same revision. The Orchestrator verifies without authoring or publishing:

```sh
git fetch origin refs/heads/main
git merge-base --is-ancestor TESTED_SHA FETCH_HEAD
```

For governed reclamation, required revisions are current worktree HEAD and every completed native run's `units.jsonl` and native published SHA. All must resolve and be ancestors of the owned fetched `refs/heads/main`. Dirty/untracked, noncompleted run, current use, lock, failed fetch, unresolved revision or missing ancestry preserves the worktree. Existing successful `git worktree remove` remains the final check. Non-native worktrees retain their existing remote-branch rule.
