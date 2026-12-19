# Implementation Plan: Systemic issue investigation and native issue admission

**Branch**: `main`  
**Date**: 2026-12-15  
**Spec**: [`spec.md`](spec.md)  
**Native run**: `45254f08`
**Tier**: implementation-adjacent  
**Parent work unit**: [`dzackgarza/ai#141`](https://github.com/dzackgarza/ai/issues/141)

## Summary

Deliver one native route from issue intake through causal admission, exact owner commission, required planning/review, bounded Worker execution, and verified native-main delivery. Reuse `speckit-flow assign`, existing native runs and independent review, existing Git checkpoints, native OpenCode sessions/automations and user-systemd. Add no scheduler, telemetry store, hourly outer run, PR requirement or second credential source.

The order is strict. Causal/typed admission and commission-aware delegation land before any worker implementation. Detached preflight, effective Orchestrator denials and bounded ownership-aware recovery precede fresh-cycle operation. The two exact unattended roots are migrated before general timer enablement. OpenMath reconciliation reuses its current driver and routes. Scoped installation and original-consumer acceptance finish the bounded contribution.

The type-model prerequisite is [`data-model.md`](data-model.md), including its strict-checked [`contracts/systemic_investigation_types.py`](contracts/systemic_investigation_types.py). [`research.md`](research.md) records native mechanisms, current defects and rejected alternatives. [`quickstart.md`](quickstart.md) fixes original before/action/after acceptance.

## Technical Context

- **Language/Version:** Python 3.14 at the `speckit-flow` and PEP 723 native helper boundaries; native Spec Kit YAML; OpenCode agent Markdown/YAML; user-systemd unit syntax.
- **Primary Dependencies:** existing `specify-cli`, Pydantic 2, itree/NetworkX task graph, native `review` runs, OpenCode 2.5.1 API, Git, `flock`, `just`, and the existing private `just mypy` checker using `opencode/.venv/bin/python` for Pydantic types.
- **Storage:** existing native run state/artifacts, frozen review request directories, `binding.json`, `units.jsonl`, OpenCode native sessions/automations, service logs and Git. No new tracker or telemetry store.
- **Testing:** public focused selectors with one red and one post-fix run per affected unit; private per-unit dispatch from the native `SPECKIT_COMMIT_MESSAGE_FILE` producer; broader original-consumer acceptance only at native delivery/CI.
- **Target Platform:** Linux user-systemd, native OpenCode 2.5.1, owner Git checkouts and native-main publication.
- **Performance Goals:** Not stated by the request. The existing focused 60-second default and existing native operation bounds apply; no replacement numeric worker/runtime target is introduced.
- **Constraints:** causal ownership before implementation; pre-mutation refusal; valid in-bound and unknown-owner preservation; actual tested-SHA ancestry; no raw Orchestrator commit/push; no compatibility shims, `Any`, `object`, `unknown` or casts.
- **Scale/Scope:** Four commissioned structural items plus the specified worker-loop, cycle, environment and credential-dependency directions. ai#141 and run `3ca1955b` retain their wider obligations.

## Constitution Check

**Gate evaluation before research/design and re-evaluated after the pre-pass.**

| Rule | Result |
| --- | --- |
| Existing native owners and workflow selection | PASS. Work remains in `owner-sdd`, native `review`, `assign`, run state and Git checkpoints. No alternate engine is selected. |
| Product behavior over process machinery | PASS after the shared before_plan Frontier review. Each control closes F1–F5 or an assigned D/S defect at its existing boundary. No metric, migration tracker, queue or approval layer is added. |
| Independent acceptance fixed before implementation | PASS. F1/F2 and false-label, operation, migration and original-consumer cases are fixed below. A distinct native `review` run judges predicate-unsettled causation; ordinary planning review and contribution alignment remain independent. |
| Execution order | PASS. T001 supplies models/commissions; T002 supplies all implementation guards; T003 supplies native-main eligibility; T004 supplies role enforcement; T005 supplies bounded recovery; T006/T007 consume those capabilities; T008 integrates and verifies them. |
| Git delivery and acceptance wiring | PASS. Native commit/push alone publishes. T001's real `commit_index()` producer supplies the message file for fixed private per-unit recipes invoked by the existing pre-commit `just test-commit`. Positive and negative dispatch is proved through that real path. Implementers never invoke private suites/build/install/raw Git. |
| Focused feedback and evidence reuse | PASS. The existing 60-second default applies unless the plan names a measured compatibility allowance: the existing 120-second repository-assignment integration path and exact research-delivery cases measured through their full native workflow. Logs include exact selector/full output/exit/elapsed time under the native run. Existing accepted evidence is reused while inputs remain unchanged. |
| State ownership and deletion safety | PASS. Unknown ownership, dirty/open/active/locked/unpublished source, attended work and historical frozen graphs are preserved. Only owned unfinished automation and selected live turns are affected. |
| Type/style requirements | PASS. Strict Pydantic products/sums and typed errors; the contract stub passes strict mypy. New native YAML owns its graph. No prose-only replacement state machine or untyped domain payload is introduced. |
| Credential and wider-work attribution | PASS. Run `3ca1955b` retains the service-start interface and production credential acceptance. ai#141 keeps its broader transcript/replay/deduction/effectiveness work. |
| BLOCKING violations | None. No Complexity Tracking exception is required. |

## Project Structure

### Documentation (this feature)

```text
specs/049-systemic-issue-investigation/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── causal-admission.md
│   ├── native-operations.md
│   ├── cycle-and-migration.md
│   └── systemic_investigation_types.py
└── checklists/
    └── requirements.md
```

`tasks.md` is deliberately not authored in this plan stage. The subsequent task-generation stage carries these task IDs, prerequisites, paths and acceptance verbatim into the native itree task document.

### Native implementation surface

```text
scripts/
├── speckit-flow
├── systemic_investigation.py
├── native_operations.py
├── repository-issue-cycle-reap
├── openmath-cycle-reap
├── install-delivered-source
└── tests/
    ├── test_systemic_investigation.py
    ├── test_native_operations.py
    ├── test_orchestrator_permissions.py
    ├── test_repository_issue_cycle.py
    ├── test_repository_issue_cycle_reap.py
    ├── test_systemic_operational.py
    ├── test_task_bound_commits.py
    ├── test_reclaim.py
    ├── test_openmath_cycle_reap.py
    ├── test_openmath_orchestrator.py
    ├── test_openmath_allocate.py
    └── test_install_delivered_source.py

spec-kit/workflows/
├── systemic-investigation.yml
├── review.yml
├── research-review.py
├── review-policies/registry.json
├── git-stage.py
├── owner-sdd.yml
├── writing.yml
├── source-transfer.yml
├── mathematical-monograph.yml
├── research-task.yml
├── workflow-design.yml
├── openmath-orchestrator.yml
├── coordinate-workstream.yml
└── README.md

opencode/agents/orchestrator.md

dotfiles/systemd/
├── repository-issue-cycle.service
└── repository-issue-cycle.timer

justfile
```

Two typed adapters are sufficient: causal/admission (`systemic_investigation.py`) and delegation/operation/delivery (`native_operations.py`). Both use the existing PEP 723/Pydantic pattern. Their first uses are T001/T002 and T002/T003/T005 respectively; the contract stub is their shared modeling prerequisite, not a third runtime module.

## Acceptance and native hook wiring fixed before implementation

### Public focused selectors

Add only the missing small-file public recipes. Preserve current focused recipes where suitable.

| New public selector | Test file and process contract |
| --- | --- |
| `just test-systemic-investigation [EXACT_CASE]` | `scripts/tests/test_systemic_investigation.py`; `cd scripts && timeout --kill-after=5s 60s uv run --project . python tests/test_systemic_investigation.py [EXACT_CASE]` |
| `just test-native-operations [EXACT_CASE]` | `scripts/tests/test_native_operations.py`, same pattern and bound |
| `just test-orchestrator-permissions [EXACT_CASE]` | `scripts/tests/test_orchestrator_permissions.py`, same pattern and bound; drives effective and real native permission behavior |
| `just test-repository-issue-cycle [EXACT_CASE]` | `scripts/tests/test_repository_issue_cycle.py`, same pattern and bound |
| `just test-repository-issue-cycle-reap [EXACT_CASE]` | `scripts/tests/test_repository_issue_cycle_reap.py`, same pattern and bound |
| `just test-openmath-cycle-reap [EXACT_CASE]` | `scripts/tests/test_openmath_cycle_reap.py`, same pattern and bound |
| `just test-systemic-operational [EXACT_CASE]` | `scripts/tests/test_systemic_operational.py`, same pattern and bound; disposable original-consumer fixtures |

Existing public recipes receive an outer 60-second bound where absent: `test-openmath-orchestrator`, `test-openmath-allocate`, and `test-reclaim`. `test-task-bound-commits`, `test-opencode-service-credentials`, `test-install-delivered-source` and `test-openmath-cycle-reap` already have or receive that bound. `test-repository-assignment` keeps its existing 120-second compatibility allowance because it runs a complete native Git lifecycle—blocked assignment, independent start and bind, unit publication, final native acceptance, exhaustion, unblock and resumed selection—rather than one parser check. Its owner specification records this full integration case above the focused 60-second budget; T002 does not shorten the allowance. T002 adds an outer `timeout --signal=TERM --kill-after=5s 60s` to each named owner-sdd selector except the recipe-default `OwnerWorkflowGateTest.test_exhausted_writing_run_requires_linked_successor`. That default case deliberately receives no new aggregate timeout and keeps `flow()`'s existing per-call 30-second bound. It assigns `timeout --signal=TERM --kill-after=5s 180s` to the three full `test-research-task-workflow` cases and to the two `research-plan` planning cases added for T002 (`test_planner_reviews_and_publication`, `test_planning_rejections_require_the_affected_independent_review`), whose native start/advance, independent result review, publication and optional external-delivery review paths require multiple serialized CLI operations; the `missing-statement` and `feature-change` cases added for T002 run under the same 180-second research bound although they stop before or outside the guard. The external-delivery case was measured for this correction at 134.217 seconds under unittest and 134.43 seconds including launcher overhead, so its bound is explicitly recorded as a measured slower requirement rather than an invented target or an unbounded default. The same 180-second bound applies to the related fixed-task and legacy-result cases through that shared fixture driver. `test-repository-assignment` remains at 120 seconds as specified above. `test-speckit-flow` remains private native graph-parser acceptance and is never an implementer command.

The optional case argument is passed as one literal `ClassCase.test_case` selector. Invalid selectors and zero-test discovery fail. The recipes prepare no dependencies, install nothing and preserve native unittest fixtures/output.

### Exact native commit-message-file dispatch

`commit_index()` is the producer. It writes its existing `message` string unchanged to an absolute path returned by `git rev-parse --path-format=absolute --git-path speckit-unit-message`, invokes `git commit -F MESSAGE_FILE`, and adds `SPECKIT_COMMIT_MESSAGE_FILE=MESSAGE_FILE` to the environment of that exact Git process. It uses `try/finally` to remove the file after the process returns or fails. `commit_paths()` keeps its temporary index environment and does not replace this variable. This is the only message-file channel; there is no reliance on the undefined `COMMIT_EDITMSG` environment variable.

The installed pre-commit script still calls private `just test-commit`. Its consumer recognizes execution commits by the graph-supplied exact `SPECKIT_GIT_STEP=git-commit-execute`, not by whether an environment variable happens to be absent. `commit_unit()` supplies `Spec-Kit-Run`, `Spec-Kit-Step` and `Spec-Kit-Tasks` in that same file and removes `binding.json` only after a successful commit. The dispatcher is:

```just
[private]
test-commit: check-plan-task-dirs test-native-unit-acceptance
    @ai-review-ci local-check --scope staged

[private]
test-native-unit-acceptance:
    #!/usr/bin/env bash
    set -euo pipefail
    [[ "${SPECKIT_GIT_STEP:-}" == "git-commit-execute" ]] || exit 0
    message_file="${SPECKIT_COMMIT_MESSAGE_FILE:-}"
    [[ "$message_file" == /* && -f "$message_file" ]] || {
        printf 'Native execution has no valid commit message file\n' >&2; exit 1;
    }
    [[ "${SPECKIT_GIT_RUN:-}" =~ ^[a-f0-9-]+$ ]] || {
        printf 'Native execution has no valid run identity\n' >&2; exit 1;
    }
    binding=".specify/workflows/runs/$SPECKIT_GIT_RUN/binding.json"
    tasks=$(sed -n 's/^Spec-Kit-Tasks: //p' "$message_file")
    if [[ -z "$tasks" && ! -f "$binding" ]]; then
        exit 0
    fi
    [[ -n "$tasks" ]] || {
        printf 'Bound execution has no Spec-Kit-Tasks trailer\n' >&2; exit 1;
    }
    [[ -f "$binding" ]] || { printf 'Missing native bound unit\n' >&2; exit 1; }
    expected=$(jq -er '.tasks | join(", ")' "$binding")
    [[ "$tasks" == "$expected" ]] || {
        printf 'Commit task trailer differs from bound unit\n' >&2; exit 1;
    }
    [[ $(sed -n 's/^Spec-Kit-Run: //p' "$message_file") == "$SPECKIT_GIT_RUN" ]] || {
        printf 'Commit run trailer differs from native run\n' >&2; exit 1;
    }
    step=$(sed -n 's/^Spec-Kit-Step: //p' "$message_file")
    [[ "$step" == "$SPECKIT_GIT_STEP" || "$step" == *":$SPECKIT_GIT_STEP" ]] || {
        printf 'Commit step trailer differs from native execution\n' >&2; exit 1;
    }
    feature=$(jq -er '.feature' "$binding")
    [[ "$feature" == "specs/049-systemic-issue-investigation" ]] || exit 0
    case "$tasks" in
        T001) just _accept-049-t001 ;;
        T002) just _accept-049-t002 ;;
        T003) just _accept-049-t003 ;;
        T004) just _accept-049-t004 ;;
        T005) just _accept-049-t005 ;;
        T006) just _accept-049-t006 ;;
        T007) just _accept-049-t007 ;;
        T008) just _accept-049-t008 ;;
        T009) just _accept-049-t009 ;;
        *) printf 'No fixed acceptance for feature 049 unit %s\n' "$tasks" >&2; exit 1 ;;
    esac
```

A native execution with a task trailer cannot return before its selected recipe. Missing message file/run/binding, absent or mismatched run/step/task trailers, and unknown 049 tasks fail closed. The only no-dispatch paths are unrelated planning steps and legitimate no-task-list routes with no trailer and no bound unit; unrelated features dispatch only after their valid native binding matches. The hook scripts are unchanged.

Each `_accept-049-tNNN` is private and invokes only the unit's fixed public commands below, independently, with `set -euo pipefail` and logs at `.specify/workflows/runs/$SPECKIT_GIT_RUN/acceptance/TNNN-*.log`. The log wrapper records command, start/end, elapsed seconds and actual exit status. Red and post-fix runs under implementation use the same selector. Private `_accept-049-t008` is the broader native delivery entry for landed T001–T008; it reuses unchanged unit evidence and adds the T008/original-consumer checks rather than replaying every case indiscriminately. Private `_accept-049-t009` is the appended successor task entry; it reruns the retained installer selectors affected by the changed fixture and the new linked-history/registration selectors, while reusing unchanged T001–T008 operational evidence.

`TaskBoundCommitTest.test_commit_message_file_selects_and_blocks_native_unit_acceptance` exercises the real native advance → `commit_unit()` → `commit_paths()` → `commit_index()` → pre-commit path with recording fixture acceptance commands. It proves exact trailer selection, a missing or trailer-mismatched binding refusal before HEAD movement, unrelated planning no-dispatch, and a selected failing acceptance recipe blocking the commit with the binding and ledger intact. This regression lands with the producer and dispatcher in T001, before T001 itself depends on that boundary.

No implementation task modifies this producer/consumer contract, an acceptance command, a fixture's expected result or a bound in flight. A demonstrated planning defect returns to planning instead of receiving an implementation-authored exception.

## Task Plan

### T001 — Native systemic investigation and causal admission

- **Obligation / first usable behavior:** F5, D-03, S-03/S-05/S-08. A caller can start the registered workflow, pass F1 or F2 mechanically, obtain required independent assessment elsewhere, commission the exact owner, and defer verification until after delivery. False decisive labels and contradicted owners cannot commission.
- **Prerequisites and first use:** Completed S-08 assignment and the type pre-pass. Before T001 is bound, the executing implementation run's stored `workflow_dir` must resolve to this implementation checkout (the worktree), e.g. by starting the implementation run from this checkout's `scripts/speckit-flow` or repointing/moving the run exactly as the predecessor move recorded it in `request.md` (same run identity moved to this checkout, with the native loader recording the new project root and helper path), because T001's own `git-commit-execute` shell step runs `python3 "$SPECKIT_WORKFLOW_DIR/git-stage.py" commit` and the new `SPECKIT_COMMIT_MESSAGE_FILE` producer must be this checkout's edited file. Evidence: the run's `state.json` `workflow_dir` value plus the first actual `git-commit-execute` dispatch log. T001 supplies the same-issue association and native message-file producer/dispatcher that its own native commit and T002's self-commission require. First repair-delegation use is T002; no Worker may precede it.
- **Paths:** `spec-kit/workflows/systemic-investigation.yml`; `spec-kit/workflows/review.yml` (and only this file's helper/registry pins); `spec-kit/workflows/research-review.py`; `spec-kit/workflows/review-policies/registry.json`; `spec-kit/workflows/git-stage.py`; `scripts/speckit-flow`; `scripts/systemic_investigation.py`; `scripts/native_operations.py`; `scripts/tests/test_systemic_investigation.py`; `scripts/tests/test_native_operations.py`; `scripts/tests/test_task_bound_commits.py`; `justfile`; `specs/049-systemic-issue-investigation/contracts/causal-admission.md`.
- **Change:** Implement intake/isolate/commission/verify stages with reproduction-or-decisive-reason policy and injected `systematic-debugging` plus deductive reference. Realize the shared IDs, typed product/sum contracts and typed errors in both native adapters before their later behavior consumers. Implement typed F1/F2 observation inputs and canonical owners, causal request hashing and distinct completed-review validation. Add only the causal policy needed to assess premises, eliminations, conclusion and owner. Seal matching native commissions, invalidate on counterevidence, preserve diagnosis-only exits and isolate reviewer users from commission/implementation operations. Registration uses the existing `*.yml` glob; native install/registration proof does not add a registry sidecar. Write the changed helper and registry bytes into the shared Git object store and re-pin only `review.yml` to those new blobs. Record the old and new blob IDs at the native owner. Keep `research-plan.yml` and `research-task.yml` on their intentional existing pins because their generic bind/issue operations are unchanged in meaning; do not invoke the wholesale `pin-research-blobs` recipe for this scoped change. Native same-issue start logic excludes completed/superseded runs as before. Investigation start tolerates only one active implementation owner and never infers pairing from a title. Repeated start reuses the existing investigation; duplicate investigation sets, multiple implementation owners and unrelated workflows still refuse. T002's implementation branch later requires exactly one investigation of the same work-unit identity and a matching valid commission. T001 also owns the producer/hook message-file contract and its real native commit-path regression. Narrow native same-issue start logic to filter the existing non-successor, non-completed/non-aborted `other_active` set by normalized issue and workflow ID. Investigation start exempts at most one implementation-owning run and reuses the unique existing investigation from `matches`; a pre-existing duplicate investigation, another implementation owner or an unrelated active workflow refuses before creation. Implementation start admits exactly one investigation only after its matching commission validates, then preserves every other `other_active` refusal. Completed/superseded semantics and holder state are unchanged. Implement the `SPECKIT_COMMIT_MESSAGE_FILE` producer/consumer and real commit-path acceptance regression above.
- **Focused red then green selectors:**
  - `just test-systemic-investigation SystemicInvestigationTest.test_f1_and_f2_mechanical_admission`
  - `just test-systemic-investigation SystemicInvestigationTest.test_false_decisive_label_requires_adverse_independent_assessment`
  - `just test-systemic-investigation SystemicInvestigationTest.test_commission_is_owner_bound_and_review_user_isolated`
  - `just test-systemic-investigation SystemicInvestigationTest.test_same_issue_investigation_repair_association`
  - `just test-native-operations NativeOperationTypeTest.test_strict_models_reject_illegal_states`
  - `just test-task-bound-commits TaskBoundCommitTest.test_commit_message_file_selects_and_blocks_native_unit_acceptance`
- **Native boundary acceptance:** `just test-speckit-flow` parses/registers every current graph; strict mypy uses `just mypy --python-executable opencode/.venv/bin/python --strict --no-incremental specs/049-systemic-issue-investigation/contracts/systemic_investigation_types.py scripts/systemic_investigation.py scripts/native_operations.py`; private `_accept-049-t001` runs all six focused cases. Actual negative evidence must include missing/mistyped/conflicting input, adverse review and no commission/holder mutation. The association test begins with open successor implementation run `1012aa27`, starts and resumes exactly one investigation, commissions while its holder state remains stable, and rejects both a second independent investigation and a competing implementation owner. The commit regression exercises the actual native commit path and proves the selected failing acceptance blocks HEAD movement.
- **Native delivery proof:** The new message-file path selects T001's actual acceptance before its task commit can exist; a failing selector prevents that commit. Native task commit contains `Spec-Kit-Tasks: T001`; `units.jsonl` and the native push receipt name the same tested SHA, which is an ancestor of fetched `origin/main`. The associated native investigation can then commission T002 without replacing successor run `1012aa27`, its holder or its historical evidence. The first `git-commit-execute` dispatch log, with the stored `workflow_dir` resolving to this checkout, is retained as evidence that this checkout's `git-stage.py` producer ran.

### T002 — Commission-aware admission at every implementation boundary and no-plan selection

- **Obligation / first usable behavior:** D-02/D-03, S-01/S-02, FR-005–FR-009. Every direct or selected implementation route and every existing CLI-driven gate-options/research-task fixture advances only through a matching valid commission. An issue without local planning proceeds investigation → actual planning → independent planning review → bounded implementation → tested-SHA delivery. Existing independent result/delivery review and frozen-run evidence remain intact. Plain holderless starts and every existing CLI-driven fixture take that same path before implementation creation.
- **Prerequisites and first use:** T001 causal/commission types, native review receipts and the explicit same-issue association exception. This is the first behavior consumer of `Assignment`, `RepairCommission`, `NativeRoute` and `DelegationRefusal`, and it must land before all Worker-facing T004–T008 behavior. For this feature's own implementation, T001's association admits `speckit-flow start --workflow systemic-investigation dzackgarza/ai#141` while successor run `1012aa27` remains open; the resumed investigation then issues a valid commission covering the reviewed T002–T008 assignments, `owner-sdd`, this checkout and native-main delivery before T002 is bound or advanced. Run `1012aa27` keeps its identity and historical evidence. Existing implementation-test fixtures must likewise obtain real matching commissions through the new native contract; no admission bypass or test-only acceptance weakening is allowed. Runtime creation and persistence of the initial operation contract is also an input to T002's no-plan Worker proof, not deferred work.
- **Paths:** `scripts/speckit-flow`; `spec-kit/workflows/git-stage.py`; `spec-kit/workflows/owner-sdd.yml`, `writing.yml`, `source-transfer.yml`, `mathematical-monograph.yml`, `research-task.yml`, `workflow-design.yml`; `scripts/native_operations.py`; `scripts/tests/test_task_bound_commits.py`; `scripts/tests/test_owner_sdd_gate_options.py`; `scripts/tests/test_research_task_workflow.py`; `scripts/tests/test_native_operations.py`; `justfile`.
- **Change:** Guard holder-bearing start/next, failed implementation resume, bind, focused preparation, checkpoint preparation and implementation/convergence/delivery advancement. Use frozen current graph and existing binding to match issue/work unit, checkout, workflow, assignment and delivery. Apply T001's association without weakening other-owner refusal. Before run creation or any holder/handed/binding/interruption/checkpoint mutation, construct and validate the complete current operation contract: work type, run/occurrence, holder, checkout, required repository orientation, one owner surface, assigned paths, exact current advance argv and expected result, existing native bound and retained result log. Refuse incomplete input with no native mutation. Only then persist the typed contract in the owning run's current occurrence record and pass its digest to `describe()` so the Worker receives exactly that contract with its holder assignment. Preserve and reuse the same record on guarded next/resume; create a fresh bounded corrective contract only after a retained hook failure. Keep holderless next read-only and do not let a read either create or alter a contract. Extend `assign` without changing current field meanings: no commission + no plan selects investigation; valid commission selects actual planning/implementation before verification; required planning review stays intact. Gate-options has no shared case-setup path that establishes a commission: `enrolled_feature()` is shared setup only (hosted bare repository, env, feature tasks and their initial commit/push) preceding per-case/per-workflow starts, and `flow()` and the direct `git`/`specify` helpers are transport only. Commissions are established per case at each guarded start site — the raw subprocess path in `test_convergence_reaches_audit_gate_without_codex_cli` and each start site in the enrolled cases — by establishing the associated investigation and obtaining a real matching commission for that case's exact normalized issue/work unit, workspace, workflow, feature/task assignment and delivery route. Every guarded case does this before its start/advance: convergence, `test_unit_lands_when_another_writer_publishes_first`, `test_workflow_commits_and_pushes_each_task_unit_in_order`, exhausted writing, landed-unit waiting, too-large handling, reviewed planning flaw and native start/next retry. Gate-options fixture setup resolves `speckit-flow` from this repository, not `PATH`, and staged workflow definitions from this checkout's `spec-kit/workflows`, as the other fixtures do (`test_task_bound_commits.py` prepends this repository's `scripts` to `PATH`; the research fixture copies this repository's `scripts/speckit-flow`): the convergence case's `shutil.which` symlinking and `flow()`'s `PATH` lookup are repointed to this checkout's script so a real commission is obtained from the runner under test. Preserve their assertions instead of weakening them or injecting a generic commission that mismatches checkout, scope or current occurrence.

The guard predicate is exact: owner-sdd `execute`; writing `write` on the draft route; source-transfer `transfer`; mathematical-monograph `develop-subject`; research-task `scout` and `execute-task`; workflow-design `implement`; subsequent implementation/convergence/delivery transitions; and CLI holder-bearing start/next, failed-implementation resume, bind, focused preparation, checkpoint staging and native advance. Historical frozen graphs use the CLI guard rather than graph rewrites. Hourly, decompose, review and research-plan starts/advances remain outside this commission predicate unless a listed test deliberately migrates them; independent review and planning owners are not commissioned repair owners. `to_execute()` in `test_task_bound_commits.py` establishes the matching commission immediately before its `self.flow("start", identity)` call, for the helper's exact committed feature/task/scope and temporary checkout; that shared helper supplies all ordinary planned-unit tests that use it. No case bypasses the guard by holder shape.

For exhausted writing, keep the existing `flow()` per-call 30-second bound: the recipe-default case is not given an aggregate 60-second timeout. All other owner gate selectors keep the 60-second recipe bound. Research `scout`/`execute-task` guards are inserted outside `proof-attempts`; they do not change its internal operation order or attempt accounting, so the obstruction result returns to scouting without consuming an attempt. Refusal from an implementation start uses the existing failed-start error/refusal recording rather than a second ledger: `lock(start=...)` calls `record_refusal` with the actual refusal reason, records the blocked lane entry, and allocation does not re-offer the same refused binding without newer lawful planning authority. `AllocateTest.test_a_refused_start_is_recorded_in_the_lane_index` and `AllocateTest.test_a_refused_start_is_not_allocated_again` verify this preservation in T007.

The research fixture builds the associated investigation/per-occurrence repair route in `exercise()` for both current and frozen runs. Commissions bind normalized issue/work unit, exact temporary checkout, workflow, feature/task assignment and delivery route to a typed match or required independent verdict. Existing holder/binding/result/publication receipts and independent review ownership are unchanged; unchecked helper-generated JSON is not accepted as proof. `test_openmath_allocate.py` remains owned by T007.
- **Focused red then green selectors:**
  - `just test-task-bound-commits TaskBoundCommitTest.test_uncommissioned_frozen_execute_guards_are_atomic`
  - `just test-task-bound-commits TaskBoundCommitTest.test_assignment_routes_no_plan_investigation_then_reviewed_repair`
  - `just test-native-operations NativeOperationTypeTest.test_commission_admits_before_verify_enforcement`
  - `just test-native-operations NativeOperationTypeTest.test_initial_contract_is_required_and_reaches_worker`
  - `just test-task-bound-commits TaskBoundCommitTest.test_two_units_land_as_two_bound_commits`
  - `just test-task-bound-commits TaskBoundCommitTest.test_focused_preparation_returns_to_the_bound_unit_before_commit`
  - `just test-task-bound-commits TaskBoundCommitTest.test_bind_respects_cross_feature_prerequisites`
  - `just test-task-bound-commits TaskBoundCommitTest.test_only_a_landed_provider_releases_cutover`
  - `just test-task-bound-commits TaskBoundCommitTest.test_commit_rechecks_the_provider`
  - `just test-task-bound-commits TaskBoundCommitTest.test_grouped_returned_work`
  - `just test-task-bound-commits TaskBoundCommitTest.test_bind_after_consumed_decomposition`
  - `just test-task-bound-commits TaskBoundCommitTest.test_explicit_checkpoint_inputs_and_native_failure_output`
  - `just test-task-bound-commits TaskBoundCommitTest.test_suffixed_planner_task_binds_in_declared_order`
  - `just test-task-bound-commits TaskBoundCommitTest.test_route_without_task_list_has_no_binding`
  - `just test-speckit-recovery OwnerWorkflowGateTest.test_convergence_reaches_audit_gate_without_codex_cli`
  - `just test-speckit-recovery OwnerWorkflowGateTest.test_unit_lands_when_another_writer_publishes_first`
  - `just test-speckit-recovery OwnerWorkflowGateTest.test_workflow_commits_and_pushes_each_task_unit_in_order`
  - `just test-speckit-recovery OwnerWorkflowGateTest.test_exhausted_writing_run_requires_linked_successor`
  - `just test-speckit-recovery OwnerWorkflowGateTest.test_landed_task_unit_waits_for_the_next_unit`
  - `just test-speckit-recovery OwnerWorkflowGateTest.test_too_large_unit_stops_implementation_until_its_decomposition_completes`
  - `just test-speckit-recovery OwnerWorkflowGateTest.test_reviewed_planning_flaw_ends_the_implementing_run_for_a_revise_successor`
  - `just test-speckit-recovery OwnerWorkflowGateTest.test_native_start_and_next_return_the_retry_gate`
  - `just test-research-task-workflow ResearchTaskWorkflowTest.test_fixed_task_review_recovery_and_publication`
  - `just test-research-task-workflow ResearchTaskWorkflowTest.test_frozen_result_consumer_recovers_completed_native_review`
  - `just test-research-task-workflow ResearchTaskWorkflowTest.test_external_delivery_requires_independent_acceptance`
  - `just test-research-task-workflow ResearchTaskWorkflowTest.test_obstruction_returns_to_scouting_without_using_an_attempt`
  - `just test-research-task-workflow ResearchTaskWorkflowTest.test_mathematical_proof_requires_completed_statement_workflow`
  - `just test-research-task-workflow ResearchTaskWorkflowTest.test_changed_bound_feature_artifact_returns_to_planning`
  - `just test-research-task-workflow ResearchTaskWorkflowTest.test_planner_reviews_and_publication`
  - `just test-research-task-workflow ResearchTaskWorkflowTest.test_planning_rejections_require_the_affected_independent_review`
  - Existing compatibility: `just test-repository-assignment`
- **Native boundary acceptance:** private `_accept-049-t002` runs those selectors. The frozen direct-bypass test asserts exact old holder/handed/binding/state/source bytes and no assignment for every guard. The contract case first proves that any missing orientation, surface, path, exact advance/result/log or bound field refuses before native/holder mutation; the valid case then returns a real Worker receipt carrying the same contract identity and digest and proves its write/advance/hook result. The no-plan test proves actual distinct planning review and `git merge-base --is-ancestor TESTED_SHA FETCH_HEAD` against the fixture rather than stopping at commission. `test_uncommissioned_frozen_execute_guards_are_atomic` additionally makes a plain implementation-owning `start` with no investigation, then with an existing investigation but no matching valid commission; both take the exact investigation route before implementation creation with all state unchanged. Every relevant guarded gate-options case receives a real matching commission per case at its start site (`enrolled_feature()` is shared setup only and establishes no commission itself), through this checkout's `speckit-flow` resolved from this repository rather than `PATH`: convergence, independent writer landing, ordered commits, exhausted writing, landed-unit waiting, too-large await-decomposition, reviewed planning-flaw reassignment and canonical-issue start/next retry. The six enumerated bind-path cases in `test_task_bound_commits.py` (focused preparation, bind respects cross-feature prerequisites, only-a-landed-provider releases cutover, commit rechecks the provider, grouped returned work, bind after consumed decomposition) are T002 selectors run by `_accept-049-t002`, each obtaining its matching commission before its bind/prepare/advance. The three N-D2 `TaskBoundCommitTest` cases `test_explicit_checkpoint_inputs_and_native_failure_output`, `test_suffixed_planner_task_binds_in_declared_order`, and `test_route_without_task_list_has_no_binding` are likewise T002 selectors run by `_accept-049-t002` (the first two obtaining a matching commission via the helper/exact start site; the third is the route-without-task-list control asserting no binding is invented). The four added research cases traverse no guarded transition (`missing-statement` fails at start before scout, `feature-change` stops at `await-plan`, and the two `research-plan` planning kinds `planning` and `planning-repair` are outside the guard) but are T002 selectors because `exercise()` migration touches them. Hourly/decompose/review/research-plan ownership is not silently moved into this predicate. `test_two_units_land_as_two_bound_commits` additionally proves the shared `to_execute` helper's commission occurs immediately before its start; it remains a T003 checkpoint control too. Preservation checks require byte-identical old holder/handed/binding/source/run on refusal, and the existing refused-start lane entry carries the actual reason with no reallocation or Worker assignment. Bounds come from the measured workflow shapes: 60 seconds for each gate selector except the recipe-default exhausted-writing case, which explicitly keeps `flow()`'s per-call 30-second bound without an added aggregate timeout; 180 seconds per research selector; and the existing 120-second full repository integration allowance.
- **Native delivery proof:** `units.jsonl` and push output bind T002 to its tested SHA on native main. A valid commission with pending enforcement reaches the Worker only through the returned route and the already-persisted operation contract; the receipt identifies that same contract digest. T004's positive Worker control and T005's evaluator consume this record rather than creating a second contract or assignment state.

### T003 — Conditional native-main preflight and delivery-linked reclamation

- **Obligation / first usable behavior:** F4 Git half, SC-007, FR-029–FR-030. Matching native-main work fails detached HEAD before authoring and is reclaimed only after every existing safety check and actual delivery proof.
- **Prerequisites and first use:** T002 frozen-graph/commission inspection and operation fingerprinting. First consumers are the guarded next/bind/resume entry points and the wake/worktree lifecycle; T006 depends on this conservation rule.
- **Paths:** `scripts/speckit-flow`; `spec-kit/workflows/git-stage.py`; `scripts/native_operations.py`; `scripts/tests/test_task_bound_commits.py`; `scripts/tests/test_reclaim.py`; `justfile`.
- **Change:** Evaluate `destination()!=None` plus actual native Git commit/push steps in selected new or frozen graphs. Preflight symbolic HEAD equals `main` at start, next-with-holder, bind and failed-resume before mutations. For governed reclamation, resolve current HEAD plus every completed-run `units.jsonl` and native published SHA, fetch owned native main and require ancestry for all. Retain all current run/dirty/active/lock/removal checks and non-native remote-topic behavior. Replace `TaskBoundCommitTest.test_isolated_branch_checkpoint_preserves_local_main` with `TaskBoundCommitTest.test_isolated_branch_start_is_refused_and_preserves_local_main`: starting on the non-`main` `isolated` branch in the enrolled fixture is refused by the FR-029 preflight before run creation (consistent with T003's start preflight and the existing commit-time main check in `git-stage.py` `execute`), no checkpoint on an isolated branch is claimed under the native-main predicate, and the local `main` ref and the dirty file in the separate main worktree are preserved.
- **Focused red then green selectors:**
  - `just test-task-bound-commits TaskBoundCommitTest.test_native_main_preflight_precedes_mutation`
  - `just test-task-bound-commits TaskBoundCommitTest.test_isolated_branch_start_is_refused_and_preserves_local_main`
  - `just test-reclaim ReclaimTest.test_native_main_reclaim_requires_every_delivery_revision`
  - `just test-reclaim ReclaimTest.test_non_native_reclaim_retains_remote_branch_rule`
  - Existing native checkpoint control: `just test-task-bound-commits TaskBoundCommitTest.test_two_units_land_as_two_bound_commits`
- **Native boundary acceptance:** private `_accept-049-t003` proves no run/holder/binding/interruption mutation on detached refusal, runs the replacement isolated-branch case under its final name above and proves local `main` is preserved on that refusal; topic-only, unresolved, dirty, open-run, active, locked and failed-fetch controls remain; the non-native graph has no new branch restriction.
- **Native delivery proof:** T003's receipt/push SHA reaches main. Reclamation tests independently compare required revisions to the fetched remote rather than treating the task's own publication as sufficient for arbitrary worktrees.

### T004 — Effective Orchestrator denials with retained Worker/native operations

- **Obligation / first usable behavior:** F1/F2 role behavior, SC-006, FR-018–FR-019. Real question/edit/write/publication attempts fail while bounded Workers and native orchestration still work.
- **Prerequisites and first use:** T002's association, guarded delegation and already-persisted initial operation contract with a positive Worker receipt; T001 supplies F1/F2 original mechanical evidence. The role-enforcement proof consumes that exact contract and does not wait for T005 to supply it. First fresh delegated Worker lifecycle after role enforcement is T005/T006.
- **Paths:** `opencode/agents/orchestrator.md`; `scripts/tests/test_orchestrator_permissions.py`; `justfile`.
- **Change:** Append last-match explicit denials for question/edit/write after broader rules and a final shell default denial with only named inspection/native orchestration/environment-recovery exceptions. Remove prompt authorization for direct edits and direct publication; retain read-only delivery verification, `subagent` Workers and attended `interactive` unchanged. Raw `git commit`/`git push` and source-writing shell are prohibited.
- **Focused red then green selector:** `just test-orchestrator-permissions OrchestratorPermissionTest.test_effective_permissions_and_real_denied_operations`.
- **Native boundary acceptance:** private `_accept-049-t004` uses `opencode debug agents` and real native operation attempts, not `build-agents` or a source-text assertion alone. It requires immediate denial of question, direct edit/write, source-writing shell and raw commit/push; successful Worker write/advance/feedback and native inspection/delegation controls.
- **Native delivery proof:** The T004 unit publishes through its own native Worker/checkpoint, not through an Orchestrator-authored edit or raw publication. The F1 original nonblocking consumer check is retained for T008, not used as a commission prerequisite.

### T005 — Ownership-aware reaper with finite orientation and same-occurrence recovery

- **Obligation / first usable behavior:** D-04, S-04/S-06/S-07, FR-020–FR-025. A compliant orientation and valid in-bound work survive; continued irrelevant activity and total idle silence after finite operations both recover the same native occurrence without losing evidence.
- **Prerequisites and first use:** T001 causal recovery, T002 guarded next/resume plus the persisted initial contract and Worker receipt, T003 source/delivery preservation, T004 real Worker/inspector role split. T002 supplies the contract; T005 evaluates it. First production consumer is the new general wake in T006.
- **Paths:** `scripts/repository-issue-cycle-reap`; `scripts/native_operations.py`; `scripts/tests/test_repository_issue_cycle_reap.py`; `scripts/tests/test_native_operations.py`; `justfile`.
- **Change:** Implement strict native API parsing and exact root/descendant/holder/run ownership. Read and validate T002's persisted initial contract; do not create it or overwrite it with a second reaper-side contract. Construct the internal job-to-operation relation only from that assignment plus native message/tool evidence: owned holder session, current run and occurrence, actual attempted argv, declared result/log and bound. A valid current job is preserved only while its elapsed seconds are within that exact operation's bound. A same-bound or different-job operation receives no protection and the exhausted declared occurrence is reclaimed. Delete only selected unfinished owned automations; recheck active turn and interrupt only live ones; return guarded same-occurrence recovery. Unknown ownership preserves and investigates. Do not call `openmath-cycle-reap`, `/api/session/status`, title similarity or elapsed/tool/token quotas.
- **Focused red then green selectors:**
  - `just test-repository-issue-cycle-reap RepositoryIssueCycleReapTest.test_compliant_orientation_and_in_bound_operations_are_preserved`
  - `just test-repository-issue-cycle-reap RepositoryIssueCycleReapTest.test_continued_activity_exhaustion_recovers_same_occurrence`
  - `just test-repository-issue-cycle-reap RepositoryIssueCycleReapTest.test_idle_silence_exhaustion_skips_interrupt_and_recovers`
  - `just test-repository-issue-cycle-reap RepositoryIssueCycleReapTest.test_unknown_owner_and_strict_api_failures_preserve`
  - `just test-repository-issue-cycle-reap RepositoryIssueCycleReapTest.test_same_bound_wrong_command_is_reclaimed`
  - `just test-native-operations NativeOperationTypeTest.test_finished_idle_and_inbound_are_distinct_outcomes`
  - `just test-native-operations NativeOperationTypeTest.test_same_bound_wrong_operation_is_not_preserved`
- **Native boundary acceptance:** private `_accept-049-t005` retains full API call sequences. Assertions cover no first advance, no previous handover/stalled/stuck classification, no idle-period prerequisite, no interrupt for ended turns, no mutation for unknown owners/valid jobs, strict malformed/HTTP/missing responses, and unchanged source/native evidence with next/resume continuation. A matching job is preserved only when current holder/run/occurrence and every `NativeCommand` field match and its measured elapsed seconds are below the declared bound. The negative cases vary argv, expected result and result log independently at the same bound and use both real unrelated native jobs and the pure evaluator; the valid in-bound build still survives, an expired exact job is reclaimed, and an ended turn receives no interrupt call.
- **Native delivery proof:** T005 reaches main through its own operation contract and native checkpoint. Recovery acceptance uses T002's guards, not an alternate reaper-side holder mutation.

### T006 — Fresh general service plus exact two-root migration and empty-intake discrimination

- **Obligation / first usable behavior:** D-02/D-05/D-06, F3, FR-008–FR-017. Non-null assignments start fresh archived Orchestrators; genuine empty intake creates none. Both old unattended roots are retired without discarding active/source work before timer enablement.
- **Prerequisites and first use:** T002 selection/delegation, T003 preservation, T004 role enforcement, T005 reaper. First consumer of `WakeDecision` and `MigrationDecision`.
- **Paths:** `dotfiles/systemd/repository-issue-cycle.service`; `dotfiles/systemd/repository-issue-cycle.timer`; `scripts/repository-issue-cycle-reap`; `scripts/native_operations.py`; `scripts/tests/test_repository_issue_cycle.py`; `justfile`.
- **Change:** Add hourly nonpersistent one-shot service with `/home/dzack/ai`, one flock across reap/assign/optional root, appended logs and exact title `Repository issue cycle: OWNER/REPO`. Execute returned argument vectors directly without an hourly graph, Core2/PR or new outer run. Classify empty/paused/active/actionable intake before session creation. Add `inventory-legacy`, `stop-dispatch-legacy`, `retire-legacy` and `assert-migrated` operations using exact IDs and native lineage; transfer through T002 guarded next/resume. Gate timer enablement on actual migration readiness.
- **Focused red then green selectors:**
  - `just test-repository-issue-cycle RepositoryIssueCycleTest.test_selected_intake_and_no_session_empty`
  - `just test-repository-issue-cycle RepositoryIssueCycleTest.test_two_legacy_roots_migrate_before_timer_enablement`
  - `just test-repository-issue-cycle RepositoryIssueCycleTest.test_attended_unrelated_active_work_is_preserved`
- **Native boundary acceptance:** private `_accept-049-t006` proves zero sessions/runs/successful `empty` for genuine empty intake, no competing writers for paused/active inventory, native action for skipped obligations, flock skip, both-root ordered migration and preservation of attended/unrelated/valid active work. No active old root or unfinished owned automation is accepted by `assert-migrated`.
- **Operational prerequisite owned by this unit:** After its source lands, the existing Coordinator executes the real inventory/stop-dispatch/drain-or-transfer/retire/assert sequence using the current run's transfer where needed. Inventory includes `a2048c4b`; the earlier open run `1d5a0b29` is preserved and, if active in either lineage, transferred only by the same guarded native contract with its run, occurrence, checkout, acceptance and source intact. `assert-migrated` and actual native evidence are required before T008's general timer enablement. Fixture success alone is not claimed as live migration.
- **Native delivery proof:** T006 publishes through its native checkpoint and records the exact real service/migration receipt in the existing coordination run. Later fresh roots contain no previous conversation state.

### T007 — OpenMath reconciliation, pre-session intake and environment ownership

- **Obligation / first usable behavior:** D-05 and the forest/environment directions, FR-026–FR-028. Filtered OpenMath states get concrete native remediation; empty inventory creates no session/run; ordinary Worker writing no longer receives an 80% environment burden.
- **Prerequisites and first use:** T001 investigation owner and T005 bounded recovery patterns, T006 strict wake/intake behavior. This is the first downstream consumer requiring replacement of `low_disk` semantics in `coordinate-workstream.yml`.
- **Paths:** `spec-kit/workflows/openmath-orchestrator.yml`; `spec-kit/workflows/coordinate-workstream.yml`; `dotfiles/systemd/openmath-cycle.service`; `scripts/openmath-cycle-reap`; `scripts/tests/test_openmath_orchestrator.py`; `scripts/tests/test_openmath_cycle_reap.py`; `scripts/tests/test_openmath_allocate.py`; `justfile`.
- **Change:** Reconcile review-pending/failed, idle/review-issued, failed, stalled, stuck, exhausted, retired, blocked and no-index/tree-error states through existing review/author/engine/recovery/successor/decomposition/tree/prerequisite operations and causal investigation when unresolved. Require actual action before successful cycle pause. Run lanes/allocation preflight before creating a fresh OpenMath session. Remove `low_disk` worker admission and replace only its consumer semantics with actual operation-fit/failure evidence. Preserve meter/agent ceilings, one driver and disk-maintenance ownership.
- **Focused red then green selectors:**
  - `just test-openmath-orchestrator OpenMathOrchestratorTest.test_filtered_states_take_native_reconciliation_actions`
  - `just test-openmath-orchestrator OpenMathOrchestratorTest.test_cycle_requires_concrete_action_before_pause`
  - `just test-openmath-orchestrator OpenMathOrchestratorTest.test_ordinary_write_at_forty_gib_is_not_capacity_blocked`
  - `just test-openmath-cycle-reap OpenMathCycleReapTest.test_empty_preflight_creates_no_session_or_cycle`
  - `just test-openmath-allocate AllocateTest.test_independent_work_continues_during_environment_failure`
  - `just test-openmath-orchestrator OpenMathOrchestratorTest.test_operation_fit_failure_routes_to_environment_owner_without_worker_disk_gate`
- **Native boundary acceptance:** private `_accept-049-t007` covers every listed filtered state, and an all-paused/valid-active case that may finish only after an earlier concrete action. It verifies no timestamped run on empty preflight and compatible `coordinate-workstream` consumption with no `low_disk` requirement. Actual fit/failure reaches the environment owner while independent assignment proceeds. Replace `test_low_disk_starts_the_disk_repair_and_then_drives_the_lanes` with `test_operation_fit_failure_routes_to_environment_owner_without_worker_disk_gate`: there is no `low_disk` selection, 40 GiB ordinary writing proceeds, and a concrete non-fit/failure has an owning environment operation while independent lanes continue. `_accept-049-t007` runs that replacement plus a full-file `just test-openmath-orchestrator` compatibility check, and rejects any surviving `low_disk`/`none_due` options in the modified graph. `_accept-049-t007` additionally includes:
  - `just test-openmath-allocate AllocateTest.test_a_refused_start_is_recorded_in_the_lane_index`
  - `just test-openmath-allocate AllocateTest.test_a_refused_start_is_not_allocated_again`
- **Native delivery proof:** T007 native-publish its graph/service source; no OpenMath Status checkout is modified and no second OpenMath driver/session is introduced.

### T008 — Scoped installer, unit registration and original F1–F5 operational acceptance

- **Obligation / first usable behavior:** Deliver all preceding behavior to its real installed consumers and compare F1–F5 before/after without claiming ai#141 or the separately owned credential interface.
- **Prerequisites and first use:** T001–T007 source/acceptance and T006 real `assert-migrated`. Pre-bind gate, mirroring T001's `workflow_dir` evidence gate: T008 begins only with the T006 `assert-migrated` receipt recorded. First use is the native `install-delivered` milestone, not the implementation edit loop.
- **Paths:** `scripts/install-delivered-source`; `scripts/tests/test_install_delivered_source.py`; `scripts/tests/test_systemic_operational.py`; `spec-kit/workflows/README.md`; `justfile`.
- **Change:** Enroll every delivered path in the existing scoped installer with native attributable revision/tree checks and current source-reconciliation safeguards. Link/register new service units beside OpenMath units; make timer activation conditional on real migration readiness. Update native operating documentation only for delivered behavior. The T008 fixture tests accepted/reconciled/conflicting/unrecognized scopes and no unrelated replacement.
- **Focused red then green selectors:**
  - `just test-install-delivered-source`
  - `just test-systemic-operational SystemicOperationalAcceptanceTest.test_original_f1_to_f5_consumers`
  - Native backwards controls: `just test-opencode-service-credentials` only under the run `3ca1955b` acceptance conditions below.
- **Native boundary acceptance:** private `_accept-049-t008` is the broader delivery entry. It runs installer/operational selectors, reuses valid T001–T007 evidence and verifies complete F1–F5 consumers plus negative results at the planned milestone. After independent contribution acceptance and native final push, `install-delivered` alone runs `just install`. The Coordinator then executes `quickstart.md` operational checks before `deliver`.
- **Native commit/push proof:** T008's tested revision and the final accepted contribution are proved on fetched `origin/main`. Installed link/readback matches reviewed source. General timer activation remains refused unless old roots are inactive/archived, every owned automation is gone, workers are delivered or replacement-held, and attended/unrelated/active work and source survive.
- **External credential remainder:** Run `3ca1955b` alone owns the service-spawn environment-source implementation and its review. Its unchanged automatic-start/HTTP regression, unrelated service-environment preservation, natural fresh start and unchanged OpenMath authenticated production cycle remain external acceptance. This feature neither edits that interface nor reports host-wide authenticated recovery before that owner lands.

### T009 — Complete successor-history scoped installation and bounded registration

- **Obligation / first usable behavior:** FR-033 and SC-009. From accepted successor run `45254f08`, the existing `install-delivered` occurrence installs the final accepted content and mode of every predecessor and successor attributable path, then links and registers the reviewed user units and proves `repository-issue-cycle.timer` is enabled. It never substitutes the `SCOPED` allowlist for history, exits before registration, or enters later full-bootstrap work. T001–T008 acceptance is unchanged and remains landed.
- **Prerequisites and first use:** The existing commits are the providers: predecessor `units.jsonl` records T001–T008 at `c6b331b2`, `cdb7135d`, `00c62e30`, `c2a9eec6`, `8218c4fc`, `c4b1c069`, `fb489243`, and `523f05dd`; the accepted predecessor final publication is `d13941b0ce954ae0ec537cfa58c58893db3a3b3a`. All are ancestors of the successor checkpoint history. The authoring checkout already contains the valid `1012aa27/assert-migrated-receipt.json` delivered with T008; no new migration actor or live migration repetition is introduced. The first installer use occurs only after T009's own source correction, including the accepted-new `read_target()` parent handling, has landed, received independent contribution acceptance, and been published by the active successor. That accepted T009 script is therefore the provider already executing before the first real target read; neither the nonzero replay nor real delivery requires a later directory provider or manual precreation. A zero-successor-checkpoint fixture is an inheritance control, not sufficient execution-order proof: the required nonzero fixture and real delivery carry the actual T009 installer/fixture/`justfile` checkpoint and final accepted successor audit/push receipts. No code newer than these T009 edits is needed by the replay or installer.
- **Paths:** `scripts/install-delivered-source`; `scripts/tests/test_install_delivered_source.py`; `justfile`; `specs/049-systemic-issue-investigation/debt.md`. Planning changes remain in this `plan.md`, `tasks.md`, and `quickstart.md`; all are enrolled in `SCOPED`.
- **Installed old-runtime boundaries and exact change:** The installed source is byte-identical to `d13941b0` for the installer, fixture, and `justfile`. Preserve its existing `native_state()`, accepted-audit/push `receipt()`, `blob()`/`read_target()`, `reconcile()`, clean-author, scoped-subset and return-3 boundaries, and the fixture's real `specify workflow run/resume` replay.
  1. Add exactly the ten omitted paths to `SCOPED`: `scripts/openmath-lanes`; `specs/049-systemic-issue-investigation/checklists/requirements.md`; `contracts/cycle-and-migration.md`; `contracts/native-operations.md`; `contracts/systemic_investigation_types.py`; `data-model.md`; `debt.md`; `research.md`; `spec.md`; and `tasks.md`. Retain every existing entry, including the successor installer, fixture, plan and quickstart paths. `SCOPED` remains only an allowlist.
  2. Keep unique active `native_state(author)` selection. Only that active successor's accepted `audit-contribution` and successful `git-push-audit-contribution` supply the final head. Require actual author `HEAD` to contain the push's `published` revision, fetch `origin refs/heads/main`, and require that exact head to be an ancestor of fetched `FETCH_HEAD`. Each linked predecessor's accepted audit/push receipt supplies only an ancestry obligation, never an alternative installation head.
  3. Starting at the selected state's `inputs.supersedes`, load each named `.specify/workflows/runs/RUN_ID/state.json` in the same author checkout. Validate direct run identity, directory agreement and execution version 2; refuse missing state/run ID, mismatched owner, repeated state, self-link or multi-run cycle. Reverse the chain for oldest-first attribution. Run the existing done-native-checkpoint selection independently per owner and in native sequence order. Validate recorded commit, actual parent and tree, `Spec-Kit-Run` equal to that owner and a `Spec-Kit-Step` containing its native `git-commit-*` step. Require each linked checkpoint and predecessor publication to be an ancestor of the one final head, require successive checkpoints to follow Git ancestry, and reject one commit claimed by multiple owners. For each path, append rather than overwrite `(parent, commit)` intervals. Install that composed map under the FR-033 interval rules: a path whose primary `HEAD` contains the publication with the path unmodified reports `verified` and is not written; every other path reconciles the run's own blob-chained intervals in ancestry order, and a commit of another run between attributable commits splits the intervals and is not installed by this run (FR-033, dzackgarza/ai#188); a chained interval already present reports `verified` on a repeated installation. Reconciliation and content/mode readback stay the existing logic. Keep all attribution, dirty-author and reconciliation checks ahead of target-directory mutation. Extend `read_target()` inside that existing install flow, without bypassing its safety, for an accepted new target only: its accepted-history base is absent and its final accepted blob is a regular file. Its noncreating planning and stability reads may report an absent target beneath a missing parent only after lexical confinement to `primary` and `lstat` type/no-symlink checks of every existing parent prefix back to that protected root. Existing-base targets retain the strict existing-parent behavior. Once every path has reconciled and the complete noncreating stability check has passed, `read_target()` creates each missing parent component only immediately before the actual temporary write, `os.replace` and readback of that differing accepted new path, rechecking confinement and every parent type before and after creation. Refuse a non-directory or symlink prefix, including a symlink to a file or outside `primary`, before creating anything. Invalid attribution, a dirty author, ambiguous reconciliation, conflicting new/primary source or an unsafe prefix therefore creates no missing parent and changes no protected state. Manual precreation is neither required nor accepted as a substitute. With no `supersedes`, return the original one-state attribution result without inspecting any other run and preserve all former subset, reconciliation, refusal and return behavior.
  4. Extend repository-service verification without requiring registration to preexist. An absent registration or empty `ExecStart` verifies the accepted service blob at final head, including its literal `/home/dzack/ai/scripts/repository-issue-cycle-reap` invocation; a real query/controller failure remains a failure. Once registered, accept exactly the resolved `primary / REPOSITORY_REAPER` form or that documented literal `/home/dzack/ai` form, comparing the actual executable argument rather than a substring of an unrelated executable. Refuse every other invocation. Preserve the existing OpenMath pre-start check.
  5. In `justfile`, remember scoped success instead of executing the current line-377 `exit 0`. After complete readback, continue through repository-target verification and the existing common links and registration block at current lines 383–435. Keep exactly this registration order: `systemctl --user status`; `systemctl --user is-enabled repository-issue-cycle.timer`; when first enablement is needed, validate the authoring checkout's migration receipt; `systemctl --user daemon-reload`; `systemctl --user enable --now tmux-autosave.timer`; `systemctl --user enable --now openmath-cycle.timer`; and `systemctl --user enable --now repository-issue-cycle.timer`. Make the migration decision once in this common block; the install helper has no `REPOSITORY_TIMER` receipt requirement (removed by ai#166). On first enablement a missing or invalid receipt withholds only that enablement, named with the receipt path on stderr, and the installation continues to exit zero (ai#166); an already-enabled repetition needs no receipt or new migration decision but retains linking and idempotent registration. Return zero immediately after registration and before current line 437. Only an eligible helper return 3 continues into the safety-rule, skill-move, shell-rc, forced-tool, Spec Kit-bootstrap and plugin-bootstrap remainder; every other nonzero result fails and no dirty or isolated author can fall back to full-primary setup.
  6. Extend the existing fixture rather than adding a replay mechanism. Give its native graph explicit predecessor/successor `supersedes` inputs and use real accepted predecessor/successor runs. Keep `1012aa27`'s link to `a2048c4b` in the replay so the real three-state chain, overlapping intervals and per-owner trailers are exercised. Run one active successor with zero checkpoints and one with the actual T009 installer/fixture/`justfile` checkpoint. Remove the initial primary `specs/049-systemic-issue-investigation/` tree only in the actual-T009-checkpoint variant, so that target has neither the feature root nor its `checklists` or `contracts` directories before installation; do not remove accepted author history, precreate those target directories or alter the initial trees of the zero-checkpoint and retained variants. Both use only the successor's accepted final audit/push receipt and fetched-main ancestry. Assert final content and mode for all 52 predecessor paths named in `tasks.md` and the successor's later `spec.md`, `plan.md`, `tasks.md`, `quickstart.md`, `debt.md`, installer, fixture and `justfile` blobs whenever changed. The absent-tree variant must therefore prove those exact expectations through the complete no-missing-parent path, including exact readback of every installed feature file and its newly created parents' intended directory type. In the replay with no foreign intervening commit, shared paths use the final successor blob; no-primary-overlap cases assert that blob exactly; existing permitted-primary-edit cases retain their exact `git merge-file` reconciliation target. Use independently constructed expected paths/content/modes, not a Readback set derived from `changes` or `SCOPED`. In the existing history-refusal selector, start with the same absent feature tree and prove that dirty author, ambiguity and conflicting new/primary source create none of its missing parents. Add regular-file-prefix, symlink-to-file-prefix and symlink-outside-`primary` refusal controls with complete protected-state snapshots proving zero mutation; any other symlinked existing prefix is refused by the same check.
  7. Replace isolated-success assertions of no systemctl calls and unchanged links with positive registration evidence. Start the required repository/OpenMath service/timer links absent or stale and assert all four resolve to primary dotfiles. Keep unrelated links/work unchanged. Capture the exact in-install call list before a separate final `systemctl --user is-enabled repository-issue-cycle.timer` call whose stdout is exactly `enabled`. Cover first enablement with a valid receipt, a missing/invalid receipt that withholds only the repository-timer enablement, named with the receipt path on stderr, while the install exits 0, and an already-enabled repetition with no receipt or migration decision. The `bootstrap_calls` list may contain only the common `_link-opencode-home` call. Sentinel shell-rc files, safety rules, skill directories/backups, global-ignore state and plugin state prove no later bootstrap effect; merely removing the early exit cannot pass. Retain the eligible clean-primary return-3 case and its complete bootstrap expectations.
  8. Give public `test-install-delivered-source` an optional literal case argument using the existing 60-second recipe, preserving no-argument discovery. Private dispatch adds exactly `T009) just _accept-049-t009 ;;`; no new public or private test mechanism is added.
- **Focused red then green selectors:**
  - `just test-install-delivered-source InstallDeliveredSourceTest.test_successor_scope_enrollment` — first red shows exactly the ten missing allowlist entries; green covers those entries and every T009 path without treating this subset check as installation proof.
  - `just test-install-delivered-source InstallDeliveredSourceTest.test_successor_scoped_history_and_registration` — after only scope enrollment, red separates zero-checkpoint history loss from successor-only history loss. After linked-history correction but before the `read_target()` correction, the actual-T009 absent-tree variant stays red at `path.parent.resolve(strict=True)` and creates no parent. Green proves both linked cases, safe parent creation for the actual-T009 variant, exact final accepted-head/readback of all 52 predecessor and T009 paths, first registration, ordered calls and final enabled state.
  - `just test-install-delivered-source InstallDeliveredSourceTest.test_successor_history_validation_refusals` — red exposes uninspected linked states/final remote ancestry and the old unsafe/missing-parent behavior; green refuses every malformed history and every unsafe prefix without installing it, creating a missing parent or changing protected state. Its dirty-author, ambiguity and conflict variants also leave an initially absent feature tree absent.
  - `just test-install-delivered-source InstallDeliveredSourceTest.test_scoped_registration_route_and_enabled_repetition` — against the current dispatcher, red is absent registration after the old early exit. After a bootstrap-only correction that merely removes that exit, the unchanged selector remains red on forbidden bootstrap effects. It becomes green only with registration followed by the scoped return before line 437; it also proves both registered path forms, wrong-`ExecStart` refusal and receipt-free already-enabled repetition.
- **Native boundary acceptance:** private `_accept-049-t009` uses the existing `run_case` wrapper and 60-second per-case bound for all four new selectors and all nine retained selectors: `test_native_install_uses_only_reviewed_source`, `test_already_reconciled_adjacent_edit`, `test_conflicting_source_refuses`, `test_mixed_install_scope_refuses`, `test_native_self_delivery`, `test_missing_native_authority_refuses`, `test_authorized_clean_primary_install`, `test_repository_timer_scoped_install_without_migration_receipt`, and `test_repository_reaper_scoped_install`, each as `just test-install-delivered-source InstallDeliveredSourceTest.CASE`. It does not rerun unrelated T001–T008 suites. Negative history cases cover missing state/run ID, wrong owner/directory/version, repeated and cyclic states, wrong run or commit-step trailer, parent/tree mismatch, duplicate ownership, nonancestor and out-of-order checkpoints, an author `HEAD` that does not contain the push publication and remote-ancestry failure, duplicate or missing blobs, dirty author, ambiguous reconciliation and conflicting primary edits. The last three source/reconciliation refusals retain their existing real-path controls; no error-string-only assertion substitutes for observed refusal and unchanged protected state. The same accepted-selector acceptance starts those dirty-author, ambiguity and conflict variants with no feature tree and asserts that no feature root, `checklists` or `contracts` directory appears. A regular file in the parent chain, a symlink-to-file prefix, a symlink escaping `primary` and any other symlinked existing prefix refuse before directory creation, file replacement, link/registration change or other protected-state mutation. Only the positive actual-T009-checkpoint linked replay removes its initial target feature tree; its exact independently constructed 52-predecessor-plus-successor expected content/mode map proves write-time creation through `read_target()` rather than manual setup.
- **Native delivery proof:** After T009's actual native task checkpoint and independent final acceptance, verify the active `45254f08` push receipt equals `HEAD` and is an ancestor of fetched `origin/main`; resume only its `install-delivered` occurrence. Preserve the completed predecessor and its migration receipt. The accepted-successor fixture with the T009 checkpoint is the required execution proof, while the zero-checkpoint case proves inheritance independently. Real delivery retains complete 52-plus-successor content/mode readback, all four links, exact ordered registration calls and separate final `enabled` output, then returns before full bootstrap. The coordinator uses that receipt before `deliver`; ai#141 and run `3ca1955b` remain open at their existing owners.

## Execution order check

| Unit | Required provider already available | First consumer enabled for later work | Evidence that the order can land |
| --- | --- | --- | --- |
| T001 | Existing graph engine, `review` run, Pydantic and F1/F2 raw evidence; before T001 is bound, the executing implementation run's stored `workflow_dir` resolves to this implementation checkout (started from this checkout's `scripts/speckit-flow` or repointed/moved as the predecessor move recorded it), because T001's own `git-commit-execute` step runs `$SPECKIT_WORKFLOW_DIR/git-stage.py` | Commission and typed causal proof; same-issue investigation/repair association; working message-file acceptance dispatch | Evidence: the run's `state.json` `workflow_dir` value plus the first actual `git-commit-execute` dispatch log showing this checkout's `SPECKIT_COMMIT_MESSAGE_FILE` producer ran. T002 can open/resume the investigation beside successor run `1012aa27`, and this feature's own native commit selects its actual acceptance. |
| T002 | T001 association and typed contract, the per-case gate-options helpers plus `to_execute` at its actual start, and research `exercise()` | Every FR-006 transition and holder/start/next/resume/bind/prepare/advance guard is established before later workers. Eight relevant gate-options cases plus the shared task-bound helper have matching commissions. Exhausted writing keeps its per-call 30-second bound; gate options otherwise 60 seconds and full research lifecycles 180 seconds. | Convergence, ordered landing, exhausted writing, landed wait, too-large, planning flaw and next retry land before T004's receipt. `test_two_units_land_as_two_bound_commits` is also available as a T003 control; obstruction internals and refusal lanes remain intact. |
| T003 | T002 and current native Git/checkpoint/reclaim code | Early branch eligibility and safe delivery conservation | Timer and reaper never receive a blanket detached restriction or topic-only deletion rule. |
| T004 | T002's persisted contract/Worker receipt and current effective agent configuration | Real nonmodal delegator/read-only verifier | Its successful write/advance/feedback control uses the exact T002 contract rather than a future reaper binding. |
| T005 | T001–T004, native API ownership and T002's persisted operation contract | Bounded reclaim + same-occurrence recovery using only full command/current-occurrence matches | General service can reap without creating another contract; a same-bound wrong command is not preserved, while valid exact in-bound and ended-turn controls retain their behavior. |
| T006 | T002–T005 and fresh-service precedent | Conditional fresh root + actual old-root retirement state | T008 can register/enable without competing old drivers. |
| T007 | Investigation/recovery/wake, OpenMath graph/allocator and the two refused-start fixtures | Replacement `low_disk` case has only operation-fit/environment remediation and no percentage gate; refused start keeps its failure reason and is not re-offered. | Maintains `coordinate-workstream` compatibility and one driver. `test_operation_fit_failure_routes_to_environment_owner_without_worker_disk_gate`, a full-file orchestrator check and both refused-allocation cases verify that behavior at T007's boundary. |
| T008 | All earlier units and real migration assertion | Installed/registered behavior and original operational receipts | Delivery has no unprovided service, timer, installer or credential capability. |
| T009 | T001–T008 unit commits and predecessor accepted `d13941b0`, the existing authoring-checkout migration receipt, then T009's own task checkpoint—including safe accepted-new `read_target()` parent creation—independent acceptance and final successor publication | Complete linked-history installation and common registration before final `deliver` | The accepted-successor replay succeeds with both zero checkpoints and the actual T009 checkpoint; only the latter starts without the target feature tree and proves write-time parent creation plus exact complete readback. The zero-checkpoint case proves only inheritance. Because the corrected installer is accepted and published before `install-delivered` resumes, its parent provider is present before the first real `read_target()` use. Final `HEAD` contains the active successor push and is on fetched main. No later migration, installer, credential, manual-directory or bootstrap actor is required. |

No unit invents prerequisites to justify its order. Where a shared file appears in several units, the first occurrence supplies the contract required by the next; later changes are narrow consumer obligations and run affected acceptance again.

## System-Level Validation and evidence composition

1. **Native route proof:** T002's no-plan fixture is the ordinary path from selection to independent planning review to tested-SHA native-main delivery. It replaces no independent causal or planning review and calls no hourly/Core2/PR mechanism.
2. **Negative product controls:** false decisive causation, old-holder delegation, detached native-main, direct permission operations, active/silent exhaustion, unknown ownership, malformed API and unsafe worktrees all prove refusal without prohibited mutation.
3. **Positive product controls:** F1/F2 mechanical admission, compliant orientation, valid in-bound build, attended/unrelated sessions, non-native Git route, 40 GiB ordinary writing, guarded addition of real matching commissions in all relevant gate-options paths and independent work during environment failure remain possible. Preserved non-guard examples are hourly/decompose/review/research-plan owners, unaltered `proof-attempts` ordering/attempt accounting, and refused-start reasons remaining visible in the lane without reallocation.
4. **Migration proof:** exact two roots, every descendant/automation/native assignment, consumed or live replacement, archived roots, no residual dispatch, preserved source and controls precede timer enablement.
5. **Native acceptance composition:** each unit has focused red/post-fix evidence plus its native pre-commit dispatch. Delivery/CI is the only broader acceptance point. A changed shared model or graph boundary invalidates and reruns affected consumers, not unrelated evidence.
6. **Native Git composition:** each native task receipt binds task and tested SHA. Native push plus `git merge-base --is-ancestor TESTED_SHA FETCH_HEAD` proves publication. Final installation consumes only attributable accepted source and preserves current reconciled work.
7. **Original F1–F5 and D/S composition:** T001/T002/T004/T005 cover causal/role/worker boundaries; T003 covers early Git and reclamation; T006 covers F3/migration and general non-sterile wake; T007 covers OpenMath non-sterile/environment behavior; T008 measures their original consumers. Together they close D-02–D-06 and S-01–S-08 for this bounded feature.
8. **Wider obligations remain explicit:** representative 2026 transcript reconstruction beyond F1–F5, reusable non-bug deduction and complete replay/effectiveness/harness/duplicate-removal work stays at ai#141. Native run `3ca1955b` stays the sole credential-interface owner and supplies its production acceptance.
9. **Successor installation composition:** T009 composes the explicit `a2048c4b` → `1012aa27` → `45254f08` native chain oldest first, but accepts only the active successor's final publication. Zero-checkpoint and T009-checkpoint replays both prove final content/mode for the complete 52-path predecessor set plus every newer path; only the T009-checkpoint target omits the initial feature tree and proves accepted-new parent creation immediately before its actual planned writes. Invalid histories, dirty authors, reconciliation conflicts and unsafe prefixes create none of those parents. Real registration follows complete readback in the same invocation; first and already-enabled cases finish with separate `enabled` evidence and neither early-exit nor bootstrap-only removal can satisfy the negative route controls.

## Stop and recovery rules

- A missing provider, contradictory acceptance or first consumer before its provider is a planning defect; correct `plan.md` through its native planning owner before implementation continues.
- A unit that fails after significant materially different work uses the existing native `task_too_large` route. The Worker does not split the unit or change acceptance.
- Counterevidence invalidates the affected commission and returns the same investigation to `isolate-root-cause`; no new run erases that history.
- Unknown ownership or a malformed API/Git response means preserve and investigate, never force cleanup or infer completion.
- An external dependency uses its existing native blocked state and resumes on actual prerequisite evidence. No replacement work or credential workaround is manufactured.

## Repair ai#177: completed investigation, commissioned open run

The observed failure is run 95741171 at `guard-commission-deliver`. Its earlier execute and converge guard results name one sealed commission, but the completed status of investigation cec82c28 removes that commission from `find_matching_commission` before all other ordinary match checks. Commit 87cfbc22 contains the independently reproduced red regression and its full evidence locator is `/tmp/opencode/repair2/completed-investigation-red-v3.log` (exit 1, 14 seconds).

The intended repair admits a completed investigation's sealed commission only for an open repair run whose native `step_results` already hold a completed guard result whose `output.data.commission_sha256` equals that artifact's sealed digest. Keep every existing artifact, issue, checkout, workflow, route, task and delivery match check. Keep aborted and superseded investigations excluded, exclude completed or aborted repair runs from this exception, and do not admit a new start without such an earlier receipt. Do not use timestamps, a new sidecar association or a schema change. The start-route behavior of f8ad0d1e remains unchanged: new work still starts a new investigation.

The focused regression remains `just test-task-bound-commits TaskBoundCommitTest.test_completed_investigation_admits_only_its_commissioned_run` under an outer 60-second bound, unchanged from red to green. It asserts the delivery guard's returned sealed identity and requires a different owner-sdd start to take a fresh systemic investigation. After green, publish through this bug run's native checkpoints, pull the fixed source in ai-wt-186, resume 95741171, verify its delivery and the original ai#184 consumer evidence, and advance it to delivered. Preserve native publication and original-operation evidence at its existing run owners.
