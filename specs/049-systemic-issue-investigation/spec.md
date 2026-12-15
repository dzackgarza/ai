# Feature Specification: Systemic issue investigation and native issue admission

**Feature Directory**: `specs/049-systemic-issue-investigation`

**Authority**: [dzackgarza/ai#141](https://github.com/dzackgarza/ai/issues/141)

**Native run**: `a2048c4b`

**Created**: 2026-12-15

**Status**: Draft

**Input**: The full owner history in `.specify/workflows/runs/a2048c4b/request.md`; the bounded product design in `product-design.md`; and required corrections D-02 through D-06 in `design-review-3.md` and `review-not-converged.md`.

## Problem and design rationale

Unattended work needs a supported causal conclusion before a repair. It then needs one ordinary route from issue intake to a worker's verified native-main delivery. The current alternatives do not provide that route. A model can invoke a modal question or implement outside its role. Long-lived drivers retain stale context. Active sessions can repeat activity without finishing their assigned result. Native-main eligibility is checked only at publication. The old hourly route requires a scheduled Core2 workstream and a non-draft PR, which are not the requested timer/native-main lifecycle.

This bounded contribution delivers the four commissioned structural items and the later owner directions:

1. a universal native `systemic-investigation` route with `isolate-root-cause` and `commission-owner`;
2. enforced Coordinator/Orchestrator/Worker boundaries, including denial of `question` and direct Orchestrator edits;
3. fresh non-OpenMath headless cycles and an ownership-aware native API reaper;
4. early native-main eligibility checks and safe delivery-linked worktree reclamation.

It also makes filtered orchestration states actionable, removes generic worker environment triage, and preserves durable credential sourcing as the sole responsibility of existing native run `3ca1955b`.

### Source-grounded baseline

The accepted implementation baseline is `8fc5ef85fae590e3eff3ea385b9fdaec34e4fb3a`, called `BASE` below. The coordinator role authority is `e40401539e7b0f6837baeb94c9bc63d8c6920c0f:engines.md`, especially *Roles*, *Delegation*, and *Task boundaries*.

| Evidence | Actual current contract or observed failure | Selected consequence |
| --- | --- | --- |
| F1: a modal call stopped an unattended driver for 76+ minutes with six completed children waiting | `BASE/opencode/agents/orchestrator.md` has wildcard allow and no `question` denial | Deny `question` in effective Orchestrator permissions and exercise a real denied call |
| F2: an unattended driver spent about two hours implementing directly | The same source permits direct edits; coordinator `engines.md` gives implementation to Workers and recovery to drivers | Make the Orchestrator a delegator and read-only verifier, not an author or publisher |
| F3: the two interactive roots reached 449.6K and 520.7K tokens and left reviewed work stranded | `BASE/dotfiles/systemd/openmath-cycle.service` demonstrates one fresh archived `opencode run` per wake under `flock` | Replace the two unattended interactive roots with fresh state from native runs, while retaining attended interactive use |
| F4: workers ran 199.1–321.5 minutes; one reached delivery on detached HEAD and failed late | `BASE/spec-kit/workflows/git-stage.py:634-685` checks `main` at commit/push; `BASE/scripts/speckit-flow:578-608` reclaims using any remote branch | Check the actual native-delivery predicate at start/bind and require actual native-main inclusion before native-main reclamation |
| F5: operational defects lacked a common native investigation route | `BASE/spec-kit/workflows/workflow-design.yml` binds a narrow workflow decision; the broader method remains optional | Make causal isolation and owner commission a native prerequisite for implementation, not another skill reminder |
| Existing general-issue hourly route | `hourly-github-implementation.yml:48-62` requires Core2 recovery; `hourly-implementation.py:109-162` verifies an open non-draft PR | Do not reuse or patch that route for this lifecycle; use the existing native assignment selector directly |
| Existing native selector | `BASE/spec-kit/workflows/git-stage.py:275-327` returns the exact `start` or `next` command and native binding, or `command: null` with skip reasons | Reuse `speckit-flow assign`; do not create a second scheduler, tracker, or timestamped outer native run |
| OpenMath selection and capacity | `openmath-orchestrator.yml:111-170` has a `none_due` branch and filters recovery states; its `capacity` gate applies a generic 80%-used rule | Reconcile excluded work through native owners and remove generic worker environment burden without replacing the percentage |
| Reaper precedent | `BASE/scripts/openmath-cycle-reap` and `test_openmath_cycle_reap.py` use exact native API ownership and fail on malformed or failed responses | Reuse native API interruption and automation deletion, but distinguish task outcome from activity |
| Worker feedback | Runbook *Focused feedback and evidence reuse* gives a 60-second default, 300-second focused-preparation bound, and one red/post-fix check; `owner-sdd.yml:806-813` routes two failed materially different approaches to decomposition | Derive bounds from work type and the declared operation; invent no universal wall-clock or activity quota |
| Credential incident and ownership | Run `3ca1955b` holds the recurring HTTP 401 service-start defect and its independent H1 rejection of a second persistent key | Keep one `OPENMATH_OS_API_KEY` in authorized `~/.envrc`; wait for that owner before claiming authenticated production recovery |

### Rejected alternatives and selected defaults

- **Hourly-PR reuse is rejected.** The new lifecycle does not claim a Core2 message, call `hourly-implementation.py`, require `delivery.json`, create a PR, or release a Core2 workstream.
- **A new orchestration graph, queue, tracker, or OpenMath driver is rejected.** `speckit-flow assign`, existing issue order, existing native runs, and existing native reconciliation own the decisions.
- **A fresh timestamped cycle run for every wake is rejected.** The general route has no outer native cycle run. A returned native start uses the stable issue/feature/task identity; a returned resume uses its existing run.
- **Starting a session for no actionable inventory is rejected.** `command: null` with no skipped obligations starts neither an OpenCode session nor a native run. A paused-only or valid-active-only wake also creates no competing writer.
- **A universal timeout, token cap, tool-count cap, or newer-message exemption is rejected.** Bounds come from the current work type and declared operation contract. New messages and running-job flags are inspection inputs, not immunity.
- **A replacement disk percentage is rejected.** Actual operation fit and actual operation failure govern environment recovery. Existing `disk-repair` maintenance thresholds remain separate from worker admission.
- **A blanket detached-HEAD prohibition is rejected.** It applies only when the selected frozen graph really uses native-main Git checkpoints and `git-stage.destination()` admits native delivery. Other delivery routes retain their contracts.
- **A copied key, timer-only export, or production-success claim before run `3ca1955b` lands is rejected.** That run alone owns the native service-start interface and its production acceptance.
- **Retroactive rewriting of historical runs or reviewer independence is rejected.** Existing frozen runs continue at their current states. The new guard blocks their implementation boundary until a valid commission exists; it does not rewrite their graphs, evidence, run IDs, or review verdicts.

## Clarifications

### Session 2026-12-15

No interactive questions were asked. All delegated choices were resolved from the owner history and the cited current sources.

| Taxonomy category | Status | Specification answer |
| --- | --- | --- |
| Core goals, scope, roles, and success criteria | Clear | The problem statement, User Stories 1–8, FR-001–FR-034, and SC-001–SC-011 define the bounded result and role split. |
| Entities, identity, relationships, and lifecycle | Clear | *Key Entities* preserves canonical issue identity, native run/occurrence IDs, holder lineage, commissions, and delivery revisions. |
| Critical journeys and error, empty, and loading states | Clear | Every story gives a caller journey. Empty admission, active work, malformed API results, failed checks, paused work, and interrupted recovery have explicit outcomes. |
| Accessibility and localization | Out of scope | The requested surfaces are existing CLI, native JSON, service-log, and permission interfaces. No visual or localized interface is introduced. CLI diagnostics remain plain text with actual command, run, occurrence, and source locators. |
| Observability | Clear | Existing native state, stage receipts, retained native failure output, API responses, and service logs are the evidence surfaces. No metric or second telemetry store is added. |
| Security, privacy, and authorization | Clear | Effective permission denial, unknown-owner preservation, attributable paths, native review ownership, and the one-key credential contract define the boundaries. Secret values are never logged or copied. |
| Compliance and regulatory constraints | Clear | The applicable constraints are the recorded owner instructions, repository policy, native independent review, and credential-storage rule. No new regulated domain is introduced. |
| External services, failure modes, and versions | Clear | Native OpenCode 2.5.1 API operations, Git/GitHub, user-systemd, and run `3ca1955b` are named. Malformed/failed responses fail visibly. No unrequested service timeout or retry rule is added. |
| Data formats and protocol compatibility | Clear | Existing native JSON run state, selector JSON, frozen YAML graphs, native receipts, and Git revisions remain authoritative. No parallel state format or compatibility shim is introduced. |
| Negative cases and concurrency | Clear | Direct implementation denial, unknown ownership, dirty/unpublished worktrees, exclusive writers, two old drivers, active jobs, and concurrent native-main movement are covered. |
| Technical constraints and tradeoffs | Clear | The native engine, existing selector, existing API reaper, and actual native-delivery predicate are mandatory. Rejected alternatives state why simpler incompatible routes were not selected. |
| Terminology and deprecated synonyms | Clear | *Key Entities* fixes Coordinator, Orchestrator, Worker, wake, selection, investigation, commission, recovery, and delivery. `none_due`, `empty`, and passive `waiting` are not successful cycle outcomes. |
| Acceptance testability and completion signals | Clear | SC-001–SC-011 use observable before/action/after checks. A session exit, acknowledgement, new message, job flag, or timer success is not delivery. |
| Placeholders and vague qualities | Clear | There are no clarification markers, TODOs, or unqualified robustness, performance, scale, or hardening targets. |

## User Scenarios & Testing *(mandatory)*

### User Story 1 - An issue reaches repair only through causal ownership (Priority: P1)

A Coordinator has an issue with an observed defect, stall, or recurring inefficiency. Native admission starts or resumes that issue's `systemic-investigation`. The investigation establishes the original operation and primary evidence, discriminates the live explanations, and records the structural owner. Only then can a Worker receive the commissioned repair. A diagnosis-only assignment delivers the supported conclusion without a product change. Post-repair verification remains after the repair, not before it.

**Why this priority**: This is the universal guard against symptom patches and D-03.

**Independent Test**: Use one issue without a commission and one existing historical implementation run. Attempt new implementation admission, direct implementation binding, and direct implementation advancement. Then supply a valid commission and repeat them without requiring repair verification in advance.

**Acceptance Scenarios**:

1. **Given** no investigation for an issue, **When** an ordinary implementation-owning start is requested, **Then** admission starts or resumes the issue's `systemic-investigation` instead of creating a competing implementation run.
2. **Given** an existing run at an implementation gate without completed `isolate-root-cause` and `commission-owner`, **When** a caller attempts `bind`, implementation-focused preparation, or the implementation `advance`, **Then** the operation is refused before source changes, native checkpoints, or a Worker edit.
3. **Given** completed `isolate-root-cause` and `commission-owner` naming the same issue, owning workflow, assignment, and delivery route, **When** implementation starts, **Then** admission accepts it while `verify-enforcement` is still pending.
4. **Given** a decisive observation or a multilayer investigation, **When** evidence falsifies the current causal account, **Then** the same investigation returns to `isolate-root-cause`; another patch cannot proceed under the contradicted commission.
5. **Given** a diagnosis-only assignment, **When** the causal evidence is complete, **Then** the supported conclusion and owner are delivered without repair authorization or a product edit.
6. **Given** an existing frozen implementation run and an independent review run, **When** admission is enforced, **Then** their identities, accepted artifacts, review limits, and historical evidence remain intact, and the reviewer receives no implementation duty.

### User Story 2 - A timer admits real assigned work into native-main delivery (Priority: P1)

For an authorized repository, the wake runs the existing selector in that repository's initialized checkout. For `dzackgarza/ai`, the checkout is `/home/dzack/ai` and the invocation is `speckit-flow assign dzackgarza/ai`. A non-null returned command is delegated in that same checkout with only the child holder binding added. A skipped obligation is not treated as an empty inventory. A truly empty inventory produces no session or native run.

The fresh Orchestrator delegates one native occurrence to a Worker. The Worker follows the simple loop of concrete task, write, advance attempt, hook feedback, and repetition. The workflow owns the commit and push. The Orchestrator verifies the resulting native receipt and actual main inclusion, without a PR or direct edit.

**Why this priority**: This supplies the coherent route missing in D-02 and the non-sterile intake required by D-05.

**Independent Test**: Use a disposable native-main repository with a planned ready unit, a filtered blocked unit, and an empty tree. Exercise selector admission, delegated execution, exact revision inclusion, and the two no-session cases.

**Acceptance Scenarios**:

1. **Given** a ready unit with a valid commission, **When** the wake runs `assign`, **Then** a fresh archived Orchestrator receives the returned `start` or `next` command, delegates it in the same repository root with `--holder CHILD_SESSION_ID`, and creates no auxiliary scheduler state.
2. **Given** an issue needing investigation or with a blocked dependency, **When** selection does not return an implementation command, **Then** the wake starts or resumes that investigation or the actual prerequisite owner and records a concrete stage result; it does not finish with `none_due`, `empty`, passive waiting, or a new timestamped run.
3. **Given** `command: null` and no skipped obligations or active owned work, **When** the wake completes intake, **Then** no OpenCode session and no native run is created; only the timer's ordinary wake/log path remains.
4. **Given** only an explicit owner pause or an in-bound active worker, **When** the wake inspects the inventory, **Then** it creates no competing session or replacement work and preserves the pause or worker.
5. **Given** a Worker with an assigned occurrence, **When** its committed check fails, **Then** the same Worker receives the unfiltered native failure output, corrects that occurrence, and retries through native advance/resume without choosing another task or repairing the host.
6. **Given** a native unit reports a delivered SHA, **When** the Orchestrator checks delivery, **Then** that SHA is an ancestor of the owned remote's fetched `refs/heads/main`; for `ai` this is `origin/main`, and no Core2 claim, PR field, or non-draft PR is required.

### User Story 3 - The old unattended drivers are replaced without losing work (Priority: P1)

The migrator identifies `main:0.0` (`ses_d87057280ffeX3NysMA50wKsMM`) and `main:2.0` (`ses_d86ada621ffeaIEjkiTTj5JilP`), stops their new dispatch, and inventories every descendant, automation, holder, native run, and checkout. Completed returns are consumed. Work that can finish safely does so; other work is transferred to a native replacement holder with the same run and source. Only then are the two roots stopped/archived and the general timer enabled.

**Why this priority**: Fresh cycles do not fix the motivating instances if the original drivers remain live; this closes D-06.

**Independent Test**: Use the two exact root IDs with one completed child, one in-flight native assignment, one unattended automation, and separate attended and unrelated sessions. Run the ordered migration and inspect all native owners before and after.

**Acceptance Scenarios**:

1. **Given** either named old root, **When** migration begins, **Then** its current turn is interrupted and every unfinished self/automation wakeup is removed before any new general timer dispatch.
2. **Given** a completed child return, **When** the old root is drained, **Then** its native occurrence and actual delivery are consumed by the owning run rather than discarded in its parent's inbox.
3. **Given** an in-flight assignment that needs a replacement holder, **When** it transfers, **Then** the replacement receives the same run ID, current occurrence, checkout, source changes, acceptance, and operation contract through `speckit-flow next RUN_ID --holder NEW_CHILD_ID` or `resume` as applicable.
4. **Given** all in-flight work is either verified delivered or has a live native replacement holder, **When** the old roots are stopped and archived, **Then** neither root is active, neither retains unfinished automations, neither can dispatch descendants, and the new timer is still disabled until all checks pass.
5. **Given** attended `interactive` and unrelated OpenCode/tmux sessions, **When** migration and the new reaper run, **Then** those sessions retain their permissions, messages, and lifecycle.

### User Story 4 - A runaway is stopped by outcome bounds, not activity (Priority: P1)

Before delegation, the Orchestrator binds the child to a work type, native run/occurrence, intended outcome, and declared operation bound. The reaper reads only the owned root/descendant lineage and native evidence. A legitimate current operation inside its bound survives. Repetition after the bound is exhausted does not.

**Why this priority**: This closes D-04 without killing legitimate proof, build, specification, or review work.

**Independent Test**: Supply API fixtures where the same native outcome stays incomplete while new tool messages and a running-job flag continue after the applicable bound. Include a valid in-bound build and an unknown-owner session.

**Acceptance Scenarios**:

1. **Given** repeated new tool results and a running-job flag after the declared operation bound has been exhausted, **When** the same task outcome remains incomplete, **Then** the owned child and its unfinished automation are reclaimed despite that activity.
2. **Given** reclamation, **When** the interruption completes, **Then** the source diff, worktree, native run/occurrence, request, review receipts, and retained output remain unchanged and available for the same native recovery.
3. **Given** a paused gate after interruption, **When** native recovery resumes, **Then** a replacement holder receives the same run with `next --holder`; for an interrupted failed/running engine step it uses the native `resume` route, without inventing a verdict, new issue, or fresh run.
4. **Given** a valid build within its declared graph or planned-process bound, **When** the reaper inspects it, **Then** it takes no mutation even if no newer chat message exists.
5. **Given** missing parentage, native run, holder, or operation-contract evidence, **When** ownership is unknown, **Then** the reaper performs no deletion or interruption and the Orchestrator starts a native investigation rather than guessing.
6. **Given** an initial open turn that has not advanced, **When** one concrete native recovery produces no new result for a still-pending declared operation, **Then** the existing repeated-handover/stalled rule can select it for reclamation; newer irrelevant messages do not reset that comparison.

### User Story 5 - Native Git preconditions and reclamation agree with delivery (Priority: P2)

A Worker on a native-main route learns before task authoring whether its checkout is eligible. A completed delivered worktree can later be reclaimed only when every existing safety check passes and its delivered revision is actually on the native main destination. Other delivery graphs retain their existing rules.

**Why this priority**: This moves the known late failure to its owning entry boundary and prevents loss of unpublished work.

**Independent Test**: Exercise detached HEAD, a non-native delivery graph, clean delivered native-main work, topic-branch-only work, and dirty, open-run, active, locked, and unpublished worktrees.

**Acceptance Scenarios**:

1. **Given** detached HEAD on a graph with native-main checkpoints in an enrolled repository, **When** `speckit-flow start` or `bind` is attempted, **Then** refusal occurs before native run creation or `binding.json` mutation and names the native-main reason.
2. **Given** a graph/repository without that native-delivery predicate, **When** start or bind occurs on its existing delivery route, **Then** no native-main requirement is invented.
3. **Given** a clean delivered worktree whose HEAD is only on a topic branch, **When** native-main reclamation runs, **Then** the worktree is retained as unpublished even though a remote branch contains HEAD.
4. **Given** the required delivered revision is absent from `origin/main`, **When** reclamation runs, **Then** no removal occurs, including when the process ended or elapsed time increased.
5. **Given** the delivered revision is on `origin/main` but files are dirty, a run is open, the worktree is active or locked, or an existing check fails, **When** reclamation runs, **Then** it retains the worktree with that reason; a clean, inactive, completed native-main worktree is reclaimed only when all checks pass.

### User Story 6 - Every actual orchestration cycle reconciles open work (Priority: P2)

An Orchestrator that has already been admitted for assigned work must take a concrete native action. It advances intake, an existing occurrence, recovery, a prerequisite, or a dependency owner. Filtered states such as failed review, failed engine, stall, stuck, exhaustion, retirement, and dependency blockage are inspected rather than hidden by a terminal label. Genuine pauses and in-bound writers remain untouched.

**Why this priority**: D-05 applies across orchestrator workflows, including the existing OpenMath graph.

**Independent Test**: Drive the existing graph parser/tests with each excluded state and a truly empty inventory. Record the concrete action or verified no-session decision for each.

**Acceptance Scenarios**:

1. **Given** review failure, an idle author, or a native review receipt awaiting consumption, **When** selection occurs, **Then** the graph resumes the author or starts/recovers the required review without replacing its independent reviewer.
2. **Given** a failed engine occurrence, stalled assignment, or stuck same-step failure, **When** selection occurs, **Then** it resumes the permitted native recovery or starts `systemic-investigation`; it does not issue another identical blind dispatch.
3. **Given** exhausted or retired work, **When** selection occurs, **Then** the existing successor/decomposition/planning owner receives the actual same obligation with its required new evidence or approved revision.
4. **Given** a blocked dependency, **When** independent work or its prerequisite can advance, **Then** the Orchestrator advances that owner while retaining the original blocker and dependent task.
5. **Given** an actual orchestration cycle with no remaining action except owner pauses or valid active writers, **When** earlier concrete actions in that cycle are complete, **Then** it may finish with those receipts; an `empty`, `none_due`, or passive-wait label alone never counts as an action.
6. **Given** no assigned OpenMath obligation or actionable intake before session creation, **When** the existing wake inspects the live lanes, **Then** it creates no new OpenCode session or timestamped OpenMath native run, and the one existing OpenMath driver remains the only driver.

### User Story 7 - Environment failure belongs to the Orchestrator (Priority: P2)

A Worker writes code or performs its assigned check without applying a generic host-capacity rule. When an actual disk, container, pin, host, or credential operation fails, or the concrete next operation demonstrably does not fit, the exact failure and consumer go to the Orchestrator. Independent work continues.

**Why this priority**: The owner rejected the 80% worker burden and made the worker loop deliberately simple.

**Independent Test**: Use an ordinary source-writing case with 40 GiB free, a concrete operation that cannot fit, and a failed container/pin operation. Observe which role receives each operation.

**Acceptance Scenarios**:

1. **Given** ordinary source writing with 40 GiB free, **When** no actual resource failure or measured operation-fit problem exists, **Then** worker admission continues without an 80%-used classification or a substitute percentage.
2. **Given** a concrete operation whose evidence-based required bytes exceed available bytes, **When** the Orchestrator evaluates it, **Then** it routes the operation and consumer to the existing environment/disk-repair owner while independent work continues.
3. **Given** a failed container, pin, host, installation, or credential operation, **When** a Worker returns its native output, **Then** the Orchestrator owns the recovery and the Worker does not invent host cleanup or a bespoke check loop.
4. **Given** the existing `disk-repair` workflow, **When** it runs for an actual assigned maintenance need, **Then** its own source-owned measurement and safety contracts remain intact rather than being silently replaced by the worker-admission rule.

### User Story 8 - Credential sourcing survives any first caller (Priority: P2)

After run `3ca1955b` delivers its native service-start repair, an ordinary uncredentialed timer, shell, or other client can be the first caller. The new service receives the authorized home direnv environment and makes an authenticated provider call. Until that run lands, this feature reports the dependency and does not report production credential recovery.

**Why this priority**: The observed provider failure recurs at native daemon startup, and the existing owner already holds the exact repair and H1 review obligation.

**Independent Test**: Keep the existing startup regression unchanged, exercise an unrelated preserved service environment entry, and then run the unchanged OpenMath production unit after a natural fresh service start.

**Acceptance Scenarios**:

1. **Given** `OPENMATH_OS_API_KEY` exists only in authorized `~/.envrc`, **When** the run `3ca1955b` interface starts a fresh native service through an uncredentialed first caller, **Then** the service evaluates that authorized source at spawn and authenticates without exposing or copying the value.
2. **Given** a different first caller after a later natural service exit, **When** startup repeats, **Then** no caller-specific export, restart ritual, or second persistent credential is needed.
3. **Given** the unchanged OpenMath flock-guarded service and an existing unrelated service environment entry, **When** production acceptance runs, **Then** authenticated calls complete the actual native cycle and the unrelated entry remains unchanged.
4. **Given** run `3ca1955b` has not delivered, **When** this feature's result is reported, **Then** the dependency and owner are explicit and no successful host-wide production-credential claim is made.

## Edge Cases

- A decisive observation establishes causation without a large hypothesis ledger; a filled form or confident explanation alone cannot pass.
- A requested specification replacement is not converted into a bug regression against a retired design.
- Counterevidence invalidates the affected commission and returns to causal isolation without requiring another completed repair verification first.
- Diagnosis-only and findings-only review outputs are not converted into repair commissions.
- A new canonical GitHub issue start does not compete with an existing implementation owner; the native investigation/repair association uses the same normalized issue identity.
- Missing planning is intake for investigation/planning, not evidence of an empty tree and not permission for a Worker to invent a plan.
- An external dependency goes to its existing owner. If no dependency action is available, no replacement work is manufactured; a true owner pause is never cleared by the Orchestrator.
- An exclusive checkout writer is not duplicated. Independent units may proceed when the native selector reports them eligible.
- Malformed native/API JSON, an HTTP failure, or a missing mutation response is a visible failure, never a successful delete/interrupt or delivery.
- A job whose declared bound expired is inspected through its retained output; its API `running` status cannot extend that bound.
- An operation with no declared bound is not delegated. Unknown ownership or bounds preserves the child and becomes investigation input.
- Source changes and review receipts from interrupted work are never deleted to make recovery clean.
- Concurrent remote-main movement is handled by the existing native merge/push checkpoint. The Orchestrator does not directly integrate or push.
- A locked, dirty, unpublished, failed, paused, active, or open-run worktree is preserved even when another branch contains some of its commits.
- The `interactive` agent remains available for attended use; only the two named unattended roots are retired.

## Requirements *(mandatory)*

### Functional Requirements

#### Native investigation and admission

- **FR-001**: The shared native engine MUST install and register `spec-kit/workflows/systemic-investigation.yml`. Its `intake` MUST bind the requested behavior, actual symptom, original operation, environment, starting revision, ownership, and primary evidence. For a reported defect it MUST reproduce through the real affected boundary or record the decisive reason that a new failing regression is not appropriate; it MUST NOT invent a test merely because an edit was requested. The graph MUST supply the existing `systematic-debugging` procedure and deductive-reasoning reference as stage inputs rather than depending on voluntary skill selection. `isolate-root-cause` MUST record the causal explanations still live, the predictions or discriminating operations used, the actual observations, the explanations eliminated, the supported conclusion, and the owning structural boundary. One decisive observation may satisfy this requirement without a large ledger. A prose assertion or symptom-only patch cannot satisfy it. Mechanical guards MUST validate evidence and owner linkage; nonmechanical causal judgment MUST retain the observable premises and receive the existing independent assessment where warranted.
- **FR-002**: `commission-owner` MUST produce a native commission containing the normalized issue/work-unit identity, supported causal conclusion and evidence locators, owning repository/checkout, owning repair workflow, exact existing or authorized-new assignment (feature/task IDs where applicable), delivery route, any existing red-regression checkpoint, and required original-operation acceptance. A repair commission MUST NOT be accepted when those bindings disagree.
- **FR-003**: A repair commission depends only on completed `isolate-root-cause` and `commission-owner`; it MUST NOT require `verify-enforcement` or any other post-repair verification to have completed. After delivery, `verify-enforcement` MUST check the repaired consumer and the original operation. Counterevidence or failed repair MUST invalidate the affected commission and return the same investigation to `isolate-root-cause` before another repair attempt.
- **FR-004**: Diagnosis-only intake MUST permit completion with the supported causal conclusion and owner and no product modification. Independent review, a `writing` intake explicitly classified as findings-only `review`, and `owner-sdd` `diagnose` MUST NOT be reinterpreted as repair. The required native `review` workflow and existing independent-review limits remain authoritative.
- **FR-005**: For a new canonical GitHub issue, a start of `owner-sdd`, `writing`, `source-transfer`, `mathematical-monograph`, `research-task`, or another implementation-owning route MUST start/resume that normalized issue's `systemic-investigation` instead of creating a competing implementation run. Issue labels, claimed triviality, and harness choice MUST NOT bypass this route. The existing same-identity exclusivity rule MUST allow the one investigation/repair association while continuing to reject other competing owners.
- **FR-006**: Existing implementation runs, including frozen graphs, MUST be guarded at their real implementation boundary. Before any of the following, native admission MUST require a matching valid repair commission: `owner-sdd:execute`; `writing:write` on the draft route; `source-transfer:transfer`; `mathematical-monograph:develop-subject`; `research-task:scout` and `research-task:execute-task`; and `workflow-design:implement`. The same requirement applies to later implementation/convergence/delivery advances, `speckit-flow bind`, and implementation-focused preparation. Refusal occurs before an edit, shell preparation, Git checkpoint, or binding mutation and names the investigation start/resume command. Current graphs MUST enforce the commission at the native transition itself, and the shared native CLI MUST enforce the same lookup at its entry/advance boundary; historical frozen graphs use the CLI guard without rewriting their definition. Prompt text alone is not an admission control.
- **FR-007**: `speckit-flow assign` MUST preserve live itree order, existing native ownership, readiness, prerequisites, and its existing command-and-binding JSON contract. A selected issue without a local plan MUST return its stable investigation start/next route as actionable intake, not an empty-tree result. A selected implementation start/resume MUST be admissible only with a matching valid repair commission; otherwise the returned native route is investigation. The start/advance guards in FR-005 and FR-006 remain necessary even if a caller bypasses the selector.

#### General timer, selector, and native-main lifecycle

- **FR-008**: A general repository wake MUST call `speckit-flow assign OWNER/REPO` from the repository's initialized owner checkout. For `ai`, both the service working directory and selector working directory are `/home/dzack/ai`, and the argument is `dzackgarza/ai`. The same wake MUST treat `base_sha`, `skipped`, existing runs, and current recovery evidence as inventory. It MUST NOT call `speckit-flow list`, start the hourly graph, claim Core2, or invoke `hourly-implementation.py`.
- **FR-009**: When `assign.command` is non-null, a fresh archived `opencode run --agent orchestrator` MUST receive that investigation or commissioned implementation command and the same repository root. The Orchestrator MUST delegate it as the argument vector returned by the selector, adding only `--holder CHILD_SESSION_ID`, and MUST NOT change the workflow, feature, tasks, run ID, work unit, or other binding. For a paused-gate resume it uses the returned `next`; after an actual interrupted engine step, native recovery uses `resume` as required by that run.
- **FR-010**: An invocation MUST create no fresh timestamped outer native run. The session title MUST identify `Repository issue cycle: OWNER/REPO` and run under the existing repository lock. Each wake MUST be fresh and archived. Selector results and native run state, not previous conversation context, are the resume source.
- **FR-011**: `command: null` MUST NOT be treated as `none_due` or completed `empty`. The invocation MUST distinguish at least: actionable skipped issue intake/recovery/dependency; a true owner pause; a valid in-bound active worker; and genuinely empty inventory. Actionable skipped inventory earns an Orchestrator session and a concrete native action. Only explicit pauses or valid active work produce no competing session. Genuinely empty inventory produces no session and no native run.
- **FR-012**: Within an actual cycle, the Orchestrator MUST advance at least one of: issue intake, concrete assigned work, recovery, a prerequisite, or dependency remediation. It MUST repeat the selector in the same wake when the runbook requires it after a prerequisite change. A cycle MUST NOT successfully terminate solely as `none_due`, `empty`, passive waiting, or another fresh run. Once a concrete action has landed, remaining genuine pauses and valid active work may stay without manufactured replacements.
- **FR-013**: A Worker MUST receive exactly one bounded native occurrence with its run/occurrence IDs, authorized paths, acceptance, work type, declared operation contract, checkout, log path, and holder identity. Its ordinary loop is: perform the concrete task; write its source and native checkpoint inputs; attempt the current native advance; read complete commit/push-hook feedback; correct the same occurrence; and repeat until its native result is reached. The native workflow alone commits and pushes. The Worker MUST NOT choose a new task, change acceptance, supervise the host, or create another tracker.
- **FR-014**: The Orchestrator MUST NOT make the Worker's source edits, submit its gate, run its focused check in the Worker's place, or commit/push for it. Delivery verification is read-only inspection of native results and Git. For a native-main unit, the Orchestrator MUST verify the exact delivered SHA using the owned remote and `git merge-base --is-ancestor DELIVERED_SHA FETCH_HEAD` after fetching `refs/heads/main`; on `ai`, `origin/main` MUST contain it. No non-draft PR, PR URL, Core2 workstream, direct integration by the Orchestrator, or timer exit is a substitute.

#### Migration and role enforcement

- **FR-015**: Before enabling the general timer, migration MUST stop new dispatch by exactly `ses_d87057280ffeX3NysMA50wKsMM` and `ses_d86ada621ffeaIEjkiTTj5JilP`, interrupt their active turns, and delete their unfinished automations. It MUST inventory every child and native assignment through `parentID`, holder, run, and checkout ownership. Similar titles or broad process matching MUST NOT be used.
- **FR-016**: Migration MUST consume completed child returns, permit valid in-flight work to finish, or transfer the exact remaining assignment to a live native replacement holder. Transfer MUST preserve run/occurrence IDs, worktree, source, acceptance, evidence, review ownership, and declared operation contract. No active worker may be killed merely to make the old root idle.
- **FR-017**: The old roots MUST be stopped and archived and their unattended tmux drivers stopped before the general timer is enabled. Migration acceptance MUST show no active/unarchived process for either exact root, no unfinished automation in either lineage, no residual root able to dispatch, and every inventoried worker either delivered or held by a native replacement. Attended `interactive` and unrelated sessions MUST NOT be interrupted, archived, or stripped of their existing permissions.
- **FR-018**: Coordinator responsibility is cross-engine allocation, dependency resolution, and original-objective verification. Orchestrator responsibility is one fleet's ordered dispatch, return inspection, continuation, environment recovery, and delivery verification. Worker responsibility is one native planner, test-author, implementer, or independent-review occurrence. The Coordinator MUST NOT directly drive that fleet's Workers, and neither supervisor MUST implement or publish a Worker's task.
- **FR-019**: Effective Orchestrator permissions MUST contain explicit `action: question`, `action: edit`, and `action: write` rules with `resource: "*"` and `effect: deny` after any broader rules, so the resolved results are denial for all three. Shell capability MUST be limited to inspection and named native orchestration/recovery operations with a final default denial; arbitrary source-writing shell and raw `git commit`/`git push` MUST NOT be Orchestrator operations. `opencode debug agents` MUST verify the effective rules, and real attempted `question`, direct edit, direct write, source-writing shell, and prohibited publication operations MUST fail immediately. Prompt text alone MUST NOT be treated as enforcement. Worker `general` continues to deny subdelegation and to receive only its assigned editable/native capabilities.

#### Ownership-aware reaping and recovery

- **FR-020**: The general reaper MUST use these native OpenCode 2.5.1 operations: `GET /api/session` and `/api/session/{id}` for identity, exact working directory, `parentID`, title, agent, and archived/busy times; `GET /api/session/active` for live-turn status; `GET /api/session/{id}/message` for attempted operations and results; `GET /api/experimental/job` for actual native jobs and their declared operations; `GET` and `DELETE /api/experimental/automation[/id]` for owned unfinished wakeups; and `POST /api/session/{id}/interrupt` for the selected turn. Roots MUST match exact general-cycle title, exact repository working directory, and `agent=orchestrator`; descendants MUST come from `parentID`; native runs MUST come from holder/run binding. The reaper MUST NOT use title similarity, `/api/session/status`, `openmath-cycle-reap`, or OpenMath title/lineage matching. Unrelated and titleless sessions have no inferred ownership.
- **FR-021**: Every new owned delegation MUST declare its work type and operation contract before the child starts. The outcome MUST be a native stage result, assigned task result, or declared operation result, not an arbitrary changed message. The bound MUST use this table and the existing contract at its actual owner:

| Work type | Required outcome and applicable bound |
| --- | --- |
| Implementation | The bound unit reaches its native accepted/published result. The existing one-red/one-post-fix check contract applies. After two materially different approaches fail against the same acceptance, the existing `task_too_large` route is required; further guesses do not extend execution. |
| Specification, planning, or prose authoring | The current occurrence produces its required artifact, the specified validation evidence, and its gate result. The finite operations declared for that occurrence are the bound; unrelated reads, repeated rewrites, and unchanged validations are not new outcomes. Existing native review/loop limits govern returns. |
| Independent review | The reviewer returns the complete fixed report and actual verdict after inspecting all required inputs. The same single review occurrence is not kept alive by repeated status output; existing fresh-reviewer and review-count rules govern another review. |
| Focused check or test | The selected real check produces its result within the planned 60-second default process bound or the slower bound explicitly established from measured setup/runtime in the accepted plan. |
| Native focused preparation | The declared recipe produces its result within the existing 300-second native preparation budget; the existing 310-second graph shell timeout remains the outer engine guard. |
| Other build, export, proof, or native shell operation | The operation produces its declared result within the exact frozen graph `timeout` or accepted measured operation bound. A mathematical candidate budget also continues to bound submitted candidates, not elapsed time. |

- **FR-022**: Tool results, message timestamps, token counts, and job flags MUST NOT reset a bound or establish progress by themselves. A result counts only when it supplies a still-missing declared operation outcome, changes the relevant native occurrence, or resolves the recorded external prerequisite. Once the applicable bound is exhausted while the same intended outcome remains incomplete, the reaper MUST reclaim despite newer results or `running` status. A valid job within its bound MUST be preserved.
- **FR-023**: If no valid operation is running but a declared operation remains pending, the Orchestrator MAY make one concrete recovery through the native owner. At a later inspection, reclamation is justified when that recovery produced no new declared outcome and the native repeated-handover/stalled evidence is present. This comparison uses the retained native result, not elapsed age or the presence of any newer message.
- **FR-024**: Reclamation MUST delete only unfinished automations in the selected owned lineage and interrupt only the selected child/root turn. Failed or malformed API responses MUST propagate as failures. Interruption does not delete the session, transcript, source, worktree, native run, or review evidence.
- **FR-025**: After reclamation, the Orchestrator MUST resume the same paused gate with `speckit-flow next RUN_ID --holder NEW_CHILD_ID`, or an interrupted/failed engine step with `speckit-flow resume RUN_ID` as its native state permits. The replacement receives the actual retained operation failure and source. If the causal failure is unexplained, another repair waits for `systemic-investigation`. Unknown parentage, run, holder, or bounds MUST disable mutation and initiate investigation.

#### OpenMath reconciliation and environment ownership

- **FR-026**: The existing `openmath-orchestrator.yml` MUST replace successful `none_due` termination with native reconciliation of filtered inventory. Review-pending/failed, idle/issued authors, failed engine, stalled, stuck, exhausted, retired, blocked, and no-index/tree-error states MUST route to the already established owner operation: author/review recovery, permitted engine resume, causal investigation, authorized successor/decomposition/planning, index/tree repair, or prerequisite/dependency owner. No second OpenMath driver, scheduler, or tracker is permitted.
- **FR-027**: Before a fresh OpenMath session/native cycle is created, its existing wake MUST distinguish actionable lanes from a truly empty fleet using the live lane snapshot and existing allocator/readiness evidence. Truly empty inventory creates no new session or timestamped native run. A cycle that was admitted for concrete work may finish after that work with pauses and valid writers retained; it MUST NOT report an empty action as concrete progress.
- **FR-028**: The OpenMath 80%-used worker-admission classification MUST be removed without a replacement percentage. Each operation SHOULD continue when it fits. A concrete failed disk/container/pin/host operation or evidence that required bytes for the next operation exceed available bytes MUST go to the Orchestrator's existing environment owner, while independent eligible work continues. Existing `disk-repair` maintenance and its safety checks remain at their owner.

#### Native-main preflight and reclamation

- **FR-029**: Native-main preflight MUST apply exactly when `git-stage.destination()` returns a native remote and the selected frozen graph invokes the native Git checkpoint path accepted by `active_stage`. In that case `start` MUST require `git symbolic-ref --short HEAD` to equal `main` before native run creation, and `bind` MUST apply the same check before writing `binding.json`. Existing-run starts/resumes check the frozen graph of that run. A graph/repository outside that predicate keeps its existing delivery route.
- **FR-030**: Existing `speckit-flow reclaim` safety checks MUST remain: current-command use, any non-completed run, dirty/untracked content, unpublished HEAD, live/locked worktree protection, and successful Git removal. For work governed by the FR-029 predicate, the required delivered revisions are current worktree `HEAD` plus every delivery SHA recorded by the worktree's completed native runs (`units.jsonl` and the native push result); failure to resolve any required revision is a preservation reason, not delivery. Reclamation MUST fetch the owned remote's `refs/heads/main` and prove every required revision is its ancestor; on `ai`, this is `origin/main`. Current HEAD is still required so later unpublished local commits cannot hide behind an older delivered run. Containment on any other remote branch does not satisfy this check. A non-native worktree retains its existing remote-branch rule.

#### Credential dependency and evidence

- **FR-031**: Run `3ca1955b` alone owns the supported native service-spawn environment-source mechanism and its implementation/review. It MUST make any first caller evaluate the authorized home direnv environment at native daemon spawn. `OPENMATH_OS_API_KEY` MUST have its only persistent value in `~/.envrc`, while provider configuration continues to reference the variable. No timer export, wrapper-only repair, literal service-map value, systemd key file, argv/log disclosure, runtime secret cache, or other second store is permitted.
- **FR-032**: Credential acceptance MUST retain the unchanged real automatic-start/HTTP regression, preservation of unrelated service environment, a natural fresh ordinary service start, and completion of the unchanged flock-guarded OpenMath production cycle with authenticated calls. Active sessions MUST NOT be killed to force startup. Before run `3ca1955b` delivers, this feature MUST name it as a dependency and MUST NOT claim host-wide authenticated production recovery.
- **FR-033**: Actual run/work/consumer evidence MUST stay at its existing owner: issue and governing artifacts for requirements, native run state for occurrences/bindings/blockers, existing run logs for failure evidence, API lineage for live sessions, and Git for delivered revisions. No metric, status dashboard, new telemetry database, or orchestration tracker is authorized.
- **FR-034**: Operational acceptance MUST compare F1–F5 and the credential case before and after through their original consumers. It MUST distinguish measured outcomes from hypotheses and retain negative results. Completing this bounded feature MUST NOT close `dzackgarza/ai#141` or mark its wider obligations complete.

### Key Entities

- **Work unit**: The normalized owning issue (`OWNER/REPO#NUMBER`) or other stable assignment identity. It retains the original issue, acceptance evidence, and feature/task identity.
- **Systemic investigation run**: The native owner of incident evidence, causal isolation, commission, and later enforcement verification. It may coexist with the commissioned repair run for the same normalized issue.
- **Owner commission**: The native output of completed `commission-owner`. It links the supported causal conclusion to an exact repair owner, assignment, delivery route, and original-operation acceptance. It is valid before repair verification and becomes invalid on counterevidence.
- **Selection**: The output of `speckit-flow assign`: `command`, `base_sha`, feature/tasks/run identity when selected, and `skipped` reasons. `command: null` is not an inventory verdict by itself.
- **Native occurrence**: A current gate or engine step within a run, addressed by its native run ID and occurrence ID. A Worker owns only the delegated occurrence; a reviewer owns only the review verdict.
- **Worker lineage**: The general root session, descendants identified by `parentID`, native holder/run mapping, and unfinished automations. Ownership unknown means preserve and investigate.
- **Declared operation contract**: Work type, intended outcome, exact focused/native operation and its established bound, retained result locator, and native recovery path. New messages and running flags are not contract outcomes.
- **Native delivery receipt**: Native stage output or `units.jsonl` identifying the delivered unit and revision. Actual delivery additionally requires inclusion in the graph's owned main destination; a timer exit or remote topic branch is insufficient.
- **Migration inventory**: The two exact old roots, all descendants/automations/native assignments, and each disposition: delivered, finishing, transferred, or preserved unrelated/attended work.
- **Credential dependency**: Run `3ca1955b`, its native service-start interface, one `~/.envrc` key source, and its unchanged startup and OpenMath consumer acceptance.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001 D-03 / commissioned item 1**: For each implementation-owning entry named in FR-006, an uncommissioned issue cannot bind, prepare, advance implementation, or make a native Git checkpoint. A matching commission admits repair before enforcement verification, and counterevidence returns to isolation. Diagnosis-only and historical independent-review paths remain intact.
- **SC-002 D-02 / native lifecycle**: From a clean user-systemd working directory with no scheduled chat and no PR, a selected valid unit is delegated to a Worker and its exact tested native revision is proved on `origin/main`. All selector, working-directory, holder, and native receipt fields agree; the hourly helper is never called.
- **SC-003 D-05 / empty and filtered inventory**: Filtered open work yields a recorded intake, work, recovery, prerequisite, or dependency action. A genuinely empty inventory yields zero new OpenCode sessions and zero new native runs. Paused-only and valid-active-only inventories yield zero competing writers and zero fabricated tasks.
- **SC-004 D-04 / reaper regression**: With repeated new tool results and a running-job flag beyond the applicable declared bound, the same incomplete outcome leads to child/automation reclamation. Source and native run evidence survive, and recovery resumes the same native run. The valid in-bound build and unknown-owner controls receive no mutation.
- **SC-005 D-06 / migration**: The two exact old roots are stopped and archived before timer enablement, no residual unattended root or unfinished lineage automation can dispatch, and every inventoried active Worker is either delivered or owned by a live native replacement. Attended interactive and unrelated controls remain running and unchanged.
- **SC-006 Commissioned item 2 / roles**: Effective agent inspection proves the Orchestrator's question and direct-edit denials. Real attempted question, edit/write, and direct publication operations fail. A Worker independently completes its write/advance/feedback loop, and the Orchestrator verifies rather than performs it.
- **SC-007 Commissioned item 4 / Git**: Native-main detached-HEAD start and bind fail before authoring; non-native routes proceed under their own rules. Reclamation permits only a clean, inactive, completed, native-main-delivered worktree and preserves every dirty, unpublished, open, paused, failed, active, locked, or topic-branch-only control.
- **SC-008 Later forest/environment direction**: Every admitted OpenMath or general cycle records at least one concrete intake/work/recovery/prerequisite/dependency action before a successful pause. An ordinary code-writing operation with 40 GiB free proceeds; a real operation-fit/failure case goes to the Orchestrator while independent work continues.
- **SC-009 Later credential direction**: After run `3ca1955b` lands, uncredentialed first callers of different kinds authenticate fresh services without another persistent key, and the unchanged OpenMath unit completes its actual cycle. Before that owner lands, reports contain the dependency and no production-success claim.
- **SC-010 Original motivating outcomes**: F1's unattended question no longer blocks by construction; F2's implementation is performed by Workers; F3's two long-lived roots are retired; F4's runaway/late-Git cases are recovered earlier; F5's issue enters native causal ownership. The comparison uses actual original consumers, not a successful timer or agent assertion.
- **SC-011 Bounded ai#141 acceptance**: All four commissioned items, D-02 through D-06, and the later worker-loop, non-sterile-cycle, environment, and credential directions have direct acceptance evidence. The broader original ai#141 obligations remain explicitly open at `dzackgarza/ai#141` rather than being silently declared complete.

## Assumptions

- Authorized repositories already have initialized Spec Kit infrastructure, an established issue/task order, and a local owner checkout. Planning missing prerequisites belongs to native investigation/planning, not Worker invention.
- The Coordinator supplies owner pauses and authorized repository/workstream scope. A pause not established through that authority is not inferred from inactivity.
- Every parent, child, holder, and native run association must be established before mutation. `parentID`, holder/run bindings, and exact root metadata are the ownership evidence.
- Existing native operation bounds remain in force. No new wall-clock, retry, performance, load, scale, token, or tool-count target is assumed. A missing declared bound prevents delegation until the owner supplies the applicable native contract.
- Native Git commits and pushes remain workflow-owned. Direct-push restrictions for `ai` remain unchanged, and no PR-only lifecycle is introduced.
- Existing valid design/specification/planning/review evidence is reused while its relevant inputs are unchanged. A new gate does not invalidate unrelated accepted work.
- Native run `3ca1955b` remains open and owns the upstream/fork credential interface. This feature takes no ownership of that implementation and uses no copied secret in acceptance.
- Attended interactive work, unrelated sessions, OpenMath's one existing driver, and existing `disk-repair` maintenance continue under their current contracts.
- Broader ai#141 work remains for its owning issue: representative 2026 transcript reconstruction beyond F1–F5 and the credential case; reusable systematic deduction and replay in non-bug investigations; complete historical comparison of diagnostic correctness, root-cause repairs, repeated experiments, completion, manual correction burden, time, and maintenance cost; and removal of redundant voluntary-procedure instructions. Those obligations are not claimed by this bounded specification.
