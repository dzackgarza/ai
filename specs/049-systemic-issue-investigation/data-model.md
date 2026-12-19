# Type-system pre-pass: systemic issue admission and recovery

This artifact completes the canonical `type-system-prepass-template.md`, sections 0–12. The machine-readable contract is [`contracts/systemic_investigation_types.py`](contracts/systemic_investigation_types.py). Native YAML remains the executable workflow machine. Native runs, sessions and Git own persistence. This model is not another runtime tracker.

## 0) Traceability and scope

- **Slice key/name:** `a2048c4b/T001–T008`, systemic investigation and native issue admission.
- **Driving sources:** `spec.md` FR-001–FR-034 and SC-001–SC-011; `review-not-converged.md` S-08; `product-design.md`; the implementation map at `BASE`.
- **Date and owner:** 2026-12-15; planning owner is native run `a2048c4b`.
- **Repository/module boundary:** `scripts/speckit-flow`, native adapters under `scripts/`, `spec-kit/workflows/`, `opencode/agents/orchestrator.md`, the two cycle service families and their focused tests.
- **Chosen bounded contexts:** causal admission; native selection/delegation; session lineage and declared operation recovery; native Git delivery/reclamation; wake and legacy migration; credential dependency.

## 1) Domain vocabulary and bounded-context map

| Term | Meaning in this slice | Valid context | Rejected adjacent meaning |
| --- | --- | --- | --- |
| Work unit | A normalized issue or other stable native assignment identity. Issues normalize to lowercase `OWNER/REPO#NUMBER`; URL and shorthand are the same identity. | Issue intake, commission, selection | A session title, run ID or timestamped wake |
| Guard boundary | One of the FR-006 listed graph transitions (owner-sdd execute, writing write on draft, source-transfer transfer, mathematical-monograph develop-subject, research-task scout/execute-task, workflow-design implement and subsequent implementation/convergence/delivery gates), or CLI holder start/next, failed-implementation resume, bind, focused preparation, checkpoint staging and native advance. | Commission-aware admission, per-case gate-options setup | any workflow start: hourly, decompose, review and research-plan remain outside unless deliberately migrated |
| Native occurrence | The current gate or failed/interrupted engine step identified by run ID and occurrence ID. | Delegation, reaping, recovery | A whole run, chat message or task checkbox |
| Observation predicate | Fixed evaluation of typed raw evidence, effective configuration, canonical claim and proposed owner. | Causal short-path admission | An author's `decisive` label or confidence |
| Independent causal verdict | The accepted or adverse receipt of a distinct completed native `review` run bound to one request digest and evidence. | Predicate-unsettled causal admission | A nested workflow call, planning review or self-assessment |
| Repair commission | The sealed native association from a supported cause to an exact repair owner and original operation. The normalized issue has exactly one valid investigation/repair association, not two implementation owners. | Implementation admission | Planning approval, planning itself or post-repair verification |
| Native route | An existing `start` or `next` argument vector without a holder; an interrupted failed/running engine step instead uses `resume`. | Selection, guarded delegation and recovery | A new scheduler operation or an outer cycle |
| Native lineage | Exact session root, `parentID` descendants, holder/run/occurrence binding and checkout. | Reaping and migration | Title similarity, token use, elapsed time or process-name matching |
| Declared operation contract | The work type, intended result, finite operations, existing bound and retained-result locator assigned before delegation. | Delegation and exhaustion evaluation | An activity quota, universal timeout or running-job flag |
| Result | A required stage/task/operation output, changed native occurrence or resolved external prerequisite with retained evidence. | Operation progress and delivery | A newer message, rewrite, token count, tool count or bare running status |
| Native delivery receipt | The native unit record tying passed checks to `TESTED_SHA` and the native push result publishing that same revision. | Delivery verification | Timer exit, PR metadata, remote topic branch or agent assertion |
| Wake decision | Admission of an exact route, or a no-session result for genuinely empty, owner-paused, valid-active or externally retained inventory. | General and OpenMath wake | `none_due`, successful `empty` or passive waiting as product progress |
| Credential dependency | The separately owned run `3ca1955b` interface and its original first-caller/production acceptance. | External dependency reporting | Any implementation or production-credential claim by this run |

`empty`, `active`, `paused` and `completed` are not global truth values. Their meaning must come from the typed context and its evidence. `finished` means an operation process ended; it does not mean its assigned result completed. `archived` describes a session, not delivery.

## 2) Behavior research before implementation

### Invariants

1. **Causal admission precedes implementation.** Every implementation-owning entry receives either a matching valid repair commission or the exact investigation route. `verify-enforcement` may be pending. Native start admits exactly one investigation beside at most one active implementation owner for one work-unit identity; completed/superseded runs are excluded from active candidate counts before association matching. A second investigation of the same identity or a competing implementation is not a valid association. A run on a task of a feature can also have an investigation on its own work unit beside the investigation of the feature's issue; a sealed valid commission of either that matches the run admits it. After the investigation completes, its sealed commission admits only an open repair run whose earlier completed guard result names the same sealed digest and whose other match conditions still hold; it never supplies a new authorization for unrelated work.
2. **Labels are not observations.** Only fixed F1/F2 typed records may produce a mechanical match. Every other claim needs independent causal assessment.
3. **Review independence is native.** The causal review run differs from the investigation run, has workflow `review`, status `completed`, the same request directory and a valid request digest. A review user never becomes commission owner.
4. **Refusal is mutation-free.** A refused delegation leaves holder, handed count, binding, occurrence, source and run state unchanged and returns no assignment. Holderless `next` remains read-only.
5. **One obligation has one occurrence owner.** Replacement recovery retains run and occurrence. A new holder does not authorize a new task or reset used operations.
6. **Same-identity association is singular.** Active/superseded filters retain native semantics. At most one investigation pairs with at most one implementation owner of the same work-unit identity. The refusal route names an investigation only while it holds no sealed valid commission; otherwise it names the start of an investigation on the refused run's own work unit. Repeated investigation start resumes that same unfinished run, and a start after a completed or aborted investigation creates a new one; duplicates and competing implementations are invalid.
7. **Operation contracts precede delegation.** T002 validates and persists them before a holder assignment. A read-only `next` creates none. T005 can evaluate only those records and never invents one.
8. **Orientation is legitimate finite work.** Mandatory layout/governing/Markdown/relevant-document reading precedes the one-owner-surface inspection. Repeating it or performing unrelated later activity is not a renewed contract.
9. **Exhaustion is an outcome decision.** After orientation, inspection and one write, unrelated/repeated activity instead of advance, or idle/ended silence with no result/blocker/valid operation, exhausts the initial implementation contract.
10. **Reclamation is narrow.** Delete only owned unfinished automations; interrupt only a currently live selected turn. Never delete session history, source, worktrees, native runs, occurrences, results or review evidence.
11. **Unknown means preserve and investigate.** Missing parentage, native run, holder, operation contract or ownership proof disables mutation.
12. **Delivery and source preservation use actual Git.** Every required revision must resolve and be an ancestor of the owned fetched main. Dirty, open, active, locked or unpublished work remains.
13. **No-session empty is evidence-based.** `command: null` alone is not emptiness. Genuine empty inventory admits no session/run and produces no successful `empty` outcome.
14. **Credential ownership remains external.** This model never carries a key value and never asserts that run `3ca1955b` has delivered.

### Native lifecycle represented by the existing graph

The future `systemic-investigation.yml` owns these stages. The table is a contract for its input/output guards, not a second machine.

| Native state | Required evidence | Forbidden as admission proof | Permitted next transition |
| --- | --- | --- | --- |
| `intake` | Original operation, environment, starting revision, work identity, ownership and primary evidence | A symptom alone | `isolate-root-cause` |
| `isolate-root-cause` | Raw evidence; a mechanical match, or complete inference material awaiting assessment | Labels, confidence, populated-but-contradicted fields | Mechanical commission, causal review, diagnosis-only completion, or repeat isolation after counterevidence |
| `await-causal-review` | Frozen request and distinct completed review receipt | Nested review/uncompleted review/author verdict | Return to isolation on adverse/missing verdict; commission only on accepted verdict |
| `commission-owner` | Matching causal proof and exact owner/route bindings | Planning replacement, review ownership, premature enforcement requirement | Native planning/implementation route; diagnosis-only exit when no repair was authorized |
| Commissioned repair | Matching commission and ordinary required planning review | Worker-authored plan or reviewer implementation | Delivery, or return to isolation after counterevidence/failure |
| `verify-enforcement` | Delivered tested SHA, repaired original consumer and original operation result | Publication alone or timer success | Completed investigation, or return to isolation on counterevidence |

### Valid examples

- **F1 short path:** Actual `session_part` question invocation in `ses_d87057280ffeX3NysMA50wKsMM`; unattended/modal outcome with six unprocessed completed children; Orchestrator wildcard-derived `question: allow` with no later denial; built-in general `question: deny`; canonical permission conclusion and exact harness owner. Result: F1 mechanical match, no independent causal review required.
- **F2 short path:** Actual direct edit record; effective Orchestrator `edit: allow` from wildcard with no later denial; canonical `permission_admitted_action("orchestrator", "edit")`; exact harness owner. Result: F2 mechanical match without a rival ledger or causal review.
- **Predicate-unsettled path:** Typed records do not match a fixed rule; the independent review accepts a conclusion supported by the cited discriminating evidence. Result: an accepted assessment can support commission.
- **Valid commission:** All bindings agree and enforcement is pending. A planning route may precede implementation; independent planning review remains mandatory.
- **Completed investigation with commissioned open run:** Its sealed commission retains the same digest and the open run has a completed native guard receipt for that digest. Result: a later guard of that same open run admits, while a new start or completed/aborted run cannot use the artifact.
- **Compliant Worker:** T002 supplies and persists the operation contract before delegation; orientation, named inspection, one write, current advance and full retained output follow. A hook failure still counts as a declared result and begins bounded corrective recovery. The Worker receipt and T005 input name that same contract.
- **Relevant guarded fixtures:** Gate-options' separate subprocess/helper paths and the shared `to_execute` helper obtain a matching commission immediately before start, preserving each case's actual workflow, temporary checkout and assignment. These cover convergence, independent/native unit landing, exhausted writing, landed waiting, too-large handling, planning flaw and canonical start/next retry. Decompose and research-plan preserve their existing independent planning/review owners. Research-task scout/execute-task guards stay outside `proof-attempts`, with obstruction returning to scouting and no attempt consumed. `test_two_units_land_as_two_bound_commits` is both a T002 helper seam and a T003 control. Exhausted writing keeps its existing `flow()` 30-second per-call bound with no new aggregate 60-second wrapper; other gate selectors use the focused 60-second default and multi-review research paths use the explicit measured 180-second bound.
- **In-bound operation:** An actual declared native build/check runs inside its frozen or accepted bound. The reaper performs no mutation.
- **Native-main reclamation:** All runs are complete, source is clean/inactive/unlocked, and current HEAD plus all required delivered revisions are ancestors of fetched native main.
- **Empty wake:** No assignment, skipped actionable obligation, dependency, owner pause, active valid worker or open native obligation exists. No session or run is created.

### Invalid examples and machine decision

- A helper creates a generic commission without the exact current workflow, workspace and assignment, delegates through it, or inserts the research-task guard into `proof-attempts`. Result: pre-mutation refusal and no changed operation or native occurrence; never acceptance by populated JSON alone. Matching sealed commissions retain the actual workspace and feature/task assignments.
- Refusal drops its real reason, records a successful allocation, or re-offers the same rejected binding. Result: invalid recovery. The existing refused-start entry retains its actual reason and blocks reallocation until newer lawful planning authority appears; no Worker receives the task.
- F1 candidate asserts absent Worker returns and owner `worker-capacity`, while six completed children and effective permission evidence contradict it. Adding `decisive`/confidence is outside predicate input. Result: predicate unsettled; independent assessment is mandatory; adverse assessment prevents commission/delegation.
- Accepted assessment has `review_run == investigation_run`, incomplete review status, mismatched request digest or no evidence. Result: invalid causal proof.
- Commission has a different issue, assignment, checkout, workflow, route or delivery destination from the delegation. Result: mismatched-commission refusal before mutation.
- A caller tries to use a completed investigation's commission for a new start, for a completed or aborted repair run, or for an open run with no earlier completed guard receipt for that sealed digest. Result: no matching valid commission; new work takes a new investigation instead.
- Commission is conditioned on completed `verify-enforcement`. Result: invalid sequencing.
- A plain implementation-owning `start` has no investigation, or has an investigation without a valid matching commission. Result: start/resume investigation before creating the implementation run and leave native state unchanged. Only a subsequent matching valid commission can admit implementation.
- A planned issue has no local plan and no commission but `assign` returns `No local task plan` success. Result: invalid selection; it must return investigation.
- An initial Worker has used orientation/inspection/one write and continues unrelated reads or repeated rewrites with new messages and a false running flag. Result: reclamation with live-turn-only interruption and same-occurrence recovery.
- The same Worker is idle/ended with no message, advance, blocker or in-bound operation. Result: reclamation without an interrupt call and same-occurrence recovery.
- A job is marked running but lacks an actual matching declared operation and bound. Result: no in-bound protection. Its copied `ProcessBound`, changed argv, different expected result or different result log cannot create that match. A wrong run/occurrence or changed current occurrence has the same result; valid exact in-bound and ended-turn controls remain unchanged.
- A worktree HEAD exists only on a topic branch, a completed-run delivery SHA cannot resolve, or another run is open. Result: preserve worktree.
- API JSON is malformed, HTTP fails, or a mutation response is missing. Result: visible API failure, never deletion/interruption/delivery success.

## 3) Core typed model

### 3.1 Bounded primitives and identifiers

The contract stub uses Pydantic `RootModel` identifiers with format validators instead of primitive strings at domain boundaries.

| Domain type | Construction/normalization |
| --- | --- |
| `RepositorySlug` | Lowercase `owner/repo`. |
| `IssueId` | `IssueId.parse` accepts only canonical shorthand or GitHub issue URL, lowers the slug and removes leading zero padding from the number. |
| `StableWorkUnitId` | Nonblank stable identity for incident-scoped or other authorized non-issue work. It is never derived from a wake timestamp. |
| `SessionId` | `ses_` followed by the actual alphanumeric suffix. Legacy migration accepts only the two specified full values. |
| `RunId` | Current native CLI shape `[a-f0-9-]+`. |
| `OccurrenceId` | Native gate/engine occurrence path with no whitespace. |
| `WorkflowId`, `FeatureDirectory`, `TaskId` | Native file-stem, `specs/...`, and ordered `T...` forms; task sequences preserve order and reject duplicates. |
| `GitRevision`, `Sha256` | Exact 40-hex native revision and exact 64-hex request/artifact digest respectively. |
| `RepositoryPath`, `CheckoutPath` | Normalized repository-relative path or absolute checkout path; reject parent traversal. |
| `EvidenceLocator` | Nonblank source path, run artifact, API message/job locator or external source locator. It identifies evidence; it is not evidence of causation itself. |

### 3.2 Product and sum types

**Observation products.** `ToolInvocation`, `ModalOutcome`, `CompletedChildResult`, `PermissionRule`, `EffectiveAgent`, `EffectiveConfiguration` and `IncidentEvidence` contain only raw typed facts. `PermissionAdmittedAction` is the canonical mechanical claim. `NarrativeCausalClaim` preserves a nonmechanical premise/conclusion for independent assessment. `HarnessPermissionOwner` is the only F1/F2 mechanical owner; `OtherStructuralOwner` forces independent assessment.

**Causal sums.**

- `ObservationDecision = F1MechanicalMatch | F2MechanicalMatch | PredicateUnsettled`.
- `CausalAdmission = F1MechanicalMatch | F2MechanicalMatch | AcceptedCausalAssessment`.
- `AdverseCausalAssessment` cannot be used in a commission.
- `AdmissionError = AdmissionMissingCommission | AdmissionMismatchedCommission | AdmissionCounterevidence | AdmissionNativeMainRequired | AdmissionOperationContractRequired`.

`observe_permission_admission(E,C,K,O)` checks each rule's exact typed facts and canonical conclusion/owner. Missing/mistyped/unrecognized/conflicting input returns `PredicateUnsettled`; no label parameter exists.

**Commission and native route products/sums.** `Assignment` binds issue, optional feature and ordered unique tasks. `StartRoute` and `NextRoute` form `NativeRoute`; `NextRoute` and `ResumeRoute` form `RecoveryRoute`. `DeliveryRoute` is `NativeMainDelivery` or the existing workflow's `ExistingWorkflowDelivery`. `RepairCommission` binds causal admission, equal conclusion/owner/evidence, assignment, repository/checkout, repair workflow, route, delivery, original operation, optional red regression and `enforcement="pending"`. Mechanical and independently assessed admission both carry their conclusion, owner and evidence. The commission validator rejects same-run review, evidence-free or changed admission and review-user ownership.

**Delegation products.** `NativeStateFingerprint` holds old holder, handed count, binding/state/source hashes. `DelegationRefusal` couples an `AdmissionError`, exact investigation route and unchanged pre-state. `DelegationReceipt` exists only after successful guarded mutation and identifies run, occurrence, new holder and operation contract locator.

**Operation products/sums.** `Orientation` proves the required repository-content-dependent reading at its existing message/result owner. `ProcessBound` names seconds plus its existing source, not a new global target. `NativeCommand` binds argv, expected result, log and bound. `OperationContract` is one of:

- `InitialImplementationContract`;
- `CorrectiveImplementationContract` with the prior unfiltered failure;
- `ArtifactOperationContract` for specification/planning/prose/independent review;
- `NativeOperationContract` for focused check, native preparation, build/export/proof/shell or mathematical candidate budgets.

`NativeOccurrence` binds session parent/holder, native run/occurrence, checkout, operation contract and the recovery route derived from actual native state: next for a paused gate, resume for a failed/interrupted engine step. `TurnObservation` describes finite-step usage, result/blocker and running/idle/ended state. `ActualJob` additionally carries run and occurrence IDs, the holder session and the complete `NativeCommand`. It is a typed internal relation constructed from the persisted assignment plus native assignment/message evidence, not from an external job's `operation` field. Preservation requires equality of holder, run, occurrence and every command field: argv, expected result, result log and bound. Elapsed seconds must also be below the bound. Any mismatch yields no preservation immunity. A matching expired job and an exhausted wrong operation are reclaimed through `occurrence.recovery`.

`OperationDecision = PreserveDeclaredResult | PreserveInBound | PreserveUnknownOwner | ReclaimExhausted`. A reclaim decision carries same-occurrence recovery and whether live-turn interruption is required. Unknown ownership carries only the ownership gap for investigation, never a fabricated work-unit identity. Every reclaim decision preserves source/native evidence.

**External API records.** `SessionRecord` uses actual `id`, optional `parentID`, `title`, `agent`, `location.directory` and `time` fields. `ActiveTurn` accepts observed `type="running"`. `NativeJobRecord` uses only actual `id`, `sessionID`, optional `childSessionID`, `kind`, `status` and `time.started`; no invented `operation` field. `AutomationRecord` uses actual `id`, `sessionID` and `status`. The relation chooses an `ActualJob` only when the bound assignment and native messages establish the same holder session, current run/occurrence and actual attempted operation. The command and occurrence identity comes from the operation contract and actual message invocation, never from an invented external `operation` property or a shared timeout.

**Delivery products.** `NativeDeliveryReceipt` binds run/occurrence/tasks and requires `tested_sha == published_sha`. `VerifiedMainDelivery` adds remote, fetched ref/revision and native ancestry proof. `WorktreeDecision = ReclaimWorktree | UnsafeReclamation`; unsafe variants cover dirty/open-run/active/locked/unpublished/unresolved revision.

**Wake and migration sums.** `WakeDecision = EmptyInventory | PausedInventory | ActiveInventory | AdmittedInventory`. Only the admitted variant carries a native route and may create a session. `LegacyMigrationInventory` contains exact roots and readiness evidence. `MigrationDecision = EnableGeneralTimer | PreserveLegacyMigration`; enablement requires both exact roots inactive/archived, consumed returns or live replacements, zero unfinished owned automations, and preserved attended/unrelated/active work and source.

`CredentialDependency` records only owner run, variable name, persistent source and whether the upstream interface has delivered. No secret value exists in the model.

### 3.3 Typed transitions

```text
IssueId.parse(raw text) -> IssueId | ValidationError
observe_permission_admission(E,C,K,O) -> MechanicalAdmission | PredicateUnsettled
assess_cause(frozen request, distinct completed review) -> AcceptedCausalAssessment | AdverseCausalAssessment
commission(issue, assignment, causal admission, owner, route) -> RepairCommission | AdmissionError
select(issue, local plan state, commission, native inventory) -> NativeRoute | skipped native obligations
admit_delegation(command, commission, operation contract, holder) -> DelegationReceipt | DelegationRefusal
evaluate_initial_implementation(observation) -> OperationDecision
recover(reclamation decision, current native state) -> NextRoute | ResumeRoute
preflight(destination, frozen native steps, symbolic HEAD) -> native-main admitted | AdmissionNativeMainRequired
verify_delivery(native receipt, fetched main ancestry) -> VerifiedMainDelivery | UnsafeReclamation
classify_wake(selection, native obligations, owner pauses, valid active work) -> WakeDecision
evaluate_migration(exact lineage inventory) -> MigrationDecision
```

Pure transitions cannot read or write files, invoke CLIs, mutate holders, create sessions, interrupt turns or commit/push. Effectful adapters must pass the resulting typed refusal before performing any mutation. A refusal output includes the current investigation `next` route when one exists, otherwise `start --workflow systemic-investigation ISSUE`.

### 3.4 Stub contracts and compile-time type checking

- **Stub surface:** [`contracts/systemic_investigation_types.py`](contracts/systemic_investigation_types.py) contains the branded IDs, Pydantic products/sums, native-route and operation contracts, permission predicate, initial-operation evaluator and migration evaluator. It is a contract artifact, not an implementation module.
- **Checker command executed:**

  ```sh
  just mypy --python-executable opencode/.venv/bin/python \
    --strict --no-incremental \
    specs/049-systemic-issue-investigation/contracts/systemic_investigation_types.py
  ```

- **Observed result:** `Success: no issues found in 1 source file`, exit zero.
- **Implementation check:** T001 runs the same entry point against this stub and the realized typed model before behavior ordering continues. Type-checking is a compile-time boundary check, not behavioral acceptance.
- **Intentional type failures:** a commission with same-run review, review-user repair ownership, tested/published SHA disagreement, or non-contract operation is unrepresentable. Causal inference outside F1/F2 is a separate sum variant and cannot silently become a mechanical match.
- **Reject at implementation:** `Any`, `object`, `unknown`, `typing.cast`, unchecked `dict` domain payloads and model validators that use exception handling to select a success variant.

## 4) Functional core versus effectful boundaries

### Pure functions

- `observe_permission_admission`: raw typed observations to mechanical match/unsettled. It does not interpret prose labels.
- `evaluate_initial_implementation`: native typed observation to preserve/reclaim. It never infers progress from timestamps or bare activity.
- `evaluate_migration`: exact migration inventory to enable/preserve.
- Commission/assignment matching, native-main predicate evaluation and route rendering.
- Delivery decision after Git facts have been parsed; ancestry is an input to this pure decision, not a self-declared receipt.

### Effectful ports

- **Native run port:** loads frozen definition and run state; validates association candidates by workflow/status/identity, reads/seals commission and operation artifacts, and returns the current native route. Native start admits at most one investigation with one implementation owner and reuses repeated starts of an unfinished investigation without creating another run. T002 validates and persists the complete operation contract before the holder assignment; T005 parses it again rather than introducing it. No arbitrary JSON enters application logic.
- **Native command port:** performs guarded `start`, `next`, `resume`, `bind`, preparation and advance only after typed admission. Refusal means zero calls to the mutation side of `describe`, `record_interruption`, checkpoint staging or native resume.
- **OpenCode port:** reads the named API responses and parses them before ownership decisions. It constructs a job/operation relation only when native assignment and message evidence attribute an actual command attempt to the bound holder, current run and occurrence; the job's external session fields and `time.started` then supply live status and elapsed time. No external `operation` property is required. Deletes only selected unfinished automations; rechecks live-turn evidence before POST interrupt.
- **Git port:** reads `destination()` and symbolic HEAD, fetches native main, resolves revisions, checks ancestry and performs only the existing safe worktree removal after every preservation check passes. Its T001 `commit_index()` producer writes the exact message to a private Git path and passes that absolute path as `SPECKIT_COMMIT_MESSAGE_FILE` to the real pre-commit process. The consumer rejects a missing file/binding or any message/binding mismatch; unrelated planning no-task routes do not dispatch; selected failing acceptance prevents HEAD movement.
- **Timer port:** holds one flock across reaping, selector intake and optional `exec` of the archived root. A busy lock skips the wake.
- **Independent review port:** freezes one request digest, starts the distinct review run and reads its receipt. It never grants that review run an implementation or commission operation.
- **Credential port:** none in this feature. The dependency record points to run `3ca1955b` and its unchanged acceptance.

Effectful errors are explicit: malformed native data, API HTTP/parse/missing-response failures, native occurrence staleness, admission errors and unsafe reclamation. None becomes a success fallback.

## 5) Boundary parser policy

| Source | Raw input | Parser and policy | Domain result |
| --- | --- | --- | --- |
| Issue argument | Text | `IssueId.parse`, strict full match and canonical normalization | `IssueId` or parse failure |
| Native run/commission/operation/review records | JSON bytes | Pydantic strict owned models with `extra="forbid"`; validate native run/stage binding and request digest | Typed run facts, `RepairCommission`, `OperationContract`, `AcceptedCausalAssessment` or typed rejection |
| `assign` JSON | Existing `command`, `base_sha`, feature/tasks/run fields and `skipped` | Preserve the existing fields and argument vector; parse without renaming or adding a shadow field | Selection or skipped obligations |
| Native commit message | The exact producer-owned message file and run/binding records | Resolve with the actual `commit_index()` absolute path; require a regular readable file and matching native run/step/task/binding. Any missing or inconsistent bound input fails the commit; no-task planning returns no dispatch | Fixed unit acceptance or no dispatch only for unrelated planning/no-task routes |
| Effective agents output | `opencode debug agents` JSON | Parse ordered permission rules and resolve last match; F1/F2 predicates never read prompt text | `EffectiveConfiguration` |
| Session API | `GET /api/session`, `/api/session/{id}` JSON | Strict owned fields with `extra="ignore"` for unrelated external fields. Missing lineage elements make ownership unknown. | `SessionRecord` and exact owned lineage or preservation |
| Active/job/automation API | Named GET responses | Validate actual fields and statuses. Unknown/malformed response fails visibly. | Live turn, actual job candidate or unfinished owned automation |
| Message evidence | Native messages/tool parts | Locate actual attempts/results; do not count messages as results | Finite operation observations |
| Mutation responses | DELETE/interrupt responses | Require actual valid response and HTTP success. Empty/malformed response is failure. | Mutation receipt or API failure |
| Git output | Symbolic HEAD, revisions, refs and native receipt JSON | Strict revision parsing; resolve every required revision; ancestry through actual Git | Delivery/reclamation evidence |

`extra="ignore"` at an external OpenCode boundary is not a compatibility shim. It ignores unrelated external keys while validating every key this feature consumes. Owned commission/operation/review data rejects extras. Domain functions never accept raw dictionaries or JSON strings.

## 6) Shared algorithm-policy types

- **Ordering:** Live itree order and committed task graph precede runner convenience. Native frozen graph order precedes reaper choices. F1 then F2 is only rule registration order, not a runtime priority that can hide a mismatch.
- **Retry policy:** No automatic retry. Native commit/push failure resumes the same occurrence with corrected explicit inputs. An API failure stops. A lock-busy wake skips. Two materially different implementation approaches use native `task_too_large`.
- **Conflict resolution:** Existing native owners and exclusive writers win. A duplicate owner is not replaced. Counterevidence invalidates commission and returns the same investigation to isolation. Incoming native main movement uses existing `merge_incoming` and push checkpoint behavior.
- **Idempotency:** Existing run identity is reused by `start`, except a completed or aborted investigation, which is not reused; a reclaim operation deletes only unfinished selected automations; ended turns get no interrupt call; a session/run is never created for empty intake; completed evidence is not replayed as new delivery.
- **Clock semantics:** T002 fixes the measured compatibility values as follows. The existing 60-second default remains for gate-options. Fixed-task, legacy-result and external-delivery research cases instead receive 180 seconds through `ProcessBound(source="accepted-measured-plan")`, because the external-delivery full independent review/publication path measured 134.217 seconds under unittest and 134.43 seconds with launcher overhead. The separate repository-assignment path retains its existing 120-second allowance. These are not reaper quotas or a universal budget. Timestamps otherwise locate evidence and native process bounds only. `ActualJob.elapsed_seconds` is computed from actual native job `time.started` and the reaper's current read time; `elapsed_seconds < bound.seconds` is required for in-bound preservation. Idle/ended plus missing remaining advance is exhaustion without a waiting period. Continued activity needs no later inactivity period. Duration outside a declared bound never establishes runaway status.
- **Pagination/cursors:** No new cursor contract. Existing native/API full response arrays are read through their current interface; no unseen records are inferred absent.
- **Rounding/precision:** Not applicable; no measurement or percentage is introduced. Existing byte counts and native seconds retain integer meanings.
- **ID normalization:** Only issue shorthand/URL normalization is automatic. Workflow, run, occurrence, holder and checkout IDs are matched exactly after parsing. No title similarity.
- **Evaluation ordering:** Prove ownership, then evaluate declared result/current valid operation, then evaluate exhaustion, then plan cleanup, then re-read live-turn state immediately before interruption. Same-occurrence recovery follows cleanup without deleting evidence.

## 7) Shared interfaces and architecture seams

- **Causal facade:** parse observation and assessment inputs; evaluate the fixed rules; create/consume causal review requests; seal/read matching commissions.
- **Admission facade:** classify proposed native operations against current frozen graphs and guard all mutation entries. `git-stage.py` and native YAML call the same admission contract rather than duplicating a second rule.
- **Selection seam:** existing `assign` JSON remains the only scheduler-facing selection result. No `speckit-flow list`, hourly graph, PR helper or new outer run is introduced.
- **Delegation seam:** T002 validates the complete initial contract before any mutation and stores its exact advance/result/log/bound in the current run record; existing `describe`, `record_interruption`, `bind`, `prepare-focused`, `stage-unit` and native advance resume happen only after that persists and typed admission passes. Holderless inspection writes nothing. T005 reads that identical record instead of introducing a second contract.
- **Reaper seam:** strict OpenCode API adapter supplies typed lineage and operation observations to the pure evaluator. Cleanup returns the guarded same-occurrence recovery route.
- **Delivery seam:** native receipts and Git ancestry supply reclamation decisions. Raw publication remains unavailable to the Orchestrator; native workflows own commit/push.
- **Legacy integration:** existing frozen implementation graphs are not rewritten. Current graphs get native transition guards; all graphs share the CLI pre-mutation guard. Existing `assign`, `binding.json`, `units.jsonl`, review request and service JSON fields keep their meanings. No compatibility aliases or fallback payload variants.

## 8) Escape-hatch policy and debt ledger

| Escape hatch | Allowed location | Disposition |
| --- | --- | --- |
| `Any` / `object` / `unknown` | None in domain or adapter signatures. | No debt allowed. |
| `typing.cast`, type assertions or `# type: ignore` | None. | No debt allowed. Compile-time errors are repaired at the declared model. |
| Untyped domain dictionaries | None. | No debt allowed. Raw JSON exists only in parser functions. |
| External extra keys | Only actual OpenCode response models use `extra="ignore"`. | This isolates foreign unrelated fields; every consumed field is strict. |
| Error coercion | None. | Parse failures and HTTP/missing responses propagate. |
| Native historical graphs | Only CLI guards cover frozen graphs; current graphs receive native transition guards. | This is the specified historical preservation, not a version-shim payload. |
| Pydantic validation | Owned models reject extras; external records validate required owned fields. | No success default for missing/mistyped evidence. |

The contract stub itself passes strict mypy without those escape hatches. A later implementation exception requires returning to planning; it cannot be added in flight.

## 9) Migration and implementation sequencing

- **Step 0 — characterization:** Preserve F1–F5 and credential before evidence at their original consumers. Capture old holder/binding/source/native state and API inventories before each regression.
- **Step 1 — model and fixed proof:** Realize the checked ID/model/observation/commission contracts first, with the F1, F2 and false-label negative controls.
- **Step 2 — codec seams:** Strict native run/review/API adapters precede application logic. Keep external extra keys outside the domain.
- **Step 3 — typed native facades:** Commission, guarded native routes, operation contracts and delivery receipts come before timer/reaper consumers.
- **Step 4 — native port adaptation:** Add detached preflight, native review consumption and conservative worktree delivery decisions before operational enablement.
- **Step 5 — entrypoint migration:** Enforce permissions, add the bounded general reaper/wake, migrate exact old roots, then reconcile OpenMath's existing graph and wake.
- **Step 6 — strict checks:** Run exact focused red/green cases and per-unit private native acceptance. The type stub must remain strict-clean.
- **Step 7 — caller completeness:** Verify every implementation-owning CLI/native entry, `coordinate-workstream` consumer, original service credential consumer and original F1–F5 consumer.
- **Step 8 — legacy cleanup:** Retire only the two exact unattended roots. Retain attended interactive sessions, unrelated sessions and valid active work. No compatibility fallback or historical graph rewrite.

Detailed order and first use are fixed in `plan.md` T001–T008.

## 10) Minimal artifacts for this slice

- Behavior matrix and transition/invariant contract: this `data-model.md` and the native YAML planned in T001/T007.
- Native interfaces: `contracts/causal-admission.md`, `contracts/native-operations.md`, and `contracts/cycle-and-migration.md`.
- Typed debt ledger: section 8 above; no open escape-hatch debt.
- Runnable behavior guide: `quickstart.md`.
- Executable order and acceptance: `plan.md`; no `tasks.md` is authored at this stage.

No additional behavior matrix, tracker or inventory document is required.

## 11) Evidence and acceptance of pre-pass completion

- Valid/invalid examples have direct typed decisions and concrete acceptance selectors in the plan. F1/F2 positive cases and false-label negative, compliant orientation, active/silent exhaustion, unknown-owner and in-bound controls are included.
- Typed boundaries are Pydantic models with discriminated sums and error unions. Actual CLI/API parsing is separated from pure evaluation.
- Escape-hatch policy permits no `Any`, `object`, `unknown`, casts, unchecked domain dictionaries or success fallbacks.
- The declared strict checker was run against the actual stub and returned `Success: no issues found in 1 source file`.
- Domain/application functions consume typed values, not raw untyped payloads.
- **Reviewer status:** This artifact records the planner's completed pre-pass and the strict-check evidence. Independent plan approval has not yet been returned and is not claimed. The existing native plan-review gate must accept this pre-pass together with `plan.md` before implementation. S-08 is discharged here as required by `review-not-converged.md`; no fourth specification review is requested.

## 12) Linkages

- Implementation plan: [`plan.md`](plan.md).
- Native route and validation guide: [`quickstart.md`](quickstart.md).
- Interfaces: [`contracts/`](contracts/).
- Required dependent units: T001 realizes causal/admission types, the same-issue association and the native message-file channel; T002 first creates/persists commission/delegation/operation contracts before guarded delegation; T003 first consumes native-main/delivery contracts; T004 receives T002's positive Worker receipt; T005 first parses native lineage and evaluates T002's persisted operation contract with full operation identity; T006 first consumes wake/migration contracts; T007 and T008 consume the same owned records rather than duplicate schemas.

### Fullness check

- [x] Bounded contexts and terminology decided.
- [x] Invariants, valid/invalid examples and transitions documented.
- [x] Constrained primitives, product/sum forms and typed errors defined.
- [x] Pure/effectful operations and ports separated.
- [x] Strict boundary parsing mapped to typed domain values.
- [x] Ordering, retry, conflict, idempotency, clock and ID policies explicit.
- [x] Escape-hatch ledger has explicit prohibitions and ownership.
- [x] Pre-pass evidence and independent-review status are recorded; implementation remains gated on that review.
