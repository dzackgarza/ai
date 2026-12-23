# Design basis: shared feedback timing history

## Existing authority and observed conflict

At ai revision `4b9bf5d0af3ca6d77222e02da764310af11bd40a`,
`spec-kit/workflows/README.md` *Constitution defaults → Timing history* requires
recording every test, build step and computation exercised by the feedback loop,
including setup, fixtures, construction and nested work. Records must be durable,
ship with the repository and carry run, revision, environment and input context.
Feature000 FR-005/FR-006 records that the current implementation is incomplete.
The observed cross-owner conflict is [ai#84][issue].

At ai-review-ci revision `c93e0e6714d40037ee617af5a91a52df4f510927`, README
*Pytest timing history* says to keep history out of Git, use ignored local
directories and request 90-day CI artifact retention. Its coverage is Python,
bun-python and Sage pytest paths. Feature000 FR-004/FR-005 records missing
revision context and the storage conflict. Neither baseline states that the
full shared requirement is met. These are source findings; this planning change
does not claim recorder tests or a corrected implementation have run.

## Existing owners and selected design

The implementation already exists at the shared QC owner:
`tool-artifacts/pytest_plugins/qc_test_history.py` records session/start/test/
finish JSONL; `tool-artifacts/scripts/pytest_history.py` compares files in its
supplied directory. Its current missing-finish heuristic does not distinguish a
still-live capture from interruption; the shared extension must do so. `scripts/hook-timing.py` and
`scripts/test-focus.py` keep hook/focused records. `justfiles/*.just`,
`scripts/ci-triage.py`, `_qc.yml` and `_acceptance.yml` own actual execution and
CI delivery. Extend those sources and native runner reports/events, rather than
creating a new recorder in each consuming repository.

The selected durable destination is tracked `records/timing/` in the caller
repository. Reuse run-owned JSONL files and existing pending stores; ordinary
authorized workflow publication carries finalized records at a declared evidence
cut. Existing CI artifacts can transfer records into that publication, but their
expiry cannot define the retained history. The recorder does not commit or push.
Publication does not rerun measurements; its later hook observations remain
durable pending history for the next publication. This finite cut avoids a
recursive publication obligation while retaining every observed run. Before the
next publication, the same positional reader must also expose that caller's
available live/pending observations alongside retained published history, using
their existing run/event identities without duplication across the publication
cut. Two ordinary local runs on different source/input revisions must be comparable
immediately, without re-execution, manual archival or forced publication. A live
capture remains pending, completed capture is complete, and interruption requires
actual interruption evidence; absent finish alone cannot decide it. The existing
reader at c93e0e67 only scans HISTORY_DIR/*.jsonl, so this is explicit QC T002
reader work and T009/T010 acceptance, not an already delivered capability.

Each actual operation has its measured result and run/child identity, exact
source and dirty input identity, environment/tool versions and input context.
Native reports and event boundaries cover constituent work, not just the outer
recipe. Missing data is diagnosed, never manufactured from a parent duration.
Existing incomplete historical records retain their original evidence and are
not retroactively promoted to complete measurements.

Weakening the default to pytest-only or expiring artifacts would fail the
existing authority. Adding a database, archive service or replacement test runner
would duplicate existing mechanisms. Neither is part of this plan. No new
latency threshold, consumer silencing switch or install in focused/hook tiers
is introduced.

## Native reporting precedents

The official [pytest hook API](https://docs.pytest.org/en/stable/reference/reference.html) exposes the setup, call and teardown reports; its fixture hooks expose fixture boundaries. The existing QC plugin uses that runner-owned reporting surface. [Bun's reporters](https://bun.sh/docs/test/reporters) expose native JUnit results and test start/end events, with documented limits; the shared profile must retain actual reported context and add required observations at the existing execution boundary. Neither source justifies inventing unobserved child durations. [GitHub's artifact retention policy](https://docs.github.com/en/organizations/managing-organization-settings/configuring-the-retention-period-for-github-actions-artifacts-and-logs-in-your-organization) confirms that hosted artifacts expire. They can transfer records, while the owner's explicit repository-carried history requirement determines durable publication. These primary interfaces were inspected on 2026-12-12; the future implementer must bind each caller's actual pinned version.

## Native-Git publication of timing records

Decision (run 6c605cca *Product design*, design review 3 accepted): in a repository whose workflow owns its Git
checkpoints (`speckit.nativeGit`), the native checkpoint commit carries every finalized pending record in the
clone's pending stores at its evidence cut, whichever run, worktree or hook produced it, beside the submitted paths
and `tasks.md`. The agent lists only its own paths; observations made by that commit's own hooks stay pending for
the next checkpoint; a trivial commit (`SPECKIT_TRIVIAL=1`) is not a checkpoint and carries none. If finalization
fails, the commit step fails, the pending records stay in place, and `speckit-flow resume` retries the step. AI
T004 implements this in `git-stage.py` and amends the runbook *Native Git checkpoints* rule that the commit holds
exactly the listed files and `tasks.md`.

Mechanism (run 492d2e1b *Product design*, design review 1 accepted): the native commit step runs the installed
released CLI `ai-review-ci timing-publish <repository root>` (ai-review-ci `timing.publish`, which moves each finalized
run of the cut into `records/timing/` and stages nothing) immediately before it builds the commit, then adds to the submitted paths
every record file under `records/timing/` that `HEAD` does not track: each `*.jsonl` file there, excluding QC's
dot-prefixed temporary names. It stages them with `git add -f`, because ignore rules must not drop history: ai's own
`.gitignore` ignores `*.jsonl` (spec review 1 H1), and in Git an ignored file is neither listed as untracked nor added
by a plain `git add`. A forced add needs no exception in each enrolled repository's ignore rules, and a tracked file
is no longer subject to them. semantic-release/git does the same for its release commit:
[`git add --force`](https://github.com/semantic-release/git/blob/02bb3f2af7dfa87448c29a79489781c067141d24/lib/git.js#L29),
and its README (line 114) states that a file matching `assets` "will be included even if it also has a match in
`.gitignore`". It never stages a deletion or an edit of a published record. Adding every new path, not only the files this call wrote, recovers files that an
earlier failed attempt (a partial finalization failure or a failed commit gate) already moved out of the pending
stores. This holds for every commit operation of the native step: task units, scoped checkpoints, split commit paths
and the index fallback. A commit step that makes no commit of its own (a scoped checkpoint with no listing and no
message, or an index fallback with nothing staged) publishes nothing, so no commit ever holds only records; those
records wait for the next commit. Pushes and other steps publish nothing. Record files staged by a commit step that then fails stay staged, as the
submitted paths do, and `speckit-flow resume` commits them. A missing `ai-review-ci` fails the step; no
fallback skips publication. Paths under `records/timing/` are never undeclared and never refused by unit ownership.
Measured: one call on an empty store takes 0.3–0.5 s.

Grounds: US4 requires publication "without another test run or an additional archive action"; FR-008 enters
records into normal authorized publication at the recorded evidence cut with no recorder commit; the runbook says
"The workflow, not the worker, owns the commit and push"; AGENTS.global.md puts commits and pushes behind the
workflow and its hooks. The checkpoint is therefore the existing publication act, and nobody performs a separate
"publish timing" task.

Precedent: timing tools write ordinary files and whoever owns the commit includes them.
[pytest-split](https://github.com/jerry-git/pytest-split/blob/19abca7cc357247632cf033e0f38314339a63fb3/README.md)
(lines 36–52) writes `.test_durations`, which the user commits;
[pytest-benchmark](https://github.com/ionelmc/pytest-benchmark/blob/97c52d8e0de0ac4f307e35716f723bf0376d63d2/docs/usage.rst)
(lines 123–167) autosaves per-run JSON under its storage path and is silent on version control, which is left to
the user (inferred from that silence);
[asv](https://github.com/airspeed-velocity/asv/blob/1f9db13755820bf3d7b7fbfc0f76f7fe0af4aa68/docs/source/using.rst)
(lines 317–330, 354–382) keeps per-machine JSON results that the user stores and publishes by an explicit act.
Where a workflow owns the commit, it includes generated files by pattern:
[semantic-release/git `assets`](https://github.com/semantic-release/git/blob/02bb3f2af7dfa87448c29a79489781c067141d24/README.md)
("Files to include in the release commit"). No hook adds files to a commit: the native step refuses a file that a
commit hook adds, as the pre-commit convention does.

Rejected: the agent listing record files in `commit-paths.txt` (an added error-prone step in every unit of every
enrolled repository, and a forgotten listing leaves history pending against FR-006); a separate records commit after each checkpoint (doubled commits and gate runs with no
need); a commit hook that adds records (refused by the native step); Git notes or a separate branch (contradicts
FR-006/FR-008, tracked files under `records/timing/`).

## Priority and complete owner result

Independent feedback engineering is front-loaded with the first real slice under
[cas-dsl #16](https://github.com/dzackgarza/cas-dsl/issues/16). The pinned global
runbook requires constituent timing with run/revision/environment/input context
from day one and durable repository-carried history. At
[QC6bd914e6](https://github.com/dzackgarza/ai-review-ci/blob/6bd914e6a2c7f584deeeb0be93c8eadd45a1c755/scripts/hook-timing.py),
the existing hook record has no revision field and stays in the common Git directory;
README177–250 documents untracked hook/pytest stores and expiring artifact transfer.
This is not an existing complete publication route.

AI T001 publishes the complete contract. Separate QC T009 supplies the shared
recorder/publication interface with full acceptance for the selected Lean/Lake,
Python/Sage and GAP/libgap paths after T001/T002/T003/T006/T008 and AI T004, the
native checkpoint publication of a repository with `speckit.nativeGit`. Actual core consumers
require that exact release before their first feedback invocation, including
preparation, build, fixture construction, primitive/map continuations and nested
service work. Producer acceptance uses existing independent native fixture callers,
so it has no dependency on a future CAS/contract/leaf implementation.

The missing Lean/Lake event interface has a real separate owner:
[dzackgarza/lean4 feature001 T001–T011][native-tasks], on the maintained
cas-native-build-observations fork branch. QC T002 publishes the complete common
command/native-event/context/reader/publication interface. Complete QC T011 then
publishes actual descendant observations before native T001's supported Make/CMake bootstrap. Native T007 publishes the tested fork archive
and source/interface revision before QC T006 integrates it. The initial core
uses the qualified4.37 tuple; complete native T009/T010 supply the later notebook pins and full T008 aggregate,
never prerequisites of that first release.
The native producer extends Lake's existing execution/monitor boundaries and
preserves its scheduler/cache. Its source-owned contract retains both ordered producer
families through pure joins and renewal, with identities allocated before IO execution
or submission and starts emitted only at actual body entry. The bootstrap uses the
released QC T002 owned-root/native-semantic lifecycle and complete QC T011
asynchronous native descendant observations at actual configure/compiler/linker/
custom/nested-Make boundaries. Only T002's owned invocation start is durably
acknowledged before execution; missing/lost child events prevent complete history. Completion-only CMake snippets and unchecked
callback cleanup are excluded from required records; native source controls cover
interruption, failed recording/publication and preserved compiler/jobserver outcomes. Its qualification explicitly tests the supported
separate-Lake/original-Lean profile and actual Mathlib imports; compatibility or
reuse is not inferred from a matching version string. The source-owned plan fixes
bootstrap, exact events, controls and delivery without depending on an upstream
merge. The shared graph now includes that producer chain.

The native bootstrap explicitly prepares the pinned leantar, mimalloc and
cadical dependencies through that same QC interface and the existing native
configuration inputs, covering cold, failed/interrupted and already-prepared
paths. Its native CTest and direct focused tests/fixtures have individual lifecycle
records, including arbitrary Bash/Python entries; an enclosing build/configure or
CTest interval cannot replace them. Actual compiler/cache/shell/leanmake settings
and distributed LEANC_CC remain unchanged; no compiler observation view is used.
Complete T011 also distinguishes perf pre-target failure from actual target execution.
The fork archive is
qualified outside the producing checkout without private recorder paths and
without changing native compiler/linker flags. These concrete source-owner
requirements add no new runner, scheduler or timing target; the existing complete
T011 engineering task is now a source-bootstrap prerequisite.

The proposed receiving task texts place this prerequisite at their earliest
actual implementation checks, before the later cross-owner feedback
demonstration. These task-stage documents must be published at their owners
before implementation dispatch; they do not claim that the recorder or consumer
already exists. The rows identify each earliest local adoption and its subsequent consumers:

| Receiving task | Required task-entry obligation |
| --- | --- |
| [lean-categories feature010 T014][formal-tasks] | Consume QC T009 and complete local recording/reader/publication adoption at the existing real Lean caller before its own first preparation/build/check; mathematical T001 has no recording prerequisite (lean-categories 849c451, CAS core prerequisite rule); its checks made after T014 lands record through it. T015 separately produces the early resident capability. Completed CAS T180 independently fixes and qualifies the C11 source after T168/T009; T179 then supplies the initialized current operation; the later T013 qualification consumes it before final CAS T171. |
| [cas-dsl feature001 T160][cas-tasks] | Own the first native Lean test-file delegation and local recorder/context/reader/publication adoption before its initial preparation/build/check. Establish the compatible Lean/Mathlib tuple and exercise actual public finite interfaces. T171 retains the complete current-consumer demonstration. |
| [lean-cas-dsl-leaf-contracts feature001 T036][contract-tasks] | A separately allocated contract implementer adopts published AI T001/QC T009 using the already compatible T022 baseline. Run its own first setup/build/check through the released outer-command interface; integrate the actual existing harness, hooks, CI, reader and finite-cut durable publication before T001/T002 and core002 T001/T007. |
| [lean-cas-dsl-leaf-contracts feature001 T001/T002][contract-tasks] | Source recovery/reconciliation consumes the actual T036 local adoption, not only an external tuple. Preserve each original task's full evidence and acceptance; the finite prerequisite does not complete unrelated full-domain work. |
| [lean-cas-dsl-leaf-contracts feature002 T001/T007][contract-core-tasks] | Checked core signatures, exports, admission and binding checks use the actual T036 integration from their first preparation/build/check. They do not wait for the later full feature001 T003 binding harness. |
| [lean-cas-dsl-leaves feature089 T001][leaf-core-tasks] | Adopt the released QC T009 ingress at the actual prepared test/native-call boundary through existing ai-test-focus before its first setup/check or finite port invocation. The full feature000 T001 adapter consumes the resulting first compatible port candidate. |
| [lean-cas-dsl-leaf-contracts feature001 T003][contract-tasks] | After core002 T007, reuse T036's actual integration for the complete Lean/Python binding harness and full required tier-one checks. T035 retains the later complete-profile publication acceptance. |
| [lean-cas-dsl-leaves feature000 T001][leaf-feedback-tasks] | Consume the first feature089 T001 port and complete the backend-file/exact-case/manifest-launch adapter, preserving shared context and publication across Python/Sage/libgap preparation, fixtures, primitive/maps and nested-engine work. |

The later Rust producer has its own receiving owner,
[dzackgarza/cargo feature001 T001–T005][cargo-tasks]. It extends existing native
unit completion and checked event delivery; QC consumes the exact published
release and keeps native libtest/rustdoc. The producer's first task requires
published QC T002/T011 after **cas-dsl T172**. Complete QC T012 and Cargo T001–T004 form one cross-owner qualification unit with separate implementers; required live ingress, native test-support hooks and producer sources precede their first affected invocation, and all original task acceptance plus the full joint native matrix precede completion. The T005 release then supplies QC T005. Rust
therefore cannot block the demonstration of transport. This is a later
full-profile obligation, not a selected-core prerequisite.

Unselected Bun/Rust/docs-only adapters do not block this core-ready publication.
QC T010 retains every current profile/work-kind obligation. AI T002–T003 consume,
fully qualify and publish its complete tuple before the separate leaves000 T003 and contract [feature001 T035][contract-tasks] integrations.
The latter also consumes its complete T003 harness after T036's first adoption, under its sole feedback spec.
The contract keeps raw captures separate from normalized durable history. CAS T056
consumes both completed integrations; their results are not a prerequisite of AI T003. Exact edges are in
[timing-dependencies.dot](timing-dependencies.dot); neither documentation nor an
issue link completes implementation.

[issue]: https://github.com/dzackgarza/ai/issues/84

[contract-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts/blob/main/specs/001-released-contract-v2/tasks.md
[formal-tasks]: https://github.com/dzackgarza/lean-categories/blob/849c45170331c6b10e51c5e58a447dede08eacbb/specs/010-public-api-functorial-transport/tasks.md
[cas-tasks]: https://github.com/dzackgarza/cas-dsl/blob/79cb604f48e51bfaa63f9d0f5bfda7f3d347e395/specs/001-categorical-research-language/tasks.md
[leaf-feedback-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaves/blob/main/specs/000-feedback-loop/tasks.md

[contract-core-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts/blob/main/specs/002-core-functorial-transport/tasks.md
[leaf-core-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaves/blob/main/specs/089-core-transport-witnesses/tasks.md

[native-tasks]: https://github.com/dzackgarza/lean4/blob/68814bad22bbed9eaec1c31e5ca05108cb398334/specs/001-native-build-observations/tasks.md

[cargo-tasks]: https://github.com/dzackgarza/cargo/blob/a52a3b360ad3a2040b283a7e2d9428da1fc6f86c/specs/001-native-build-observations/tasks.md

## Native process adapter ownership before the selected source bootstrap

The existing ai-review-ci feature000 T011 is one complete receiving task after published QC T002 and before native Lean001 source bootstrap. Its independently accepted [current QC design](https://github.com/dzackgarza/ai-review-ci/blob/942737a01b85a7fb92adcc47d34b2aa3534965c2/specs/000-feedback-loop/research.md#t011-shared-process-observation-before-native-bootstrap) and independently accepted [current QC specification](https://github.com/dzackgarza/ai-review-ci/blob/64de95a002f6703efccd551028d6e661c811ae52/specs/000-feedback-loop/spec.md) own the supported tool, preparation and bounded normalization. Focused and CI execution remain distinct existing owners with their own arguments, I/O/descriptor policy, process relationship, native result, bounds and cleanup. Initial OSError class/errno/filename, observer failure and real target exit remain distinct. Common observation must not delay native caller return while legitimate descendants survive: the same run-owned reader retains pending capture until actual later terminal/capture completion. Native in-process hooks retain constituent observations; source clocks are independent of reading delay. Selected actual-child environment inputs retain presence/value fingerprints, including unset versus empty; raw selected or unselected environment values captured by observation never enter persistent records, attachments or diagnostics, including parse failures. The source probes establish mechanism facts; complete implementation and native acceptance remain due.

This correction follows the actual third independent product-design report. The earlier proposed platform and exhaustive execution-forensics requirements lacked support from the actual workload and available tuple. The corrected shared boundary retains every required test/build/preparation/fixture/construction/nested measurement, relevant source/input/environment context, causal association, native outcome and durable comparison. Exact tool options and execution mechanics remain at their QC owner. AI consumes the released public interface and does not create a second observer, runner, scheduler or store.


Every Lake entry, including workspace-free TOML lake env and focused wrappers, performs in-process setup before child execution. Native Lean T001 therefore establishes only the supported non-Lake OFF bootstrap; T002–T005 are one complete assignable producer unit, followed by T006 qualification and T007 release. The global graph groups that complete interface availability; source-owner task files retain every implementation responsibility and full acceptance. Contract a71866eb439638e108a02d0ef9099f726b28a775 supplies the actual T036 first-use adoption and its subsequent consumer edges.

The actual [leaf task source at 695056702e44d69f71f2837865335418d249063d](https://github.com/dzackgarza/lean-cas-dsl-leaves/blob/695056702e44d69f71f2837865335418d249063d/specs/089-core-transport-witnesses/tasks.md) assigns first-use recording adoption to089 T001 before its own primitive invocation. Its [feature000 T001](https://github.com/dzackgarza/lean-cas-dsl-leaves/blob/695056702e44d69f71f2837865335418d249063d/specs/000-feedback-loop/tasks.md) retains the complete local adapter and qualification after the first compatible port. These are task-bearing planning sources, not implemented timing capabilities.

The independently accepted [current QC design](https://github.com/dzackgarza/ai-review-ci/blob/942737a01b85a7fb92adcc47d34b2aa3534965c2/specs/000-feedback-loop/research.md), independently accepted [affected specification](https://github.com/dzackgarza/ai-review-ci/blob/64de95a002f6703efccd551028d6e661c811ae52/specs/000-feedback-loop/spec.md) and [twelve receiving tasks at 55445ebc](https://github.com/dzackgarza/ai-review-ci/blob/55445ebcafa7b810de454460566b86a4a53d59df/specs/000-feedback-loop/tasks.md) retain the complete base, observer, selected-core and remaining-profile obligations, including the complete joint T012/Cargo qualification and first-use case/fixture/nested history. Native review e51af09e accepted the current design, and review934797af accepted the affected specification64de95a0; the actual task-bearing commit55445ebc is a distinct later native-stage artifact. QC FR005 imports this complete shared history contract; T002's reader and T009/T010's full acceptance expose available local observations before publication as well as retained published history. Actual task documents are not implementation or final-plan acceptance. The [Cargo tasks](https://github.com/dzackgarza/cargo/blob/a52a3b360ad3a2040b283a7e2d9428da1fc6f86c/specs/001-native-build-observations/tasks.md) preserve the [accepted Cargo specification](https://github.com/dzackgarza/cargo/blob/61c4b849a81621dba64e7f18fa848376e984efdf/specs/001-native-build-observations/spec.md) and couple their complete T001–T004 qualification with QC T012, with required shared live ingress and native hooks before each first affected invocation. These unchecked task sources do not claim running native producers.

The [corrected initial Linux publication route](https://github.com/dzackgarza/lean4/blob/8f7f807f30abea7b536b277f4cf32fd6b0a5ba87/specs/001-native-build-observations/research.md#initial-linux-archive-construction-and-publication) consumes the exact ON stage2 qualified by complete native T006 through the recorded OFF-to-ON chain, including each ON root's actual native mimalloc layout. T011 completes the maintained cas-native-build-* tag-policy source after T001 and before the complete T002–T005 producer; T005 retains all FR009 acceptance through that completed source, before T006 qualifies the final source. T007 then uses the existing CMake install rules and tar/zstd format, verifies the exact published source tag and downloaded asset bytes, and retains their no-replacement identities. A repository-wide immutable-release setting is not required. The stock fork-tag matrix does not construct this first-core artifact. Complete native-suite and fresh-client compiler/Mathlib/library/CLI qualification remain mandatory; source-only publication or version-text equality cannot substitute for them. These are planned source-owned acceptance obligations, not an implemented producer.


The native Lean [specification at 0be4607d](https://github.com/dzackgarza/lean4/blob/0be4607d3d9d45ada9e44025bd55ad6207fc09d2/specs/001-native-build-observations/spec.md) follows its accepted 8f7f807f design. Its [eleven receiving tasks at68814bad](https://github.com/dzackgarza/lean4/blob/68814bad22bbed9eaec1c31e5ca05108cb398334/specs/001-native-build-observations/tasks.md) are actual planning source. T001→T011 precedes coupled T002–T005, then T006→T007. After T007 and CAS T172, complete T009 qualifies/releases4.32 before complete T010 qualifies/releases4.36; both feed retained full T008. T009 supplies Notebook001 T003; T010 supplies Notebook001 T004 before its T012/T014. Each complete historical qualification retains the full N01–N13, stage2 suite and fresh-client acceptance; neither later pin delays the initial core. Their complete full-plan review, implementation and native qualification remain separate obligations; no running producer is claimed.


## Prepared native Rust execution before its first source-owner use

The independently accepted [QC T012 design](https://github.com/dzackgarza/ai-review-ci/blob/942737a01b85a7fb92adcc47d34b2aa3534965c2/specs/000-feedback-loop/research.md) and independently accepted [affected specification](https://github.com/dzackgarza/ai-review-ci/blob/64de95a002f6703efccd551028d6e661c811ae52/specs/000-feedback-loop/spec.md) own the complete later interface. The actual receiving task source is55445ebcafa7b810de454460566b86a4a53d59df. T012 and Cargo001 T001–T004 form one complete cross-owner qualification unit after published QC T002/T011 and CAS T172, with separate implementers and no QC T005 prerequisite. It extends the existing focused owner with prepared native-libtest execution and validation-only modes, preserving the qualified executable/selector/native-result identity and complete first-use constituent observations. Validation-only checks captured native reports and does not create or substitute for live constituent measurements. Actual native execution time retains its source meaning; dispatch is not an invented body-start timestamp, and interrupted unmatched work has no invented duration. Required fixture/nested observations use the same released T002 reader and sink. The [actual Cargo receiving tasks](https://github.com/dzackgarza/cargo/blob/a52a3b360ad3a2040b283a7e2d9428da1fc6f86c/specs/001-native-build-observations/tasks.md) participate in that same complete qualification: install shared live ingress, native test-support hooks and producer sources before their first affected invocation, and retain every task's full acceptance and the complete joint matrix. They preserve distinct producer/driver/prepared-harness identities, mandatory native Make/jobserver cases, complete centrally source-qualified valid native feature/CI coverage without caller opt-out or failure fallback, and full archive acceptance. Cargo T005 then supplies QC T005. T012 and this later Rust path remain part of complete QC T010; neither becomes a core T172 prerequisite. Exact flags, normalization and implementation remain with their existing owners.

## Observed feedback cost in agent sessions, 23 November to 24 December 2026

### Evidence and method

The sources are the Claude Code, Codex and OpenCode transcripts of two hosts
(2,238 JSONL files and one OpenCode database, 186,880 tool calls) and the GitHub
Actions history of 128 repositories (7,839 runs). A regular expression on the
command text put each call in a class, and each wait took the class of the call
before it. The worst sessions were then read in time order.

### Time totals

Hours are summed over parallel sessions. Laptop suspends inflate a wait; the
lower CI figure removes every interval in which the host recorded no call.

| Class | Hours |
| --- | --- |
| Model generation | 377 |
| CI watching | 66 to 80 |
| Tests, lint and builds, with their waits | 79, suspends not removed |
| Commit and push calls, with their waits | 40 to 49 |
| Identical check repeated with no edit between | 0.14 |

Of 84 CI waits longer than five minutes, 83 had no other tool call in the same
session (30.3 of 30.4 hours). Ten sessions hold 64% of the CI waiting.

### CI used as the first feedback loop

Agents push to find out if a change works and then block on the remote run. CI is a
reasonable feedback loop only as the last tier, after `test-commit` and `test-push` are
clear, and only when it ends in 10 to 20 minutes at most, stops quickly on any error
and keeps detailed, durable logs. It is useful there only as a source of much feedback
data from one run (artifacts, screenshots, walkthrough videos, logs, timing data, lint
and compilation output). The data is stored, and the agent looks up only the parts that
it needs. A pass or fail result alone is not feedback. From 22 October to
24 December the shared `test-commit` and `test-push` recipes checked only syntax, so CI was
the first tier that tested a change unless the repository added checks to them.

In `sage` on 4 December, one session waited for CI seven times in a row, 32 to 59
minutes each. It had reproduced the first failure in the local container in about one
minute and had a fix ten minutes after it read the failure.

Agents also do not batch. 1,012 of 3,404 push runs were still in progress when a
newer push started the same workflow. Of 2,492 pushed tip commits (`sage` excluded),
1,247 changed documentation only.

Agents do not follow the tiers, and nothing stops them: they can start a full build, a
full suite or a CI run at any stage. The long loops need a lock that opens only when the
work reaches the applicable stage. Incremental builds, static analysis and lints, owned
by global QC, come before any full build. Where a full build is absolutely necessary,
recorded times decide whether the local machine or the complete CI run is quicker.

Of 187 direct pushes after which the same session looked at CI, 78 had no local check
command since the last push, 72 followed a commit that the agent declared trivial
(`SPECKIT_TRIVIAL=1`), and 6 skipped the hooks with `--no-verify`. The groups overlap, and
the counts come from command text, so they are approximate. The commit hook refuses a
commit with no open Spec Kit run, but it accepts the declaration without a check. The
hooks usually ran, but the shared recipes checked only syntax at that time.

`SPECKIT_TRIVIAL=1` was on 739 of 1,657 commit commands since 2 December (documentation
commits and repeated attempts included). 57 sessions with four or more made 618 of them.
Of 110 with a visible size, 96 changed 50 lines or fewer, so repetition shows the abuse
and the size of one commit does not.

Until 22 October the shared `test-commit` ran formatting and type checks, and
`test-push` added the test suite. `ai-review-ci` commit `a7f55e3` reduced both to a syntax
check of Python, Sage, JSON and TOML, with no reason in its message. Neither
content is the target. The commit loop has a time budget, and any reasonable check that
fits it can run if it guides the work toward correct and maintainable code. Full mypy on
each commit fails that second condition. The October change was an over-correction:
its purpose was fast feedback, but it kept only the speed and removed the feedback. An
invented rule then recorded that result as the intended scope. The transcripts
searched do not show who decided it.

The recipes now report the defects that a change introduces and, at push, run the tests that
use the changed files, within 60 seconds. A linter rule group is not a safe selection for
such a gate: Biome's `correctness` group enables the rules of single frameworks and rules
that need installed packages, and it reported more than 1,000 false findings in 150 files
of one repository. Try a new gate rule on real files of the consumer repositories before it
goes live.

A push only to move work between the two machines is necessary for few repositories. Of the
37 in the clone directories of both, 20 are shared through Dropbox. The other 17 have
separate clones, because each machine has its own container volumes. Five of those had Git
activity on both machines in December (Git reflog dates on 24 December).

[ai#199](https://github.com/dzackgarza/ai/issues/199) holds the full evidence and the
expected behaviour.

### Mechanisms seen in the transcripts

| Mechanism | Example |
| --- | --- |
| CI used in place of a local command that takes seconds | `math-pdf-reader`, 24 December: an agent learned of one ESLint error and one format error from a 48-minute run |
| CI used as a probe | `math-pdf-reader`, 26 November: four pushes of about 40 minutes each for one test-teardown defect, two of them only to add output |
| Waiting for an event that cannot occur | `gh run list --commit` with a short SHA returns nothing: 60 minutes, while CI had passed. A path filter excluded the changed file: about 20 minutes |
| Full gate on prose | `math-flashcards`, 4 December: commits of specification text each ran desktop and browser scenarios, 141 to 549 s; some failed on unrelated tests |
| Full-tree check after a single edit | `sage-stubs`, 9 December: about 20 full-tree type checks in 3 hours, no commit |
| Review rounds on prose that do not converge | `math-flashcards`, 4 December: 44, 29, 31, …, 34, 18, 22, 17 findings over ten rounds |
| Checks slowed by the agents' own load | Median sampled load 10 and 90th percentile 22 on 12 CPUs; one story took 60 s under load and 4.7 s without it |

### Limits

The classes are approximate. The documentation-only count uses the tip commit of a push.
The `research` run history is capped at 1,000 runs. Browser-chat transcripts were
not read. Time lost to load was not separated from the time of the checks.
