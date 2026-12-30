# Implementation Plan: Shared feedback timing completion

**Feature**: `specs/000-feedback-loop`

**Technical context**: Existing Bash/Python/just execution boundaries consume the published QC JSONL/reader interface; native tools and versions remain source-owner qualified. No new performance target, runtime dependency or timing implementation is introduced by this planning document.

**Scope**: Existing FR-005–FR-010 and ai#84. Other open feedback-loop requirements retain their original acceptance and are not closed by this task slice.

## Order and owner boundary

[timing-dependencies.dot](timing-dependencies.dot) is the checked graph of owner-task prerequisites across `ai`,
`ai-review-ci`, `lean4`, `cargo`, `cas-dsl`, `lean-categories`, `lean-cas-dsl-leaves` and
`lean-cas-dsl-leaf-contracts`; this plan states owners and obligations, not those edges.

The separate `ai` worker publishes T001's complete shared contract, makes the native checkpoint the publication
of every repository with `speckit.nativeGit` (T004), routes the receiving QC work to its separate implementer
(T005, T007, T008) and requests the amendment of the receiving tasks of QC T009 and the adopters (T006). T002–T003 consume and independently qualify
the complete tuple and hand it to the separately allocated leaves000 T003 and [contract feature001 T035][contract-tasks]
implementers. The ai worker never performs QC, leaf, contract or native source-owner edits.

A separate `ai-review-ci` worker implements its existing feature000 tasks. QC T002 publishes the complete common
recording/context/reader/durable-publication interface independently of the profile adapters. Complete QC T011
publishes native descendant observation intervals and actual invocation-specific relevant input/environment
context through its existing command/reader owners. QC T009 publishes the complete shared record/publication
mechanism and the actual Lean/Lake and Python/Sage/libgap core-path acceptance; its acceptance uses independent
existing native fixture callers. QC T012 and Cargo T001–T004 form one cross-owner qualification unit with separate
implementers, including prepared native-libtest execution/validation and complete first-use constituent
recording; shared live ingress, native hooks and producer sources are installed before their first affected
invocation, and every task's full acceptance and the complete joint native matrix, including centrally
source-qualified valid feature/CI coverage, precede completion. QC T010 requires the complete original
profile/work-kind matrix.

Each core adopter (contract001 T036, leaves089 T001, formal010 T014 and CAS160) records through that mechanism
from its first preparation/build/check. All exercised preparation, build, fixture, constructor/map and nested
service work is recorded from that first invocation, with durable ordinary publication. The existing local hook
timer alone does not meet this requirement. Contract T035 also consumes its existing T003 harness under the sole
contract feedback specification.

Focused and CI callers retain their own launch, native result, output and cancellation policies; CI does not
acquire the focused timeout or process-group cleanup. Initial-launch exception handling stays with its original
owner; observer failure is separate. Native in-process test/fixture/job/computation hooks retain their
observations. A separate implementer in [lean4 feature001][native-tasks] consumes the QC T002 and T011 releases
for supported non-Lake bootstrap; every Lake/TOML/focused entry requires its full in-process setup observation.
The authoritative bootstrap observations use QC T002's acknowledged owned-root/native-semantic starts and QC
T011's asynchronous actual descendant lifecycle/input observations. Missing or truncated observations and
observer/sink failure reject complete history; actual native failure or interruption remains a recorded native
outcome. Compiler/cache identity and native perf behavior remain unchanged, with no observation views. The native
owner fixes and qualifies the actual compiler/Mathlib tuple and retains the complete historical matrix. The
separate [Cargo source owner][cargo-tasks] owns the Cargo producer. Every original all-profile obligation remains
mandatory.

The initial Lean archive uses the [qualified native Linux stage2 install/publication route](https://github.com/dzackgarza/lean4/blob/c65a97ae060f9f587417935d281bf9e10811220c/specs/001-native-build-observations/research.md#initial-linux-archive-construction-and-publication). The complete producer prepares each ON root's native dependency layout; T005 retains full FR009 acceptance and T006 qualifies that exact source. T007 packages and verifies the tested archive without adding source edits or requiring a repository-wide immutable-release setting. Complete native-suite and external-client qualification remain mandatory; later Cargo/platform work does not construct this initial artifact.

## Design

**Constitution check**: Follow the existing AGENTS.global.md/runbook and sole feedback specification without amendment; retain native Git ownership, independent acceptance, complete original scope and separate implementing owners. The existing spec supplies the record model, public caller contract and ordinary validation journey; no duplicate schema, API or validation document is needed.

The current global requirement in `spec-kit/workflows/README.md` is retained in full. Clarification belongs in
that existing *Timing history* paragraph and its operator references, not a competing global policy. This
feature's spec owns the local application and links the checked cross-repository dependency graph.

Reuse the existing ai-review-ci JSONL recorder, hook/focused runner records, native reports and history reader.
Their common contract carries source/input revision, run and child identities, selected child input/environment
names, presence and fingerprints (unset differs from empty), and source-observed time/result. Raw selected and
unselected environment values stay out of persistent history, evidence attachments and diagnostics, including
parse failures. Initial-launch exceptions retain their original class, errno and filename; observer failure
remains distinct. Native commands and nested work emit actual events at their existing execution boundary;
wrapping only the outer recipe does not satisfy coverage.

Finalized records live in the consumer's tracked `records/timing/`. Each run owns its file, so concurrent
workers do not edit a single accumulated ledger. Live append-only records and unfinished-run evidence remain
durable in the existing run workspace/Git common directory until ordinary authorized workflow publication.
Publication declares a finite evidence cut. Existing CI artifacts transfer records into that publication; they
are not the retention guarantee. Publication does not rerun the measured work, and the recorder never commits or
pushes. Its own later hook observations are pending for the next publication. The same QC T002 reader and single
sink retain legitimately surviving native work beyond the caller's original return. The caller does not join
capture drainage or change its original bound or cancellation policy. Actual later terminals and capture closure
complete that pending history; observation loss remains incomplete. Before publication, the same positional
reader must expose the caller's available local observations together with retained published history. Two
ordinary runs on different source/input revisions must be immediately comparable without rerun, manual archive
or forced publication. Existing run/event identities prevent duplicate rows across the stores and cut. Pending
live capture, completed capture and actual interruption remain distinct; missing finish alone does not prove
interruption.

The shared implementation remains in ai-review-ci. This repository adds only the necessary thin invocation/event
wiring to its actual `justfile` and script execution boundaries. It does not copy a recorder, add an archive
service, move builds into hooks, install dependencies during focused runs or impose a new latency requirement.
Incomplete or failed runs remain comparable observations, not successful measurements manufactured from absent
data.

## Outcomes

| Outcome | Tasks | What the user can verify |
| --- | --- | --- |
| v1.1 Recover finalized timing records from a native Git checkpoint | T001, T005, T009, T010, T004, T011, T012 | A fresh checkout contains the complete timing history through its evidence cut, including ignored files. |
| v1.2 Publish the first-core timing release and its receiving tasks | T006, T007 | The core timing release is on ai-review-ci main, and each receiving owner lists its routing task as a prerequisite. |
| v1.3 Trace actual feedback work from invocation to its recorded inputs | T008, T002, T003 | The shared reader shows source and input context for real feedback runs across profiles, including interrupted and nested work. |

Accepted work reaches main when its milestone is complete. T008 waits for QC T010, which waits through QC T012 and
T015 for cas-dsl T172. T172 follows cas-dsl T197, and T197 waits through feature 024 T004 for T007. T008 and the
two tasks that follow it therefore have their own milestone, so that T004 and T007 can publish first.

## Work and dependencies

| Capability or input | Task | Complete result |
| --- | --- | --- |
| Shared producer contract | T001 | Existing default, source/input context, coverage and repository publication agree; exact QC receiving tasks are ready |
| QC Unit 1 routing | T005 | The ai-review-ci main revision at which QC feature000 Unit 1 (T001, T002) is recorded complete |
| Adopter receiving tasks | T006 | Each receiving owner has a local routing task for AI T004 and (outside ai-review-ci) the QC T009 tuple in its prerequisites |
| Native-Git publication | T004 | The native checkpoint commits every finalized pending record of its evidence cut, whether or not ignore rules match it ([research](research.md#native-git-publication-of-timing-records)) |
| First-core shared capability | Separate QC T009, routed by T007 with QC T008 | Exact shared recorder/publication release and complete current core-profile evidence, before first core feedback |
| Complete profile matrix | Separate QC T010, routed by T008 | The published all-profile release |
| Shared implementation consumption | T002 | All actual ai feedback recipes use the published shared implementation and preserve native behavior |
| Repository-carried evidence | T003 | A fresh checkout can compare real complete and interrupted nested runs; operator guidance and caller task handoff agree |

T003 fully qualifies and publishes the exact ai/QC revisions, public interfaces and history and hands them to the
separately allocated leaves000 T003 and contract001 T035 implementations. No spec/task checkbox, issue link or CI artifact alone proves the entire shared timing requirement implemented.

[qc-tasks]: https://github.com/dzackgarza/ai-review-ci/blob/55445ebcafa7b810de454460566b86a4a53d59df/specs/000-feedback-loop/tasks.md

The [checked dependency graph](timing-dependencies.dot) records the exact owner-task prerequisites. The existing Spec Kit task files remain the allocation and completion authority.

[contract-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts/blob/892c5954f1317762567c720880b9db523f8d9606/specs/001-released-contract-v2/tasks.md

[native-tasks]: https://github.com/dzackgarza/lean4/blob/68814bad22bbed9eaec1c31e5ca05108cb398334/specs/001-native-build-observations/tasks.md
[cargo-tasks]: https://github.com/dzackgarza/cargo/blob/a52a3b360ad3a2040b283a7e2d9428da1fc6f86c/specs/001-native-build-observations/tasks.md

## Acceptance by unit

Apply the focused controls below as well as the repository checks. The unit numbers identify the original records. Work on a shared outcome stays together through acceptance.

### 1: T001

The full existing shared requirement has one precise storage/context/coverage contract and an exact separate receiving implementation owner.

### 2: T005

The ai-review-ci main revision at which QC feature000 Unit 1 (T001, T002) is recorded complete in its tasks.md is this task's evidence.

### 9: T009

The native-Git publication of timing records has an independently accepted product design and an aligned specification, and the runbook and spec state that reviewed decision.

### 10: T010

The analysis-1 planning repair of run 4f97f54a (its repair-1.md, found consistent by its analysis-2.md) is on main in spec.md, plan.md and debt.md, and in the text of this task list's existing units.

### 4: T004

A native checkpoint publishes into `records/timing/` every finalized pending record of the clone at its evidence cut, whichever run, worktree or hook produced it, without rerun, recorder commit or hook-added file; later observations, including the checkpoint's own hook records, stay pending and enter the next checkpoint.

### 11: T011

The native-Git tests run their recorder program, SSH transport and hooks from tracked fixture files that take paths from arguments or environment values, with unchanged assertions; the T004 boundary acceptance proves nothing by searching workflow text.

### 12: T012

The failing `test_task_bound_commits` cases outside T004 have one open bug issue on dzackgarza/ai; dzackgarza/ai#181 carries a checked acceptance tasklist and stays closed as completed; debt.md holds audit 2's debt rows.

### 3: T006

On each receiving owner's main, QC T009 and each core adopter task list in their prerequisites a local routing task for AI T004 (and, outside ai-review-ci, for the QC T009 tuple), naming the owning issue URL in its unit heading or description; those owner revisions are this task's evidence.

### 5: T007

The published ai-review-ci feature000 T008/T009 release is on ai-review-ci main, and its revision is this task's evidence.

### 6: T008

The published ai-review-ci feature000 T010 release is on ai-review-ci main, and its revision is this task's evidence.

### 7: T002

All actual ai feedback work uses the complete published central implementation and preserves its native outcome.

### 8: T003

A fresh checkout compares the complete real nested and interrupted evidence with source/input context; the separately allocated leaf and contract workers receive the actual accepted release tuple.

[leaves-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaves/blob/b92c5124c764831d71a930b52c61650629e86d8d/specs/000-feedback-loop/tasks.md
