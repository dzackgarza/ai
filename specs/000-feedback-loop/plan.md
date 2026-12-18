# Implementation Plan: Shared feedback timing completion

**Feature**: `specs/000-feedback-loop`

**Technical context**: Existing Bash/Python/just execution boundaries consume the published QC JSONL/reader interface; native tools and versions remain source-owner qualified. No new performance target, runtime dependency or timing implementation is introduced by this planning document.

**Scope**: Existing FR-005–FR-010 and ai#84. Other open feedback-loop requirements retain their original acceptance and are not closed by this task slice.

## Order and owner boundary

The separate `ai` worker first publishes T001's complete shared contract. A separate `ai-review-ci` worker
implements its existing feature000 tasks. QC T009 publishes the complete shared record/publication mechanism and
the actual Lean/Lake and Python/Sage/libgap core-path acceptance after QC T001/T002/T003/T006/T008 and AI T004,
the native checkpoint publication of every repository with `speckit.nativeGit`. Contract001
T036 adopts that exact tuple on its existing compatible T022 baseline before its own preparation/build/check,
then precedes contract001 T001/T002 and contract002 T001/T007. Contract001 T003 reuses it after core002 T007.
Leaves089 T001, formal010 T014 and CAS160 own initial local adoption before their first preparation/build/check;
formal T001 has no recording prerequisite ([lean-categories 849c451](https://github.com/dzackgarza/lean-categories/blob/849c45170331c6b10e51c5e58a447dede08eacbb/specs/010-public-api-functorial-transport/tasks.md)), and its checks made after T014 lands record through it; T015 produces the early resident capability. [Completed CAS T179](https://github.com/dzackgarza/cas-dsl/blob/79cb604f48e51bfaa63f9d0f5bfda7f3d347e395/specs/001-categorical-research-language/tasks.md) supplies the actual current operation after T168, genuine T009 and CAS T180's independently fixed and qualified C11 source; T013 consumes it before final CAS T171. Leaves000 T001 completes its adapter after the first089 T001 port. All exercised
preparation, build, fixture, constructor/map and nested service work is recorded from that first invocation,
with durable ordinary publication. The existing local hook timer alone does not meet this requirement.

QC T002 first publishes its complete common recording/context/reader/durable-publication interface independently
of T003/T006/T009. Complete QC T011 next publishes native descendant observation intervals and actual
invocation-specific relevant input/environment context through its existing command/reader owners. Focused and
CI callers retain their own launch, native result, output and cancellation policies; CI does not acquire the
focused timeout or process-group cleanup. Initial-launch exception handling stays with its original owner;
observer failure is separate. Native in-process test/fixture/job/computation hooks retain their observations. A
separate implementer in [lean4 feature001][native-tasks] consumes both releases for supported non-Lake T001
bootstrap. T011 completes the reserved-tag policy source next; T002–T005 form one complete assignable producer unit: every Lake/TOML/focused entry requires its full
in-process setup observation. T006 qualifies the complete candidate, and T007's tested source/interface/archive
release precedes QC T006. The authoritative bootstrap observations use QC T002's acknowledged
owned-root/native-semantic starts and QC T011's asynchronous actual descendant lifecycle/input observations.
Missing or truncated observations and observer/sink failure reject complete history; actual native failure or
interruption remains a recorded native outcome. Compiler/cache identity and native perf behavior remain
unchanged, with no observation views. The native owner fixes and qualifies the actual compiler/Mathlib tuple;
after T007 and CAS T172, complete T009 qualifies/releases4.32 before complete T010 qualifies/releases4.36; both feed retained full T008. T009 supplies Notebook001 T003, and T010 supplies T004 before T012/T014, retaining the complete historical matrix without delaying the initial core. The
separate [Cargo source owner][cargo-tasks] starts after T172 and published QC T002/T011. Complete QC T012 and Cargo T001–T004 form one cross-owner qualification unit with separate implementers, including prepared native-libtest execution/validation and complete first-use constituent recording. Shared live ingress, native hooks and producer sources precede their first affected invocation; every task's full acceptance and the complete joint native matrix, including centrally source-qualified valid feature/CI coverage, precede completion, then T005 publication supplies QC T005. Neither native producer waits for its own QC profile consumer; the AI implementer never
performs those source-owner edits.

AI T001 and QC T009, including the producers required by T009, precede [cas-dsl T172][cas-gate]. Their
acceptance uses independent existing native fixture callers. The complete QC T012 plus Cargo T001–T004 unit instead requires T172 and published QC T002/T011; its
native release precedes QC T005, and therefore the full QC T010 and AI T002–T003 closure follows the core. No
required core producer waits for T172. Unselected Bun/Rust/docs-only adapters do not delay the core-ready
release. QC T010 still requires all T001–T009, T011/T012 and the complete original profile/work-kind matrix. AI
T002–T003 consume and independently qualify that complete later tuple before publishing it to leaves000 T003 and contract [feature001 T035][contract-tasks].
Those separately allocated receiving tasks then complete their actual integrations; T035 also consumes its existing T003 harness under the sole contract feedback specification.
CAS T056 consumes both completed receiving results and the published producer tuple. Every original all-profile obligation remains mandatory.

The initial Lean archive uses the [qualified native Linux stage2 install/publication route](https://github.com/dzackgarza/lean4/blob/c65a97ae060f9f587417935d281bf9e10811220c/specs/001-native-build-observations/research.md#initial-linux-archive-construction-and-publication). The complete producer prepares each ON root's native dependency layout; T011 completes the release-policy source before coupled T002–T005; T005 retains full FR009 acceptance before T006 qualifies that exact source. T007 packages and verifies the tested archive without adding source edits or requiring a repository-wide immutable-release setting. Complete native-suite and external-client qualification remain mandatory; later Cargo/platform work does not construct this initial artifact.

## Design

**Constitution check**: Follow the existing AGENTS.global.md/runbook and sole feedback specification without amendment; retain native Git ownership, independent acceptance, complete original scope and separate implementing owners. The existing spec supplies the record model, public caller contract and ordinary validation journey; no duplicate schema, API or validation document is needed.

The current global requirement in `spec-kit/workflows/README.md` is retained in full. Clarification belongs in
that existing *Timing history* paragraph and its operator references, not a competing global policy. This
feature's spec owns the local application and exact cross-repository dependency.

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

## Completion milestones

| Milestone | Task | Complete result |
| --- | --- | --- |
| Shared producer contract | T001 | Existing default, source/input context, coverage and repository publication agree; exact QC receiving tasks are ready |
| Native-Git publication | T004, after T001 and published QC T002 | The native checkpoint stages every finalized pending record of its evidence cut ([research](research.md#native-git-publication-of-timing-records)) |
| First-core shared capability | Separate QC T009, after T001, AI T004 and QC T001/T002/T003/T006/T008 | Exact shared recorder/publication release and complete current core-profile evidence, before first core feedback |
| Shared implementation consumption | T002, after QC T010 | All actual ai feedback recipes use the published shared implementation and preserve native behavior |
| Repository-carried evidence | T003 | A fresh checkout can compare real complete and interrupted nested runs; operator guidance and caller task handoff agree |

T003 fully qualifies and publishes the exact ai/QC revisions, public interfaces and history before the separately
allocated leaves000 T003 and contract001 T035 implementations. Their complete actual results are required by CAS T056;
no spec/task checkbox, issue link or CI artifact alone proves the entire shared timing requirement implemented.

[cas-gate]: https://github.com/dzackgarza/cas-dsl/blob/79cb604f48e51bfaa63f9d0f5bfda7f3d347e395/specs/001-categorical-research-language/tasks.md#core-transport-gate
[qc-tasks]: https://github.com/dzackgarza/ai-review-ci/blob/55445ebcafa7b810de454460566b86a4a53d59df/specs/000-feedback-loop/tasks.md

The [checked dependency graph](timing-dependencies.dot) records the exact owner-task prerequisites. The existing Spec Kit task files remain the allocation and completion authority.

[contract-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts/blob/892c5954f1317762567c720880b9db523f8d9606/specs/001-released-contract-v2/tasks.md

[native-tasks]: https://github.com/dzackgarza/lean4/blob/68814bad22bbed9eaec1c31e5ca05108cb398334/specs/001-native-build-observations/tasks.md
[cargo-tasks]: https://github.com/dzackgarza/cargo/blob/a52a3b360ad3a2040b283a7e2d9428da1fc6f86c/specs/001-native-build-observations/tasks.md
