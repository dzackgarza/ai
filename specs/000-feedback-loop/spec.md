# Feature Specification: Development feedback loop

**Feature Branch**: `000-feedback-loop`
**Created**: 2026-12-12
**Status**: Draft (records the measured current state; unmet requirements are marked)
**Input**: The constitution defaults in
[spec-kit/workflows/README.md](../../spec-kit/workflows/README.md) (feedback-loop
specification, feedback cadence, logging, timing history) applied to this
repository's `justfile` and test files.

This is the one specification of how a change to this repository is exercised
while it is being made, and the only one that states timing.

## Current state (measured at 9b1a011; FR-005 and FR-006 notes read at ai b586cbd and ai-review-ci f26b379)

Focused recipes (public unless marked), one per tested area:

| Recipe | Runs | Bound |
| --- | --- | --- |
| `test-skill-cli case=""` | `opencode/skill-cli` `tests/test_cli.py` through `ai-test-focus --runner pytest` | shared 60 s focused bound |
| `test-task-bound-commits case=""` | `scripts/tests/test_task_bound_commits.py` | `timeout --kill-after=5s 60s` |
| `test-tmux-opencode-restore` | `opencode/scripts/tests/test_tmux_opencode_restore.py` | 60 s |
| `test-fallback-runtime` | one case of `test_rate_limit_fallback_runtime.py` | 60 s |
| `test-lit-search` | `opencode/scripts/tests/test_lit_search.py` | 60 s |
| `test-speckit-recovery case=…` | `scripts/tests/test_owner_sdd_gate_options.py` | none |
| `test-research-task-workflow case=""` | `scripts/tests/test_research_task_workflow.py` | none |
| `test-openmath-orchestrator`, `test-openmath-allocate`, `test-openmath-disk-due`, `test-disk-repair`, `test-reclaim` (`case=""`) | the matching `scripts/tests/test_*.py` | none |
| `test-lean-reduction`, `test-research-premises` | the matching `scripts/tests/test_*.py` | none |
| `test-searxng-measure case=""` | `scripts/tests/test_searxng_measure.py` | none |
| `test-stop-hooks case=""` | `spec-kit/workflows/formal/StopCheck.lean` | none |
| `test-flow-cases case=""` | `spec-kit/workflows/formal/FlowCheck.lean` | none |
| `test-command-limit case=""` | `scripts/tests/test_command_limit.py` | `timeout --kill-after=5s 60s` |
| `test-speckit-flow` (private) | `spec-kit/workflows/test_owner_sdd.py` | none |

`scripts/tests/test_home_clean.py`, `test_own_commits.py` and
`test_sync_mcp_projects.py` have no recipe.

Checkpoint and CI recipes (private):

| Recipe | Runs |
| --- | --- |
| `test-commit` | `check-plan-task-dirs`, then `ai-review-ci local-check --scope staged` |
| `test-push` | `build-config` (`uv run … opencode/scripts/build_config.py`), then `ai-review-ci local-check --scope push` |
| `test` | Markdown entrypoint checks, skill WikiLink and front-matter checks, the skill CLI tests, `test_rate_limit_fallback.py` |
| `test-ci` | `build`, `check-plan-task-dirs`, `test`, then `ci-triage.py docs-and-configs` with Python lint, TypeScript lint and mypy as caller checks |

The repository has no `.github/workflows`: no workflow runs `test-ci`, on push
or otherwise.

## User Scenarios & Testing

Stories1–3 use the existing terminal and CI interfaces. A focused recipe accepts
its existing file/case selector, shows native output and a final pass/fail or
interruption result, and identifies its retained log. A hook shows the relevant
staged/outgoing scope and any rejected file. The complete CI run identifies its
source revision and reports the native checks and failures. Invalid selectors,
missing preparation and interrupted runs retain their existing diagnostics;
timing recording does not turn those states into success or require another UI.

### User Story 1 - Exercise one area while editing (Priority: P1)

A contributor changing one script runs the recipe for its test file, or one
case of it, and gets a bounded pass/fail answer with a log.

**Independent Test**: `just test-task-bound-commits <case>` runs one case and
is killed after 60 s if it hangs.

### User Story 2 - Hooks gate only what is leaving (Priority: P1)

**Independent Test**: stage a Python file with a syntax error and run
`just test-commit`; the commit tier rejects it naming the file.

### User Story 3 - The complete checks run at a declared boundary (Priority: P1)

**Independent Test**: push a commit to `main` that breaks a skill's front
matter; a workflow run on that commit fails.

## Requirements

- **FR-001**: Every focused recipe MUST have a process bound. *Current state:
  partly met; 6 of the 18 focused recipes are bounded at 60 s (five by
  `timeout`, one by `ai-test-focus`); the other 12 have no bound.*
- **FR-002**: Every test file MUST be reachable from a focused recipe or the
  complete checks. *Current state: not met for `test_home_clean.py`,
  `test_own_commits.py` and `test_sync_mcp_projects.py`.*
- **FR-003**: `test-commit` and `test-push` MUST NOT run builds or installs
  (Feedback cadence). *Current state: `test-commit` met; `test-push` not met:
  it runs `build-config`, which compiles the OpenCode config under `uv run`.*
- **FR-004**: The complete checks (`test-ci`) MUST run at a declared CI
  boundary for every change to `main`. *Current state: not met; there is no
  workflow, and `test` covers only the skill CLI tests and
  `test_rate_limit_fallback.py` among the test files.*
- **FR-005**: Each focused run MUST keep a durable log and timing record
  (Logging, Timing history). *Current state: not met. `test-skill-cli`,
  through `ai-test-focus`, keeps a pending whole-run log and JUnit report
  under the Git common directory, with no separate setup or fixture
  observations and no published history; the other recipes print to the
  terminal only and are not recorded. Owners: ai-review-ci feature000 T008
  for the focused record, then AI T002 after ai-review-ci feature000 T010.*
- **FR-006**: Timing history MUST ship with the repository (Timing history).
  *Current state: not met. The shared contract is stated below and in the
  runbook *Timing history*; the central implementation still keeps history
  out of Git until its receiving tasks land (ai-review-ci feature000 T009
  corrects its README and publication, and AI T004 publishes in each repository with `speckit.nativeGit`;
  [#84](https://github.com/dzackgarza/ai/issues/84)).*
- **FR-011**: A process outside the model MUST end each agent shell command that
  runs longer than `command_limit_seconds` in
  [command-limit.sh](../../hooks/command-limit.sh), together with every process
  that the command started. The limit applies to foreground and background commands,
  to subagents, to monitored commands, and to a command that sleeps or polls for CI or
  another process. The message to the agent MUST be a pointer to the policy
  ([Feedback loops](../../docs/feedback-loops.md)) and hold no copy of it. It MUST NOT
  give the limit, because an agent can fit a command to a number without a better check.
  Only a toolchain or dependency build that `command_limit_builds` in that file names has
  the longer `command_limit_build_seconds` limit, and only through the `long_build`
  function.
  *Current state: met for Claude Code where the `SessionStart` hook runs. No cloud
  thread has run the `command-limit` plugin yet. Not met for a command that `setsid`
  detached on a personal machine, for commands that a hook or an MCP server starts,
  or for Codex.*

## Success Criteria

- **SC-001**: Every test file runs with a single bounded public command.
- **SC-002**: No hook builds or installs.
- **SC-003**: A broken skill or script pushed to `main` fails a workflow run
  (not met while FR-004 is not met).

## Assumptions

- `ai-review-ci` is installed as a tool on the machine running the hooks.

## Timing-history completion and owner dependencies

This section makes FR-005 and FR-006 executable for the existing
[ai#84](https://github.com/dzackgarza/ai/issues/84) conflict. It is a task slice
of this one feedback-loop specification. Other unmet requirements above retain
their full scope and status; this planning change implements none of them.

The shared *Timing history* requirement in the runbook remains authoritative: every test, build step and
computation exercised by a feedback run includes setup, fixtures, construction and nested work. The shared
contract is durable repository-carried history with run, revision, environment and input context. Neither
pytest-only coverage, a Git common directory alone, nor an expiring CI artifact discharges that requirement.

- **FR-007**: The shared contract MUST identify the source revision and dirty
  input state, tool/environment versions, command or native test/step identity,
  relevant input identity, run and parent/child identities, measured duration,
  result and interruption state. A parent duration MUST NOT masquerade as
  coverage of individually exercised setup, fixtures or nested computations.
- **FR-008**: Finalized history MUST be kept in the archive on the Dropbox remote
  (`Cloud Archive/timing/OWNER/REPOSITORY`), off the disks of the hosts and out of
  Git. (Amended on 31 December 2026. Before it: ordinary tracked files under
  `records/timing/` in the consuming repository; those are in the archive too and leave the work trees.) Existing JSONL recorders and
  native test reports MUST be reused and extended. Pending live records may use
  the existing Git common directory or run workspace; they MUST enter normal
  authorized workflow publication at the recorded evidence cut. CI artifacts
  may transfer records to that publication but their expiry is not the history's
  retention policy. No recorder performs Git commits or creates a separate
  archival service. Publication-hook observations after the evidence cut remain
  durable pending records for the next publication, without rerunning tests.
  The documented reader MUST expose available local observations before publication
  together with retained published history; no rerun, manual archive or forced
  publication may be required to compare two ordinary local runs.
- **FR-009**: All central profiles and actual work kinds MUST satisfy this
  contract through their existing native tools. Recording MUST preserve native
  command status, test selection and hook/CI tier scopes; it MUST NOT introduce
  pytest into a non-pytest profile, install dependencies in a focused run, or
  turn timing into a new performance threshold.
- **FR-010**: A fresh checkout MUST carry the published timing records and enough
  context to compare two real runs, including a failed or interrupted run and
  nested setup/construction. Missing measurements MUST remain missing, rather
  than being synthesized as zero or inferred from a parent timer.

### Storage, retention, coverage and owners

This is the one shared timing rule. The runbook *Timing history* default states it in brief and links here.

- **Storage.** Finalized records are JSONL files in the archive on the Dropbox remote, under
  `Cloud Archive/timing/OWNER/REPOSITORY`, off the disks of the hosts and out of Git (amended on 31 December 2026;
  the records published before it are in the archive too, and Git history keeps the tracked copies). Before publication they wait in the existing pending stores: the Git common directory (the
  `ai-test-focus` logs and the hook record `<git-common-dir>/ai-review-ci/timing/hooks.jsonl`) or the run
  workspace (the caller's ignored worktree stores, such as `.ai-review-ci/python/pytest-history/` and
  `.ai-review-ci/sage/pytest-history/`, and a CI job's workspace). Pending stores are not history; they enter the archive at the next authorized publication.
  ai-review-ci feature000 T008 connects the focused and hook records, and T002 finalizes pending records into
  per-run files. In a repository whose workflow owns its Git checkpoints (`speckit.nativeGit`), the
  publication is the native checkpoint, which stages every finalized pending record of the clone's pending
  stores at its evidence cut, whichever run, worktree or hook produced it, with the submitted paths, whether or not
  the repository's ignore rules match them (AI T004; the
  agent lists only its own paths, and the checkpoint's own hook observations wait for the next cut; a commit step
  that makes no commit of its own publishes nothing). The
  checkpoint is the existing publication act that US4 and FR-008 require, and the workflow owns it; the decision,
  its precedents and the rejected alternatives are in [research *Native-Git publication of timing
  records*](research.md#native-git-publication-of-timing-records); in any other repository it is the existing authorized workflow publication that
  ai-review-ci feature000 T009 wires. CI artifacts only transfer records to that publication.
- **Retention.** Published records are ordinary repository history: no expiry, pruning or rewriting.
  Artifact expiry, an ignored directory or a Git common directory is not the retention policy.
- **Coverage.** Every test, build step, setup, fixture, construction and nested computation that a feedback
  run exercises, each as its own observation, in every profile (pytest, Lean/Lake, Cargo/libtest, shell and
  other native runners) through that profile's native tool.
- **Profile with no recorder.** It records nothing; no parent or synthetic timing stands in for it. Its
  current-state row states "not recorded" and names the owner that adds the recorder. The owners are
  ai-review-ci feature000 tasks: T003 Python, bun-python and Sage pytest; T004 Bun and Playwright; T005 the
  Rust profile's focused, full-suite and CI work (after Cargo001 T005, whose producer it consumes); T006 Lean;
  T007 docs-and-configs, qc-tooling and shared preparation/build paths; T008 hook and focused records; T012
  the prepared native-libtest focused route, with Cargo001 T001–T004; T010 the complete matrix of every
  remaining profile. In this repository, AI T002 integrates the `justfile`, `scripts/` and `opencode/`
  recipes after QC T010. A focused recipe that runs through `ai-test-focus` is recorded by QC T008 and
  published through AI T004, this repository's native checkpoint, before AI T002; the [feature024](../024-evaluator-workspace-boundary/tasks.md)
  demonstration recipe (its T003) runs that way, so its T004 and T006 qualify real records before AI T002.
- **Restricted implementer view.** The implementer and evaluator views of this history are owned by
  [feature024 T002](../024-evaluator-workspace-boundary/tasks.md): two views of this one history, with no
  second history and no removed evidence. This rule does not decide either view.
- **Implementers.** ai-review-ci [feature000][qc-tasks] T001–T012 build the shared recorder, reader and
  publication against this rule (table below); in a repository with `speckit.nativeGit` the publication is
  AI T004, and QC T009 hands that tuple to the core adopters. Its README text "Keep timing history out of Git" (ai-review-ci
  `f26b379`, README *Pytest timing history*) is the pre-contract implementation state, which QC T009 replaces.

Terms: a *pending* record is an observation not yet published; the *evidence cut* is the finite set of
finalized records that one authorized publication carries; a later observation, including one made by that
publication's own hooks, stays pending for the next cut. *Unfinished* is an operation with no observed terminal;
it has no duration.

Rationale and prior art: established timing histories keep plain result files with machine and environment
context beside the code and compare two revisions with a reader, with no service. [asv](https://asv.readthedocs.io/en/stable/using.html)
stores results "as JSON files in the directory `results/$MACHINE`" and compares two revisions with
`asv compare`; [pytest-benchmark](https://pytest-benchmark.readthedocs.io/en/latest/usage.html) saves runs as
`STORAGE-PATH/counter_NAME.json` under the default `file://./.benchmarks` and compares them with
`--benchmark-compare`. Neither tool commits its files: asv leaves storage to the user, and pytest-benchmark's
usage documentation is silent on version control (so keeping the files is, by inference, the user's own commit);
here the existing authorized publication commits them, because recorders never commit (FR-008).

### Actual measurement boundary

The complete shared QC T011 adapter MUST observe each actual descendant command of the selected prepared
workload through the existing command and reader owners. Each existing focused or CI caller MUST retain its own
arguments, working directory, stdin/output, descriptor policy, process relationships, wait result and
cancellation policy. Do not impose focused process bounds, status normalization or cleanup on CI. An original
initial-launch failure MUST retain its standard OSError class, errno and original filename under that caller's existing handling,
distinct from observer failure and a genuine target exit. Native caller return MUST retain its original bound and cleanup
without waiting for legitimately surviving descendants. The same run-owned reader keeps their capture pending
through the actual later terminal and capture completion; a live unmatched start alone is not an interrupted
capture. The shared owner qualifies this public contract in its [independently accepted design][process-source] and [accepted
specification][process-spec]; no second reader or process owner is added.

Each interval MUST state its actual observed start/end meanings and clock basis. Delivery delay MUST NOT change
source observations. Preserve causal associations, repeated invocations, successful/failed exec distinctions and
native exit/signal results. Record the observer/tool version as comparison context. Process lifetimes and
syscall intervals retain their actual meanings; neither supplies an absent test, fixture, build-step or
computation-body observation.

Associate each selected child's actual relevant arguments, directory and input identity with that same
invocation; root context cannot replace child-specific changes. Declared relevant environment inputs MUST retain
their actual child's selected-input presence and value fingerprints, distinguishing unset from empty. Retain
source/dirty state and toolchain identity; loss or truncation is incomplete context. Raw selected and unselected environment values
captured by observation MUST NOT enter persistent history, evidence attachments or diagnostics, including
parse-failure paths.

Native in-process boundaries MUST measure setup, acquisition, fixtures, test bodies, jobs, construction and
nested public computations. Missing starts or terminals, unrecognised relevant observations, truncation,
observer interruption or failed delivery MUST retain the native command result and delivered evidence while
rejecting complete-history acceptance. No end, duration or success is invented. Qualification uses the actual
prepared platform and workloads. Focused checks and hooks install nothing and add no kernel, privilege or timing
threshold.

[process-source]: https://github.com/dzackgarza/ai-review-ci/blob/942737a01b85a7fb92adcc47d34b2aa3534965c2/specs/000-feedback-loop/research.md#t011-shared-process-observation-before-native-bootstrap
[process-spec]: https://github.com/dzackgarza/ai-review-ci/blob/64de95a002f6703efccd551028d6e661c811ae52/specs/000-feedback-loop/spec.md

### Priority and separate implementers

These receiving tasks complete independent feedback engineering alongside core development; their cross-repository order
is the [checked dependency graph](timing-dependencies.dot). The existing [#16](https://github.com/dzackgarza/cas-dsl/issues/16)
feedback obligation is front-loaded with the first real slice. The shared contract (AI T001), AI T004 (the
publication of a repository with `speckit.nativeGit`) and QC T009 provide the complete recorder/publication
mechanism for the actual Lean/Lake and Python/Sage/libgap paths, and each core adopter (contract001 T036,
leaves089 T001, formal010 T014 and CAS160) records through it from its first core feedback invocation. Contract001
T003 and leaves000 T001 retain their later full harness/adapter acceptance. The first-run coverage includes all
exercised preparation, builds, fixtures, construction, returned-map continuations and nested service/engine work.
The existing out-of-Git hook timer is not this capability. QC T010 retains the complete all-profile matrix; AI
T002–T003 and the full downstream integrations remain due.

| Owner | Receiving tasks | Consumed result |
| --- | --- | --- |
| `ai`, this feature | T001 | Complete shared history contract and exact existing owner boundary |
| `ai`, this feature | T004 | Native checkpoint publication of finalized records in every repository with `speckit.nativeGit` |
| `ai-review-ci`, [feature000][qc-tasks] | T009 | Complete shared publication and current-core profile capability for the first core feedback |
| `ai-review-ci`, [feature000][qc-tasks] | Complete T011 | Native descendant lifecycle and input identity for the Lean001 and Cargo001 producers |
| `ai-review-ci` and `cargo`, [feature000][qc-tasks] T012 plus Cargo001 T001–T004 | One complete cross-owner qualification, with separate implementers | Install required live ingress, native hooks and producer sources before first affected invocation; complete every task only after its full acceptance and the complete joint native matrix |
| `ai-review-ci`, [feature000][qc-tasks] | All T001–T012 | Every remaining native profile and complete original caller matrix |
| `ai`, this feature | T002–T003 | This repository's own recipe integration, coherent guidance and verified shared handoff |
| `lean-cas-dsl-leaves`, [feature000 T003][leaves-tasks] | Separate leaf implementer | Apply the published shared implementation to its original feedback timing requirement |
| `lean-cas-dsl-leaf-contracts`, [feature001 T035][contract-tasks] | Separate contract implementer | Reuse the published shared recorder and durable history after its existing T003 harness; raw local captures alone do not satisfy publication |
| `cas-dsl`, [feature001 T056][cas-tasks] | Separate CAS implementer | Complete downstream feedback/CI integration |

The initial native Lean archive MUST use the [corrected Linux construction and publication route](https://github.com/dzackgarza/lean4/blob/8f7f807f30abea7b536b277f4cf32fd6b0a5ba87/specs/001-native-build-observations/research.md#initial-linux-archive-construction-and-publication): the complete producer prepares each ON root's actual native dependencies; T005 retains full FR009 acceptance and T006 qualifies the exact final stage2. T007 installs/archives that qualified output, verifies its exact remote source tag and downloaded asset bytes, and passes fresh-client compiler/Mathlib/library/CLI checks. Preserve the complete native suite and no-replacement release identities; a repository-wide immutable-release setting, later Cargo or unqualified other-platform work is not a prerequisite.

The later Rust path uses the same `ai-test-focus` owner under the [prepared native-libtest contract][prepared-libtest]. Public execution accepts `--runner libtest --file <repo-local.rs> --case <literal-native-name> --prepared-executable <absolute-binary> --prepared-executable-sha256 <expected-digest>`. The file supplies provenance; native exact selection uses the literal full case name. Verify the prepared executable digest and retain the existing focused lock, native output/result and bound without preparing a harness or producer. Acceptance requires exactly one matching nonignored native dispatch/terminal plus a complete consistent suite/process result; missing, malformed, empty, multiple, ignored-only or wrong-case reports fail. Preserve native expected-panic classification.

The mutually exclusive report-only mode uses the same runner/file/case arguments with `--check-libtest-report <captured-native-report> --native-status <actual-status>`; it rejects execution-only inputs and performs no preparation, launch or history ingestion. Existing private Rust/CI owners retain their own execution policy and register the same live native source before invocation, then use this pure check for designated single-case acceptance. Public execution also attaches before invocation. Complete QC T012 includes actual native case execution time separately from suite duration/dispatch and real owned setup/nested observations through the same T002 reader from its first exercise. Dispatch is not body entry; missing terminals have no invented duration, and validation cannot backfill missing measurements. A real latched fixture exposes dispatch and completed setup/nested observations before terminal; native case duration is checked afterward, with native outcomes distinct from recording failure. T012 and Cargo001 T001–T004 form one complete cross-owner qualification unit with separate implementers. The required shared live ingress, Cargo test-support hooks and native producer sources are installed before their first affected invocation, including C01; no constituent task is complete before its full acceptance and the whole joint matrix pass. Preserve the centrally source-qualified complete valid native feature/CI coverage, without caller opt-out or failure fallback. Cargo T005 release supplies QC T005.

The coordinator dispatches a separate implementer in each owner repository; an ai task does not authorize QC or leaf implementation.
Each core adopter's receiving task MUST list, in its own `prerequisites`, a local routing task for AI T004 and, outside
ai-review-ci, one for the QC T009 tuple, so that the receiving task is not ready before its first core feedback
invocation can record and publish. A routing task names its provider's owning issue URL
([ai#84](https://github.com/dzackgarza/ai/issues/84), [ai-review-ci#573](https://github.com/dzackgarza/ai-review-ci/issues/573))
in its unit heading or description, is listed by its bare local ID, and is accepted on the provider's delivered result
on its owner's main; ai-review-ci T014 in QC T009's prerequisites is the finished example. AI T006 requests the
amendment by a comment on each receiving feature's owning issue (lean-cas-dsl-leaves#11 and #10, lean-categories#264,
lean-cas-dsl-leaf-contracts#1, cas-dsl#2), naming the receiving task list's sentence that keeps cross-repository
prerequisites in prose, which the amendment changes for these two providers (any other prerequisite kept in prose stays
with that owner's own planning), and hands the five comment locations to the coordinator, which dispatches each
owner's planner; that planner lands the amendment through that owner's planning route, and the ai implementer edits no
other repository's task list. AI T006 is accepted on those
owner revisions.
T003 independently qualifies and publishes the complete AI/QC interface and history tuple, then hands it to the receiving implementers.
Leaves000 T003 and Contract001 T035 complete their actual integrations using that published tuple; CAS T056 consumes both completed results.
The entire timing slice requires those real implementations and evidence; neither a link nor T003 alone closes it or unrelated FR-001–FR-004.

[cas-tasks]: https://github.com/dzackgarza/cas-dsl/blob/79cb604f48e51bfaa63f9d0f5bfda7f3d347e395/specs/001-categorical-research-language/tasks.md
[prepared-libtest]: https://github.com/dzackgarza/ai-review-ci/blob/64de95a002f6703efccd551028d6e661c811ae52/specs/002-qc-contract/spec.md#planned-prepared-libtest-interface-after-the-core-gate
[qc-tasks]: https://github.com/dzackgarza/ai-review-ci/blob/55445ebcafa7b810de454460566b86a4a53d59df/specs/000-feedback-loop/tasks.md
[leaves-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaves/blob/main/specs/000-feedback-loop/tasks.md

### User Story 4 — Compare the complete feedback history (Priority: P1 for each actual run)

A contributor uses an existing focused recipe from the current-state table, then repeats it after changing the
source. The native runner keeps its ordinary output, selection and result; recording observes that execution
without another test run or an additional archive action. This story retains the original shared requirement
under the actual receiving prerequisites above.

**Reader and visible states**: keep the existing positional invocation
`uv run "$HOME/ai-review-ci/tool-artifacts/scripts/pytest_history.py" records/timing/ [SUBSTRING ...]`.
The same reader MUST include the caller's available local live/pending observations
and retained published history before the next publication, including before the
publication directory has been populated. Keep actual run/event identities across
both stores and publication cuts without duplicate observations. Group by the
selected test/operation identifier and show runs oldest first, retaining source,
input/environment fingerprints, outcomes and actual measured durations.
An operation without an observed terminal is `unfinished`, with no invented
duration. A legitimately continuing capture is pending; a completed capture and
an actually interrupted capture remain distinct. Missing finish alone MUST NOT
mark a current live capture interrupted. Missing history, an unmatched filter or
malformed history remains a diagnostic. These requirements extend the
[actual existing reader][reader-source], not a separate reader or history store.

**Acceptance scenarios**:

1. Run the existing focused command twice on different source/input revisions
   before the next authorized publication. Invoke the documented reader and verify
   both actual local runs and retained published history are visible, without
   another execution, manual archival action or forced publication. Distinguish
   operations, context, native results and measured durations.
2. Setup, fixtures, builds, construction and nested computations retain their
   own actual observations. A parent interval never supplies a missing child
   duration. The native command's failure and the recording's completeness remain
   distinct, including interruption or an incomplete observation stream.
3. At the existing authorized publication boundary, finalized records enter
   `records/timing/` at the finite evidence cut. Later publication-hook records
   remain durably pending for the next cut; publication does not rerun the work.
4. A fresh checkout reads the same published history without an expired artifact
   or ignored local directory. Concurrent runs retain separate files and identities.
5. Through both actual focused and CI entrypoints, retain their respective native
   results, bounds and cleanup. A legitimately surviving descendant leaves visible
   pending capture without delaying caller return; its later real terminal updates
   the same run. Independently interrupted capture remains explicitly interrupted.
6. With identical child arguments/directory, independently vary a selected child's
   relevant environment input, including unset versus empty. Verify its correct
   presence/value fingerprint and absence of raw selected or unselected values captured by observation
   from persistent history, evidence attachments and diagnostics, including a
   deliberately exercised parse failure.

**Record lifecycle and rationale**: the run owns its observed events and context;
actual starts and terminals distinguish completed work from unfinished work.
Finalized observations move from the existing pending store into ordinary
repository history through the existing workflow. Historical records retain only
what was actually observed. Reuse of native reporting and the existing reader
preserves the developer's normal command sequence; artifact-only retention fails
FR-006, while another recorder or archival service adds an unnecessary owner.
This decision follows the [pinned existing producer/reader][reader-source] and
[GitHub's documented artifact retention][artifact-retention], with the source
comparison retained in [research.md](research.md).

[reader-source]: https://github.com/dzackgarza/ai-review-ci/blob/c93e0e6714d40037ee617af5a91a52df4f510927/tool-artifacts/scripts/pytest_history.py
[artifact-retention]: https://docs.github.com/en/organizations/managing-organization-settings/configuring-the-retention-period-for-github-actions-artifacts-and-logs-in-your-organization

[contract-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts/blob/main/specs/001-released-contract-v2/tasks.md
