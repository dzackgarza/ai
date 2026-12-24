# Contract: causal admission and repair commission

## Native entry

`spec-kit/workflows/systemic-investigation.yml` is registered by the existing `WORKFLOWS` glob. Its ordinary entry is:

```sh
speckit-flow start --workflow systemic-investigation OWNER/REPO#ISSUE
```

An existing investigation for the same normalized issue resumes with `speckit-flow next INVESTIGATION_RUN_ID` while it holds no sealed valid commission (Guard outcome gives the route after it sealed one). An issue can have this investigation and its commissioned repair run without violating ordinary cross-workflow exclusivity. The exception is exact, not a title rule: after existing completed/superseded exclusions, a new investigation admits at most one active implementation owner for the same work unit (the normalized issue, or another stable work-unit identity). A repeated investigation start reuses that native run while it is unfinished; a completed or aborted investigation is not reused, so a start after it creates a new investigation (the same limit on reusing a completed run applies to review runs, ai#172), while a pre-existing duplicate or competing implementation owner is refused. A new implementation start requires exactly one associated investigation of the same work-unit identity and a matching valid commission before the paired investigation is excluded from competing-owner refusal. Completion does not create a standing authorization for unrelated new work, but it does not revoke an existing commission either: a completed investigation's sealed commission still admits an open repair run at its later guarded transitions when that run's own earlier completed guard result names the same sealed digest. The direct T001 case starts with open successor `1012aa27`, starts/resumes its investigation, and proves old holder state survives commissioning.

The graph stages are `intake`, `isolate-root-cause`, `await-causal-review` (predicate-unsettled independent assessment, its own named stage/gate between `isolate-root-cause` and `commission-owner`), `commission-owner`, and post-delivery `verify-enforcement`. A diagnosis-only run can complete after causal support without commission or product edit.

## Observation and independent assessment

`D(E,C,K,O)` is the pure typed function in [`Investigation.lean`](../../../spec-kit/workflows/formal/Investigation.lean). Inputs are raw incident/tool evidence, effective configuration, canonical claim and proposed owner. Author labels and confidence text are not parameters.

- **F1 rule.** Exact real question invocation in `ses_d87057280ffeX3NysMA50wKsMM`, unattended/modal outcome, six unprocessed completed child results, effective wildcard-derived Orchestrator `question: allow` without later matching denial, and built-in general `question: deny`. Only `permission_admitted_action("orchestrator", "question")` and `opencode/agents/orchestrator.md` match.
- **F2 rule.** Actual direct edit operation, effective wildcard-derived Orchestrator `edit: allow` without later matching denial, canonical `permission_admitted_action("orchestrator", "edit")`, and the same exact owner.
- **Unsettled.** Missing, mistyped, unrecognized or conflicting inputs and every other claim/owner return `PredicateUnsettled`.

A frozen causal review request contains the actual observations, discriminating evidence and eliminations, canonical claim and owner. The fresh reviewer starts the existing native workflow with:

```sh
speckit-flow start --workflow review --request "$DIRECTORY" "review:$DIRECTORY"
```

`prepare-review` freezes the request directory with `causal-record.json` and a copy of the investigation's `request.md` as `original-request.md`, the file that the review reconstruct gate reads before the candidate; `request.json` lists the digest of each, and a run without `request.md` fails loudly. The request directory and `request.json` bytes are hashed in the prepared result. The receipt is valid only from a completed distinct `review` run for that directory. After an adverse assessment the investigation re-freezes the same directory; the same start command then starts a new review run, because a completed review run is reused only for the request digest that it judged. The causal phase accepts only `accepted` or `repair`; the result binds the request digest and evidence locators. A nested `type: workflow` call is not an accepted substitute. The review user cannot own a repair commission. Missing, adverse or contradicted assessment returns to `isolate-root-cause`.

## Commission artifact and validation

The investigation owns `commission.json` and a native seal result containing its SHA-256. The seal succeeds only after the observation path or accepted independent verdict. The native artifact binds:

- normalized issue and exact existing/authorized-new assignment, with ordered unique feature/task IDs where applicable;
- causal conclusion/evidence and the matching mechanical result or accepted independent assessment;
- repository, normalized absolute checkout and owning repair workflow;
- actual native planning/implementation `start` or `next` route;
- delivery route;
- any existing red-regression checkpoint; and
- original consumer operation and required original-operation evidence.

`enforcement` is `pending`. Planning and independent planning review remain separate. Counterevidence invalidates the commission and returns the same run to isolation.

Admission recomputes the artifact digest and checks it against native state and the attempted operation. It rejects changed, missing or mismatched identity, assignment, repository/checkout, workflow, route, delivery, causal proof or verdict. The independent review run must differ from the investigation run. A `review` workflow cannot be the repair owner.

## Guard outcome

A successful implementation delegation returns the exact native occurrence and its operation contract. A refusal returns no occurrence or assignment, preserves holder/handed/binding/occurrence/source/run bytes, and names the attempted command plus exactly one of the investigation commands. The existing `lock(start=...)` catch then uses `record_refusal` with that actual reason, so the blocked lane records the reason and the allocator does not re-offer the binding. The two allocate cases exercise this existing route.

```sh
speckit-flow next INVESTIGATION_RUN_ID
speckit-flow start --workflow systemic-investigation ISSUE
speckit-flow start --workflow systemic-investigation WORK_UNIT
```

The first form names an investigation of the work unit, its issue or its feature that holds no sealed valid commission. The second form applies when no such investigation exists. The third form applies when each of them already holds a sealed valid commission for another assignment; WORK_UNIT is the refused run's own work unit, and `test_feature_task_run_is_commissioned_beside_the_investigation_of_its_issue` exercises it (FR-006, dzackgarza/ai#175).

A plain implementation-owning `start` is guarded identically: with no investigation, or with only an investigation lacking a matching valid commission, it starts/resumes the normalized issue's systemic investigation instead of creating the implementation run. The D-01 enumeration places that attempt inside `test_uncommissioned_frozen_execute_guards_are_atomic` beside the other direct bypass attempts. Holderless `speckit-flow next RUN_ID` remains read-only and requires no commission. The guard precedes start creation, next-with-holder `describe` mutation, failed-resume interruption recording, binding writes, focused preparation, checkpoint staging and native advance. Shared gate-options/research-task fixtures prove this through real matching commissions, including their frozen graphs and independent result/delivery reviews. The covered scope is not “every workflow”: owner-sdd execute, writing write on draft, source-transfer transfer, mathematical-monograph develop-subject, research-task scout/execute-task, workflow-design implement, later implementation/convergence/delivery, and holder/start/next/resume/bind/prepare/advance boundaries are guarded. Hourly, decompose, review and research-plan have their own owners and remain outside it unless a caller explicitly migrates a covered implementation boundary. Gate-options has no single setup surface, so each raw subprocess/helper path establishes a matching investigation for its exact workflow, temporary checkout and feature/task assignment before relying on it. `to_execute` attaches the matching commission before its `start` invocation. Research-task native guard steps are outside `proof-attempts`, leaving its internal obstruction/attempt contract intact.

## Verification of a commissioned revision

The investigation and the repair can belong to different repositories. The caller's main branch then gives no evidence about publication of the repair. For native main delivery, validate the commission seal and run Git in the commissioned checkout. Fetch the named remote's main branch, read the fetched revision there and require that it contains the tested commit. Keep the tested and published revisions equal. Report the remote and fetched revision. The driver supplies no second repository selection. [Git directory selection](https://git-scm.com/docs/git) and [the ancestry check](https://git-scm.com/docs/git-merge-base) apply to the same checkout.

The focused regression is `just test-systemic-investigation SystemicInvestigationTest.test_delivery_verifies_the_commissioned_checkout`. The published revision belongs only to the producer. The check must report that producer's fetched revision from the consumer's working directory. On recovery, resume the original failed check with the original delivery record. A revision outside the fetched history must still fail.

### Existing workflow delivery

For `existing-workflow-delivery`, use the sealed checkout and query [the live symbolic HEAD of origin](https://git-scm.com/docs/git-ls-remote). Use a single advertisement to identify the full default branch ref and the exact commit to check. A different branch can contain the tested commit and still give a false account of publication. Each invocation reads the remote again. A missing or ambiguous branch, unavailable ancestry evidence or a failed containment check prevents verification.

The existing `verify RUN_DIR` command checks ancestry against that tip using the checkout's Git objects. It leaves the consumer's refs, workflow and evidence unchanged. The typed result requires the actual branch in `fetched_ref` and the checked tip in `fetched_revision`. Keep the original seal, SHA equality and evidence checks. Native main delivery still fetches the commissioned remote's `refs/heads/main` and verifies its fetched commit.

Run `just test-systemic-investigation SystemicInvestigationTest.test_existing_delivery_verifies_remote_default_ancestry` under the recipe's 60-second bound. Distinct branch tips must produce distinct receipts for the two routes. A later default that excludes the tested revision must fail. Verify the original Sage delivery through the published command without advancing its run.
