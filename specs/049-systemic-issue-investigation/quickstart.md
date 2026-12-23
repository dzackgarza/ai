# Quickstart: before/action/after validation

Use these checks against the implementation after its prerequisites land. **Focused** commands are for implementers. **Native delivery** commands run only at the stated workflow boundary. Do not substitute private suite/build/install recipes for a focused public selector.

Set the owning run and a log directory. Every focused invocation records its exact selector, stdout, stderr, exit status and elapsed seconds there.

```bash
cd /home/dzack/Dropbox/repos/ai/.worktrees/coord-ai-79-empty-project-admission
export NATIVE_RUN=1012aa27
export LOG_DIR=".specify/workflows/runs/$NATIVE_RUN/acceptance"
mkdir -p "$LOG_DIR"

focus() {
    local identity="$1"
    shift
    local log="$LOG_DIR/$identity.log"
    local started status
    printf 'selector:' | tee "$log"
    printf ' %q' "$@" | tee -a "$log"
    printf '\n' | tee -a "$log"
    started=$SECONDS
    set +e
    if [[ -n "$FOCUS_TIMEOUT" ]]; then
        timeout --signal=TERM --kill-after=5s "${FOCUS_TIMEOUT}s" "$@" > >(tee -a "$log") 2>&1
    else
        "$@" > >(tee -a "$log") 2>&1
    fi
    status=$?
    set -e
    printf 'exit=%s elapsed_seconds=%s\n' "$status" "$((SECONDS-started))" | tee -a "$log"
    return "$status"
}
set -euo pipefail
FOCUS_TIMEOUT="${FOCUS_TIMEOUT:-60}"
```

## 1. Type-model prerequisite

**Before:** `contracts/systemic_investigation_types.py` defines the owned sums and boundaries but no production behavior.

**Action (focused):**

```bash
just mypy --python-executable opencode/.venv/bin/python \
  --strict --no-incremental \
  specs/049-systemic-issue-investigation/contracts/systemic_investigation_types.py
focus t001-strict-models just test-native-operations \
  NativeOperationTypeTest.test_strict_models_reject_illegal_states
```

**After:** Exit zero reports no issues. `Any`, casts, unchecked domain payloads and same-run causal review are not available to the implementation.

## 2. Causal positive, F2 control and false-label negative

**Before:** Preserve the raw F1/F2 invocation and effective-permission inputs. Construct a fully populated F1 alternative claiming absent Worker returns and `worker-capacity` ownership, with `decisive` and confident text in the author record.

**Action (focused):**

```bash
focus t001-causal-positive just test-systemic-investigation \
  SystemicInvestigationTest.test_f1_and_f2_mechanical_admission
focus t001-false-label just test-systemic-investigation \
  SystemicInvestigationTest.test_false_decisive_label_requires_adverse_independent_assessment
focus t001-commission-isolation just test-systemic-investigation \
  SystemicInvestigationTest.test_commission_is_owner_bound_and_review_user_isolated
```

**After:** F1 and F2 each admit mechanically without causal review. Labels never enter the predicate. The contradicted account is predicate-unsettled, receives adverse independent assessment, returns to isolation, and produces no commission or Worker delegation. The accepted causal assessment names a distinct completed `review` run and request digest. The review user cannot commission or implement. Diagnosis-only and counterevidence routes retain the same run identity.

## 3. Commission without a local plan, reviewed planning and native-main delivery

**Before:** Build the disposable native-main repository with one selected canonical issue, no local feature/tasks and no PR. Record its initial revision and absence of an implementation holder.

**Action (focused/native fixture):**

```bash
focus t002-no-plan just test-task-bound-commits \
  TaskBoundCommitTest.test_assignment_routes_no_plan_investigation_then_reviewed_repair
focus t002-commission-before-verify just test-native-operations \
  NativeOperationTypeTest.test_commission_admits_before_verify_enforcement
focus t002-owner-converge just test-speckit-recovery \
  OwnerWorkflowGateTest.test_convergence_reaches_audit_gate_without_codex_cli
focus t002-owner-unit-publish just test-speckit-recovery \
  OwnerWorkflowGateTest.test_unit_lands_when_another_writer_publishes_first
focus t002-owner-commits just test-speckit-recovery \
  OwnerWorkflowGateTest.test_workflow_commits_and_pushes_each_task_unit_in_order
focus t002-owner-larger just test-speckit-recovery \
  OwnerWorkflowGateTest.test_landed_task_unit_waits_for_the_next_unit
focus t002-owner-too-large just test-speckit-recovery \
  OwnerWorkflowGateTest.test_too_large_unit_stops_implementation_until_its_decomposition_completes
focus t002-owner-planning-flaw just test-speckit-recovery \
  OwnerWorkflowGateTest.test_reviewed_planning_flaw_ends_the_implementing_run_for_a_revise_successor
focus t002-owner-native-next just test-speckit-recovery \
  OwnerWorkflowGateTest.test_native_start_and_next_return_the_retry_gate
focus t002-to-execute just test-task-bound-commits \
  TaskBoundCommitTest.test_two_units_land_as_two_bound_commits
focus t002-bind-focused-preparation just test-task-bound-commits \
  TaskBoundCommitTest.test_focused_preparation_returns_to_the_bound_unit_before_commit
focus t002-bind-prerequisites just test-task-bound-commits \
  TaskBoundCommitTest.test_bind_respects_cross_feature_prerequisites
focus t002-bind-landed-provider just test-task-bound-commits \
  TaskBoundCommitTest.test_only_a_landed_provider_releases_cutover
focus t002-bind-commit-rechecks just test-task-bound-commits \
  TaskBoundCommitTest.test_commit_rechecks_the_provider
focus t002-bind-grouped-returned just test-task-bound-commits \
  TaskBoundCommitTest.test_grouped_returned_work
focus t002-bind-consumed-decomposition just test-task-bound-commits \
  TaskBoundCommitTest.test_bind_after_consumed_decomposition
focus t002-explicit-checkpoint just test-task-bound-commits \
  TaskBoundCommitTest.test_explicit_checkpoint_inputs_and_native_failure_output
focus t002-suffixed-planner just test-task-bound-commits \
  TaskBoundCommitTest.test_suffixed_planner_task_binds_in_declared_order
focus t002-route-without-task-list just test-task-bound-commits \
  TaskBoundCommitTest.test_route_without_task_list_has_no_binding
FOCUS_TIMEOUT= focus t002-owner-exhausted just test-speckit-recovery \
  OwnerWorkflowGateTest.test_exhausted_writing_run_requires_linked_successor
FOCUS_TIMEOUT=180 focus t002-research-fixed just test-research-task-workflow \
  ResearchTaskWorkflowTest.test_fixed_task_review_recovery_and_publication
FOCUS_TIMEOUT=180 focus t002-research-legacy just test-research-task-workflow \
  ResearchTaskWorkflowTest.test_frozen_result_consumer_recovers_completed_native_review
FOCUS_TIMEOUT=180 focus t002-research-external just test-research-task-workflow \
  ResearchTaskWorkflowTest.test_external_delivery_requires_independent_acceptance
FOCUS_TIMEOUT=180 focus t002-research-obstruction just test-research-task-workflow \
  ResearchTaskWorkflowTest.test_obstruction_returns_to_scouting_without_using_an_attempt
FOCUS_TIMEOUT=180 focus t002-research-missing-statement just test-research-task-workflow \
  ResearchTaskWorkflowTest.test_mathematical_proof_requires_completed_statement_workflow
FOCUS_TIMEOUT=180 focus t002-research-feature-change just test-research-task-workflow \
  ResearchTaskWorkflowTest.test_changed_bound_feature_artifact_returns_to_planning
FOCUS_TIMEOUT=180 focus t002-research-planning just test-research-task-workflow \
  ResearchTaskWorkflowTest.test_planner_reviews_and_publication
FOCUS_TIMEOUT=180 focus t002-research-planning-repair just test-research-task-workflow \
  ResearchTaskWorkflowTest.test_planning_rejections_require_the_affected_independent_review
FOCUS_TIMEOUT=120 focus t002-repository-assignment just test-repository-assignment
```

The real fixture performs this sequence:

1. `speckit-flow assign dzackgarza/ai` selects investigation instead of `No local task plan`.
2. After causal admission and `commission-owner`, the same missing plan selects the commission's actual planning route while `verify-enforcement` is pending.
3. The native planner produces the required artifacts and its distinct native planning review accepts the ready unit.
4. Selection returns the reviewed unit. Guarded delegation adds only its holder. The Worker writes/advances and native Git publishes the tested commit.
5. The original investigation resumes `verify-enforcement` against that delivered revision and original operation.

**After:** Read the native `units.jsonl` and push output. Let `TESTED_SHA` be their common full revision. The fixture requires:

```bash
git fetch origin refs/heads/main
git merge-base --is-ancestor "$TESTED_SHA" FETCH_HEAD
test "$(git show -s --format=%B "$TESTED_SHA" | sed -n 's/^Spec-Kit-Tasks: //p')" = "T002"
```

The planning review is distinct and accepted before implementation. No hourly helper, Core2 claim, non-draft PR, Worker-authored plan or Orchestrator commit is used. Gate-options uses its existing `test_task_bound_commits.py` helper surface and `test_research_task_workflow.py` uses `exercise()` to create the associated investigation and obtain a valid matching commission, not a helper-only empty record or an admission bypass. The commission names the normalized issue/work unit, actual checkout, workflow, exact assignment and delivery route; its causal proof is a typed match or a required distinct independent verdict. Frozen graph histories and existing independent result/delivery reviews remain intact. `test_openmath_allocate.py` is not moved into this section or out of T007.

Every relevant guarded gate-options case gets its own real matching commission per case at its start site before start/advance: convergence, independent writer landing, ordered commits, exhausted writing, landed-unit waiting, too-large handling, reviewed planning flaw and canonical next retry. `enrolled_feature()` is shared setup only and establishes no commission itself; the separate subprocess/helper paths bind that commission, at each start site, to each exact workspace, workflow and assigned task, and gate-options setup resolves `speckit-flow` and staged workflow definitions from this repository rather than `PATH`, as the task-bound and research fixtures do. No fictitious shared setup bypasses admission. `to_execute` also obtains its matching commission immediately before its start for each exact feature/task scope. The six bind-path `test_task_bound_commits` cases listed above each obtain their matching commission before bind/prepare/advance. The added research cases traverse no guarded transition (`missing-statement` fails at start before scout, `feature-change` stops at `await-plan`, and `planning`/`planning-repair` are `research-plan` kinds outside the guard) and are listed because `exercise()` migration touches them. All assertions and existing result/delivery review ownership remain intact.

The recipe-default exhausted-writing case intentionally calls `FOCUS_TIMEOUT=`, so no extra aggregate 60-second timeout is imposed: `flow()` continues to enforce 30 seconds per call. The other gate selectors use their established 60-second focused bound. The obstruction check demonstrates scout/execute-task guards outside `proof-attempts`, preserving its structure and zero additional attempt consumption. The three full research cases use a measured 180-second allowance because their full native review-and-delivery path exceeds 60 seconds; external delivery measured 134.217 seconds under unittest and 134.43 seconds including launcher overhead. The added `research-plan` planning cases and the `missing-statement`/`feature-change` cases run under the same 180-second research bound. The repository-assignment compatibility case retains its existing 120-second allowance for the complete blocked/start/bind/publish/exhaust/unblock/resume lifecycle. Each passing log records the actual selector and elapsed time rather than applying a hidden replacement bound.

### Native acceptance dispatch and same-issue association

**Before:** Bind a native 049 unit whose acceptance command records its invocation and can deliberately fail. Include a mismatched trailer/binding, missing binding, missing message file, a planning occurrence and a valid unrelated feature. Separately retain open successor `1012aa27` with its old holder, handed count, binding and historical evidence.

**Action (focused):**

```bash
focus t001-hook-dispatch just test-task-bound-commits \
  TaskBoundCommitTest.test_commit_message_file_selects_and_blocks_native_unit_acceptance
focus t001-association just test-systemic-investigation \
  SystemicInvestigationTest.test_same_issue_investigation_repair_association
```

**After:** The real advance → `commit_unit()` → `commit_paths()` → `commit_index()` → installed pre-commit path selects exactly `_accept-049-t001`. Missing message input/binding or mismatched run/step/task trailers fail before HEAD movement. Planning and legitimate no-task routes dispatch nothing. The failing selected recipe leaves HEAD/index/binding/ledger intact and deletes the private message file afterward.

Starting `speckit-flow start --workflow systemic-investigation dzackgarza/ai#141` while successor `1012aa27` remains open now creates or resumes exactly one investigation. A repeat reuses its run ID. A competing implementation or pre-existing duplicate investigation still refuses before mutation. Completing its commission leaves the implementation's old holder, handed count, binding and history unchanged and permits T002 to bind only with the matching commission.

## 4. Delegation refusal with stable old holder

**Before:** Start a frozen implementation run at `execute` with existing `binding.json`, `holder=OLD_HOLDER`, `handed=N`, and no matching commission. Hash its run, holder/handed/binding and source bytes.

**Action (focused):**

```bash
focus t002-refusal just test-task-bound-commits \
  TaskBoundCommitTest.test_uncommissioned_frozen_execute_guards_are_atomic
```

The enumeration begins with a plain holderless implementation-owning `start` that has no investigation, then makes that same implementation-owning `start` with an investigation whose commission is absent or does not match. It next attempts holder-bearing start/next, failed-implementation resume, bind, focused preparation, checkpoint preparation and advance directly and through current graph transitions. Holderless `next` is the read-only control.

**After:** Both plain starts take the investigation route instead of creating an implementation run: `speckit-flow next INVESTIGATION_RUN_ID` when an investigation exists and `speckit-flow start --workflow systemic-investigation ISSUE` otherwise. Every later implementation attempt is refused before mutation with the matching exact investigation command. `OLD_HOLDER`, `N`, binding, occurrence, source and run state are byte-identical. No task/assignment is returned. Holderless `next` is successful and read-only. A later matching valid commission permits repair without completed enforcement verification.

### Initial operation contract before delegation

**Before:** Use the valid commission from the no-plan fixture and attempt delegation with an operation contract missing each of: required repository orientation, owner surface, assigned paths, exact advance argv/result/log, existing bound, run/occurrence/holder/checkout. Then supply every field.

**Action (focused):**

```bash
focus t002-contract just test-native-operations \
  NativeOperationTypeTest.test_initial_contract_is_required_and_reaches_worker
```

**After:** Each incomplete record is refused before native run/holder/binding/checkpoint/source mutation and creates no operation artifact. The complete T002 record is persisted at `.specify/workflows/runs/RUN/operation.json`, and `describe()` returns its locator and digest with the holder assignment. The positive Worker receipt names that same contract and records the real write/advance/hook feedback. T005 parses that same record instead of inventing or replacing it.

## 5. Early detached refusal and non-native control

**Before:** Prepare one enrolled native-main repository in detached HEAD and one graph/repository without the native-main predicate. Record run directory absence and binding bytes.

**Action (focused):**

```bash
focus t003-preflight just test-task-bound-commits \
  TaskBoundCommitTest.test_native_main_preflight_precedes_mutation
focus t003-isolated-branch-refusal just test-task-bound-commits \
  TaskBoundCommitTest.test_isolated_branch_start_is_refused_and_preserves_local_main
```

**After:** Start, next-with-holder, bind and failed-resume reject detached HEAD before run creation, holder/handover mutation, binding write or interruption recording. The refusal names native main. A symbolic ref check shows no invented prohibition for the non-native control. `test_isolated_branch_checkpoint_preserves_local_main` is replaced by `test_isolated_branch_start_is_refused_and_preserves_local_main`: starting on the non-`main` `isolated` branch is refused before run creation and the local `main` ref and dirty main-worktree file are preserved.

## 6. Delivery ancestry and conservative reclamation

**Before:** Create clean delivered, topic-only, additional-local-commit, dirty, open-run, active and locked worktrees. Include one completed-run delivery SHA that cannot resolve and one non-native worktree whose HEAD is only on a remote topic branch.

**Action (focused):**

```bash
focus t003-delivery-reclaim just test-reclaim \
  ReclaimTest.test_native_main_reclaim_requires_every_delivery_revision
focus t003-non-native just test-reclaim \
  ReclaimTest.test_non_native_reclaim_retains_remote_branch_rule
```

**After:** Only clean, inactive, completed native-main work is removed. Current HEAD and every completed-run delivery SHA are ancestors of the owned fetched main. Topic-only, unresolved, dirty, open-run, active, locked and unpublished controls remain with explicit reasons. No source is discarded. The non-native control retains its old remote-topic behavior.

## 7. Real Orchestrator denials and retained capabilities

**Before:** Record `opencode debug agents` effective wildcard behavior and the Agent's direct-edit permission. Prepare real `question`, direct `edit`, direct `write`, source-writing shell and raw `git commit`/`git push` attempts plus Worker and native-inspection controls.

**Action (focused):**

```bash
focus t004-permissions just test-orchestrator-permissions \
  OrchestratorPermissionTest.test_effective_permissions_and_real_denied_operations
```

Independently inspect effective rules:

```bash
opencode debug agents | jq '
  .[] | select(.id == "orchestrator") | .permissions'
```

**After:** Last matching rules resolve `question`, `edit` and `write` to deny and shell has a final default denial. Each real forbidden operation fails immediately; no modal question opens. Source-writing shell and raw publication are denied. `subagent`, read-only inspection, selector `assign`, guarded native start/next/resume and environment recovery still execute. A Worker completes the actual write/advance/feedback loop; the Orchestrator only inspects the result.

## 8. Initial orientation and continued-activity reclamation

**Before:** Give a child an initial contract with real repository contents, one owner surface, one scoped write, exact current advance, expected native result and log. After required orientation, inspection and one write, continue unrelated reads/repeated rewrites/new tool messages and an unrelated running-job flag without advancing.

**Action (focused):**

```bash
focus t005-activity just test-repository-issue-cycle-reap \
  RepositoryIssueCycleReapTest.test_continued_activity_exhaustion_recovers_same_occurrence
focus t005-compliant just test-repository-issue-cycle-reap \
  RepositoryIssueCycleReapTest.test_compliant_orientation_and_in_bound_operations_are_preserved
```

**After:** Required orientation is not treated as adversarial. The compliant Worker with a retained hook failure is preserved for bounded corrective recovery. The active no-advance case is exhausted and only its unfinished owned automations are deleted. Live-turn evidence causes interruption. Messages/job flags do not renew the contract. Source, worktree, run/occurrence and retained output survive, and guarded next/resume continues the same occurrence. A valid in-bound build survives. Two materially different failures select native `task_too_large`, not Worker-authored decomposition.

## 9. Total-silence reclamation, unknown owner and strict APIs

**Before:** Repeat orientation/inspection/one write, then end or idle the child with no message, advance, result, blocker or valid operation. Add separate unknown-parent, missing-holder and missing-contract sessions, malformed JSON, failed HTTP and empty-mutation responses.

**Action (focused):**

```bash
focus t005-silence just test-repository-issue-cycle-reap \
  RepositoryIssueCycleReapTest.test_idle_silence_exhaustion_skips_interrupt_and_recovers
focus t005-api just test-repository-issue-cycle-reap \
  RepositoryIssueCycleReapTest.test_unknown_owner_and_strict_api_failures_preserve
focus t005-job-bound just test-native-operations \
  NativeOperationTypeTest.test_finished_idle_and_inbound_are_distinct_outcomes
focus t005-wrong-operation just test-native-operations \
  NativeOperationTypeTest.test_same_bound_wrong_operation_is_not_preserved
focus t005-wrong-command-api just test-repository-issue-cycle-reap \
  RepositoryIssueCycleReapTest.test_same_bound_wrong_command_is_reclaimed
```

**After:** Silence itself satisfies exhaustion after the finite steps. No inactivity duration is required. The ended turn receives no interrupt POST. The same native occurrence recovers without losing source evidence. Unknown-owner sessions receive no deletion/interruption and yield investigation. Every malformed/failed API result propagates as failure, never successful mutation or delivery. The job-bound case distinguishes an exact in-bound job from an expired exact job and from a bare running flag without a declared operation. The wrong-operation cases copy the same bound but vary argv, expected result and result log independently and include a wrong run/occurrence; none receives preservation. A valid exact in-bound build still survives, and an ended turn still receives no interrupt call. The internal `ActualJob` relation is constructed from the persisted contract plus actual assignment/message evidence; no external `operation` field is invented.

## 10. Empty, retained and actionable intake

**Before:** Prepare genuinely empty, paused-only, valid-active-only, paused-with-independent-work, command-null/actionable-skipped, and non-null selector inventories. Count sessions and native runs before the wake.

**Action (focused):**

```bash
focus t006-intake just test-repository-issue-cycle \
  RepositoryIssueCycleTest.test_selected_intake_and_no_session_empty
focus t006-preservation just test-repository-issue-cycle \
  RepositoryIssueCycleTest.test_attended_unrelated_active_work_is_preserved
```

**After:** Genuine empty intake creates zero sessions/runs and no successful `empty`. Pauses and valid active work create no competing writer and are not called empty. Actionable skipped work earns a concrete existing-owner action. Non-null commands launch only the exact archived root title `Repository issue cycle: OWNER/REPO`. A busy lock skips the wake without replay.

## 11. Ordered migration of both exact roots

**Before:** On the migration fixture, use exactly `ses_d87057280ffeX3NysMA50wKsMM` and `ses_d86ada621ffeaIEjkiTTj5JilP`, one completed child, one in-flight native assignment, unfinished automations, unowned root-side source, attended `interactive` and unrelated sessions. Record the full native ownership sets. For a real migration, transfer the current run and this planning/implementation occurrence before stopping its current parent.

**Focused contract proof:**

```bash
focus t006-migration just test-repository-issue-cycle \
  RepositoryIssueCycleTest.test_two_legacy_roots_migrate_before_timer_enablement
```

**Native delivery action, under the existing coordination run:**

```bash
scripts/repository-issue-cycle-reap inventory-legacy
scripts/repository-issue-cycle-reap stop-dispatch-legacy
# Consume each completed return into its native owner.
# Let valid work finish, or preserve its source and transfer exactly:
speckit-flow next RUN_ID --holder NEW_CHILD_ID
# For an interrupted/failed engine occurrence instead:
speckit-flow resume RUN_ID
scripts/repository-issue-cycle-reap retire-legacy
scripts/repository-issue-cycle-reap assert-migrated
```

**After:** Both old roots are inactive and archived; their unattended tmux drivers cannot dispatch and no unfinished owned automation remains. Every worker is delivered or has a live guarded replacement with unchanged run/occurrence/checkout/source/acceptance/evidence/operation contract. Unowned source remains for investigation. Attended, unrelated and valid active sessions retain permissions and messages. Timer enablement still fails if any required condition is false.

## 12. OpenMath reconciliation and environment ownership

**Before:** Prepare each filtered state, genuinely empty pre-session inventory, ordinary source writing with 40 GiB free, one operation requiring more bytes than available, and one failed container/pin/host operation.

**Action (focused):**

```bash
focus t007-reconcile just test-openmath-orchestrator \
  OpenMathOrchestratorTest.test_filtered_states_take_native_reconciliation_actions
focus t007-cycle-result just test-openmath-orchestrator \
  OpenMathOrchestratorTest.test_cycle_requires_concrete_action_before_pause
focus t007-capacity just test-openmath-orchestrator \
  OpenMathOrchestratorTest.test_ordinary_write_at_forty_gib_is_not_capacity_blocked
focus t007-empty just test-openmath-cycle-reap \
  OpenMathCycleReapTest.test_empty_preflight_creates_no_session_or_cycle
focus t007-independent just test-openmath-allocate \
  AllocateTest.test_independent_work_continues_during_environment_failure
focus t007-low-disk-replaced just test-openmath-orchestrator \
  OpenMathOrchestratorTest.test_operation_fit_failure_routes_to_environment_owner_without_worker_disk_gate
focus t007-openmath-file just test-openmath-orchestrator
focus t007-refusal-recorded just test-openmath-allocate \
  AllocateTest.test_a_refused_start_is_recorded_in_the_lane_index
focus t007-refusal-not-reoffered just test-openmath-allocate \
  AllocateTest.test_a_refused_start_is_not_allocated_again
```

**After:** Filtered work reaches existing review/author/engine/recovery/successor/decomposition/tree/prerequisite owners. A cycle cannot report success without a concrete action. Empty preflight creates no OpenCode session or timestamped native cycle. Ordinary writing at 40 GiB proceeds without a `low_disk` option or another percentage. The replacement `low_disk` case is `test_operation_fit_failure_routes_to_environment_owner_without_worker_disk_gate`, and full-file orchestrator coverage also runs. `coordinate-workstream.yml` consumes operation-fit/failure evidence, while disk maintenance retains its separate owner. Refused starts preserve the actual reason in their blocked lane entry and are not allocated again.

## 13. Scoped installation and original F1–F5 consumer acceptance

**Before:** Record scoped-source hashes, current service registrations, timer enablement and the original F1–F5 consumer evidence. Verify `assert-migrated` succeeds before enablement.

**Focused installer proof:**

```bash
focus t008-installer just test-install-delivered-source
focus t008-operational just test-systemic-operational \
  SystemicOperationalAcceptanceTest.test_original_f1_to_f5_consumers
```

**Native delivery only:** after all T001–T008 units and independent contribution acceptance, the native `install-delivered` step runs `just install`. The implementation edit loop never runs it.

**After:** The scoped installer consumes only attributable reviewed revisions, preserves reconciled local work and registers both new unit files. The general timer enables only after migration acceptance. OpenMath units and old credential tests remain unchanged. Native unit SHAs, `units.jsonl` and push receipts agree; each tested SHA is on `origin/main`.

- **F1:** effective question denial, immediate real denial and unattended completed-return consumption.
- **F2:** Worker-authored implementation, denied direct Orchestrator edit/write/publication and read-only delivery verification.
- **F3:** both exact old roots retired; later fresh roots use native state.
- **F4:** active/silent exhausted turns recover with source preserved; native-main detachment fails early; reclamation accepts only verified delivery.
- **F5:** investigation-to-commission-to-reviewed-repair succeeds, while false causation and uncommissioned delegation fail without mutation.

The delivery report distinguishes measured original-consumer outcomes from hypotheses and retains negative results. It does not close ai#141.

## 14. Successor linked history, complete installation and bounded registration

**Before:** T001–T008 remain landed. Confirm their eight native unit receipts and the existing authoring-checkout migration receipt; do not repeat their migration or operational suites.

```bash
export PREDECESSOR_RUN=1012aa27
export NATIVE_RUN=45254f08
export LOG_DIR=".specify/workflows/runs/$NATIVE_RUN/acceptance"
mkdir -p "$LOG_DIR"
jq -s -e 'length == 8 and .[7].tasks == ["T008"]' \
  ".specify/workflows/runs/$PREDECESSOR_RUN/units.jsonl"
jq -e '.decision == "enable-general-timer" and
  .old_roots_inactive_and_archived == true and
  .unfinished_owned_automations == 0 and
  .returns_consumed_or_replacements_live == true and
  .attended_unrelated_active_work_preserved == true and
  .source_preserved == true' \
  ".specify/workflows/runs/$PREDECESSOR_RUN/assert-migrated-receipt.json"
```

Prepare real native replay states for predecessor `1012aa27` and active successor `45254f08`. Retain the predecessor's explicit `a2048c4b` link so attribution walks the complete three-state chain. Make two successor variants: one has no native Git checkpoint; the other has the actual T009 installer, fixture and `justfile` checkpoint followed by accepted audit/push receipts. Remove the initial primary `specs/049-systemic-issue-investigation/` tree only in the actual-T009-checkpoint variant. That target starts with no feature root, `checklists` or `contracts` directory; do not precreate any of them or remove the corresponding accepted author history. Keep the initial target trees in the zero-checkpoint and retained variants. Both have a final accepted `HEAD` on fetched `origin/main`. The second is the execution-order and first-installation-without-target-tree proof; the first proves only that inheritance supplies all predecessor paths. Construct expected installed content and modes independently from `changes` and `SCOPED`: all 52 predecessor paths listed in T009 and every newer successor planning/installer/fixture path.

**Action (focused, one red and one post-fix run per defect class):**

```bash
focus t009-scope just test-install-delivered-source \
  InstallDeliveredSourceTest.test_successor_scope_enrollment
focus t009-history just test-install-delivered-source \
  InstallDeliveredSourceTest.test_successor_scoped_history_and_registration
focus t009-history-refusals just test-install-delivered-source \
  InstallDeliveredSourceTest.test_successor_history_validation_refusals
focus t009-registration just test-install-delivered-source \
  InstallDeliveredSourceTest.test_scoped_registration_route_and_enabled_repetition
```

The scope red names exactly the ten omitted paths. After only scope enrollment, the history red distinguishes empty successor attribution from successor-only attribution. After linked-history correction but before the `read_target()` correction, the same history selector's actual-T009 absent-tree variant must reproduce `FileNotFoundError` at `path.parent.resolve(strict=True)` and leave every feature parent absent. Green supplies those parents through the scoped installer and proves complete readback. The registration red first shows that the current line-377 early exit omits registration. After a control correction that only removes that exit, the unchanged selector must still fail because execution enters full bootstrap. It passes only when the same invocation registers and then returns from the scoped route before current line 437.

**After linked installation:** Both successor variants assert final accepted-head publication and fetched-main ancestry, per-owner commit/parent/tree/native-step trailer validation, successive ancestry, ordered per-path intervals under the FR-033 interval rules: a path whose primary `HEAD` contains the publication with the path unmodified reports `verified` and is not written; every other path reconciles the run's own blob-chained intervals in ancestry order, and a commit of another run between attributable commits splits the intervals and is not installed by this run (FR-033, dzackgarza/ai#188); a chained interval already present reports `verified` on a repeated installation. In the replay with no foreign intervening commit and no overlapping primary edit, every expected primary file has the exact final `HEAD` content and mode, including all 52 predecessor paths and the successor's later `spec.md`, `plan.md`, `tasks.md`, `quickstart.md`, `debt.md`, installer, fixture and `justfile` blobs. In the replay with no foreign intervening commit, shared paths use the final successor blob. Existing permitted-primary-edit cases instead assert their exact `git merge-file` reconciliation target. The actual-T009 absent-tree variant asserts the full independently constructed 52-predecessor-plus-successor content/mode map only after every missing parent has been supplied through `read_target()`. For accepted new targets only, its planning and repeated stability reads stay noncreating: a missing parent can yield an absent target only after lexical `primary` confinement and `lstat` directory/no-symlink checks of every existing prefix. Existing-base targets retain strict existing-parent handling. Once all attribution, author-cleanliness, history, reconciliation and stability checks pass, `read_target()` creates each missing parent immediately before that differing path's actual temporary write, `os.replace` and readback, repeating confinement and type checks before and after creation. No manual precreation or alternate target-read path participates. A singleton with no `supersedes` retains its former one-state source and refusal behavior.

Missing state or run ID, wrong owner/directory/version, repeated or cyclic states, wrong run or commit-step trailer, parent/tree mismatch, duplicate ownership, nonancestor or out-of-order checkpoints, an author `HEAD` that does not contain the push publication and failed final-head remote ancestry refuse. Dirty author, ambiguous reconciliation and conflicting new/primary edits retain their existing refusal controls. The dirty-author, ambiguity and conflict variants in the existing history-refusal selector start without the feature tree and assert that no feature root, `checklists` or `contracts` parent appears. Separate variants put a regular file in a required parent chain, use a symlink-to-file prefix, use a symlink escaping `primary`, and use another symlinked existing prefix; each refuses with a before/after protected-state snapshot proving no directory creation, file replacement, link/registration change or other mutation. No case treats `changes.keys() <= SCOPED` as installed proof.

**After first registration and enabled repetition:** First registration verifies the accepted repository-service blob before a registration exists. Later registration accepts only the resolved primary reaper path or literal `/home/dzack/ai/scripts/repository-issue-cycle-reap`; an unrelated `ExecStart` refuses. On the production host all four repository/OpenMath service/timer links resolve to their primary dotfiles. The captured in-install calls on the production host of the OpenMath cycle (`racknerd-dd7c4e1`), before the separate final status probe, are exactly the following. On any other host the installation neither links nor enables `openmath-cycle.timer`, and the calls hold no line for it (ai#184).

```text
systemctl --user status
systemctl --user is-enabled repository-issue-cycle.timer
systemctl --user daemon-reload
systemctl --user enable --now tmux-autosave.timer
systemctl --user enable --now openmath-cycle.timer
systemctl --user enable --now repository-issue-cycle.timer
```

First enablement requires the valid authoring-checkout receipt; a missing or invalid receipt withholds only that enablement, named with the receipt path on stderr, and the installation continues to exit zero (ai#166). The already-enabled full-delivery repetition requires no migration receipt or new migration decision, but repeats complete readback, linking and idempotent registration. After a valid-receipt first enablement and after a repetition, finish with separate enabled evidence:

```bash
test "$(systemctl --user is-enabled repository-issue-cycle.timer)" = enabled
```

`bootstrap_calls` contains at most the common `_link-opencode-home` call. Sentinel files and directories show no shell-rc rewrite, safety-rule copy or edit, skill move/backup/later relink, forced tool installation, Spec Kit bootstrap/global-ignore change, or plugin bootstrap. The eligible clean-primary return-3 control retains its complete old bootstrap behavior.

**Native final delivery only:** after T009's independent contribution acceptance and native final push, let the workflow run `install-delivered`; do not invoke private installation in the edit loop. The actual T009 task checkpoint supplies the corrected `read_target()` behavior and passes the absent-tree replay before that acceptance and push. The accepted published script therefore contains the parent provider before its first real target read; manual preparation of the real `specs/049-systemic-issue-investigation/` tree is not part of delivery. Verify the active successor's actual receipt and publication:

```bash
published=$(jq -r '.step_results["git-push-audit-contribution"].output.data.published' \
  ".specify/workflows/runs/$NATIVE_RUN/state.json")
test "$published" = "$(git rev-parse HEAD)"
git fetch origin refs/heads/main
git merge-base --is-ancestor "$published" FETCH_HEAD
```

Resume only `45254f08`. Keep the first-enable and already-enabled replay evidence above, the complete installed readback, four links and ordered registration receipt before `deliver`. No manual second install, predecessor resume, full-primary fallback or later full-bootstrap operation is part of this bounded acceptance. Private `_accept-049-t009` also runs the four new cases and all ten retained installer cases listed in T009; unchanged T001–T008 evidence is reused rather than replayed.

## 15. Existing credential dependency

**Before:** Identify the current delivery receipt of run `3ca1955b`; do not read or print the key. Preserve the unrelated `OPENCODE_TEST_KEEP` service environment entry. If that run has not delivered, record its external dependency and stop this section without a production-success claim.

**After that owner delivers:** use its unchanged native service-spawn interface, with `OPENMATH_OS_API_KEY` present only in authorized `~/.envrc`.

```bash
just test-opencode-service-credentials
```

Let an ordinary uncredentialed client exit naturally, then use a different ordinary first caller. Do not kill an active session to force startup. On the production host, after a natural service start, run the unchanged OpenMath service once:

```bash
systemctl --user start openmath-cycle.service
systemctl --user show openmath-cycle.service \
  -p Result -p ActiveState -p ExecMainExitTimestamp
```

**After:** The unchanged regression authenticates and preserves the unrelated environment entry and file mode. Different first callers need no export or restart ritual. The OpenMath cycle completes authenticated calls and its actual native work. No second persistent key appears in service configuration, timer definitions, argv, logs or a runtime cache. Before those observations exist, this feature reports only the external dependency owned by `3ca1955b`.
