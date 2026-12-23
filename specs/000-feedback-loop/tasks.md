# Tasks for [shared feedback timing completion](https://github.com/dzackgarza/ai/issues/84)

This file is an [itree v1 task document](https://github.com/dzackgarza/itree/blob/e32c566/src/itree/tasks.py). The `prerequisites` of each record are the tasks of this repository that precede it: the tasks that its description names as earlier work, and the tasks that precede it through a task of another repository in the [checked dependency graph](timing-dependencies.dot).

**Scope**: This is the executable slice of feature000 FR-005–FR-010 for ai#84.
Other unmet requirements in [spec.md](spec.md) retain their complete scope.
AI T001, the separate QC T009 release and, in each repository with `speckit.nativeGit`, AI T004 provide
complete history/publication for the actual selected core paths from their first feedback invocation.
QC T010 and AI T002–T003 retain the complete all-profile and local-consumer closure. Planning does not
complete them. A separate implementer is allocated in each repository. Cross-repository order is the
[checked dependency graph](timing-dependencies.dot).

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: spec-kit/workflows/README.md, specs/000-feedback-loop/spec.md

**Acceptance**: The full existing shared requirement has one precise storage/context/coverage contract and an exact separate receiving implementation owner.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication. The focused acceptance below remains required; these gates do not replace it.

- [x] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = []
    evidence = {"pending":"Workflow-owned result of this task's focused check and complete stated acceptance at its commit."}
    goals = []
    description = "[US4] Publish the complete shared timing contract in the existing *Timing history* guidance of `spec-kit/workflows/README.md` and this feature's spec, retaining every test, build, setup, fixture, construction and nested computation. Specify actual run/parent/child identities, revision and dirty input state, environment/tool versions, actual per-child relevant operation/input identity and selected environment name/presence/fingerprints, distinguishing unset from empty and excluding raw selected and unselected environment values captured by observation from persisted records, evidence attachments and diagnostics including parse failures; source-observed duration with stated endpoint meanings, native result and interruption; preserve each focused/CI caller's own launch, output, native result and cancellation policy, with no focused timeout or cleanup imposed on CI; retain original initial-launch exception class/errno/filename and its caller's existing handling separately from observer failure and genuine target exit; require the same released reader and single sink to retain legitimately continuing descendant capture beyond original caller return, without joining drainage or adding cancellation, until actual later terminals/capture closure; distinguish that pending history from observation loss; the existing positional reader must expose two ordinary local runs before publication together with retained published history, without rerun/manual archive/forced publication and without duplicate run/event identities across stores or cuts; distinguish pending live capture, completed capture and actual interruption; tracked `records/timing/` with ordinary authorized publication and a declared evidence cut; existing pending stores and CI transfer; no autonomous commits, archive service, synthetic timings or new performance threshold. Give the coordinator the exact contract revision, complete acceptance, [ai-review-ci feature000 T001–T012][qc-tasks] receiving IDs and this feature's T004 as the native-Git publisher; after this producer task is complete, the coordinator dispatches a separate QC implementer. Its T002 publishes the complete common recorder/context/reader/publication base independently of profile adapters. Complete QC T011 publishes the shared native descendant observer after T002. After published QC T002/T011 and CAS T172, QC T012 and Cargo T001–T004 form one complete cross-owner qualification unit with separate implementers. Install required shared live ingress, native test-support hooks and producer sources before their first affected invocation; complete each task only after its full original acceptance and the complete joint native matrix pass. QC T012 retains the existing focused owner's prepared native-libtest execution and validation-only modes: exact prepared executable/selector/native-result qualification and complete first-use native test/fixture/nested observations, with validation-only checking captured reports rather than substituting for live measurements, retaining native duration meanings, dispatch versus body-start distinction and unfinished work without invented duration. Cargo T005 follows the complete joint qualification and supplies the producer consumed by QC T005; full QC T010 includes T012. The separate [Lean source owner][native-tasks] consumes the actual QC T002/T011 releases at its supported non-Lake T001 bootstrap; its T011 then completes the maintained reserved-tag policy source before coupled T002–T005. T005 retains full FR009 acceptance through that complete source; T006 qualifies the final source and each ON root's native dependency layout before T007 publication to QC T006. T007 consumes that exact qualified native Linux stage2 and existing install/archive route, verifies the source tag and downloaded archive, and preserves no-replacement release identities without requiring a repository-wide immutable-release setting; the stock multi-platform/Cargo tag matrix is not an initial-core prerequisite. Complete suite and fresh-client qualification remain mandatory. After T007 and CAS T172, complete native T009 qualifies/releases4.32 before complete T010 qualifies/releases4.36; both feed retained full T008 with the entire historical matrix. T009 precedes Notebook001 T003; T010 precedes Notebook001 T004 then T012/T014. Every Lake/TOML/focused invocation waits for its actual complete producer. QC T009 is the complete shared publication/current-core capability after T001/T002/T003/T006/T008, required before first core feedback; in a repository with `speckit.nativeGit` its publication is this feature's T004, which T006 routes to QC T009 and the core adopters; its T010 retains every remaining profile and complete matrix acceptance. Completion: all existing statements in this repository agree on the required behavior, the exact QC receiving work is ready for separate allocation from this completed contract, and T005–T008 route the remaining receiving work; no recorder implementation is claimed yet. **Commit gate**: `just test-commit` (private), in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."

### Unit 2: T005
Paths: (none in this repository)

**Acceptance**: The ai-review-ci main revision at which QC feature000 Unit 1 (T001, T002) is recorded complete in its tasks.md is this task's evidence.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication. The focused acceptance below remains required; these gates do not replace it.

- [x] T005 id = "T005"
    order = 1
    prerequisites = ["T001"]
    requirements = []
    evidence = {"pending":"ai-review-ci main revision at which QC feature000 Unit 1 (T001, T002) is recorded complete in its tasks.md."}
    goals = []
    description = "[US4] Route [ai-review-ci feature000 T001–T002][qc-tasks] ([ai-review-ci#573](https://github.com/dzackgarza/ai-review-ci/issues/573)) from T001's contract revision to its separate implementer. Accepted on the delivered result: the ai-review-ci main revision at which QC feature000 Unit 1 (T001, T002) is recorded complete in its tasks.md, publishing the T002 recorder, record finalization and positional reader; that revision is this task's evidence. **Commit gate**: `just test-commit` (private), in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."

### Unit 9: T009
Paths: spec-kit/workflows/README.md, specs/000-feedback-loop/spec.md, specs/000-feedback-loop/plan.md, specs/000-feedback-loop/research.md

**Acceptance**: The native-Git publication of timing records has an independently accepted product design and an aligned specification, and the runbook and spec state that reviewed decision.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication.

- [x] T009 id = "T009"
    order = 2
    prerequisites = ["T001"]
    requirements = []
    evidence = {"pending":"Accepted product design review and aligned specification review of the native-Git publication."}
    goals = []
    description = "[US4] Contribution audit 1 of run 6c605cca returned the native-Git publication of timing records, decided in its analysis repairs, to product design. Write that decision through the runbook *Product design* procedure (problem, precedent, alternatives including records listed as attributable paths, walkthrough, decision), obtain the independent product design review and then the independent specification review, and make the runbook *Timing history* and this feature's spec, plan and research state the reviewed decision with its rationale and prior art. **Commit gate**: `just test-commit` (private), in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."
### Unit 10: T010
Paths: specs/000-feedback-loop/spec.md, specs/000-feedback-loop/plan.md, specs/000-feedback-loop/debt.md

**Acceptance**: The analysis-1 planning repair of run 4f97f54a (its repair-1.md, found consistent by its analysis-2.md) is on main in spec.md, plan.md and debt.md, and in the text of this task list's existing units.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication.

- [x] T010 id = "T010"
    order = 3
    prerequisites = ["T005"]
    requirements = []
    evidence = {"pending":"Workflow-owned commits of the repaired spec.md, plan.md, debt.md and tasks.md unit text."}
    goals = []
    description = "[US4] Contribution audit 1 of run 4f97f54a returned the analysis-1 planning repair, which its repair checkpoint did not commit. Land that repair unchanged: spec.md, plan.md and debt.md at this unit's commit, and the repaired text of units T005, T006, T004 and T007 and the scope paragraph at the run's audit checkpoint, where the task list may change existing unit text. **Commit gate**: `just test-commit` (private), in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."
### Unit 4: T004
Paths: spec-kit/workflows/git-stage.py, spec-kit/workflows/README.md, spec-kit/workflows/owner-sdd.yml, spec-kit/workflows/test_native_timing_publication.py, justfile, .github/workflows/tests.yml, :(glob)records/timing/**

**Acceptance**: A native checkpoint publishes into `records/timing/` every finalized pending record of the clone at its evidence cut, whichever run, worktree or hook produced it, without rerun, recorder commit or hook-added file; later observations, including the checkpoint's own hook records, stay pending and enter the next checkpoint.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication. The focused acceptance below remains required; these gates do not replace it.

- [x] T004 id = "T004"
    order = 4
    prerequisites = ["T001", "T005"]
    requirements = []
    evidence = {"pending":"Workflow-owned result of this task's focused check and complete stated acceptance at its commit."}
    goals = []
    description = "[US4] Make the workflow-owned native Git checkpoint the authorized timing publication of every repository with `speckit.nativeGit`, using the recorder, record finalization and positional reader published by [ai-review-ci feature000 T002][qc-tasks] at ai-review-ci `c1678a6` (T005's evidence), through the installed `ai-review-ci timing-publish` command. At each checkpoint that publishes, `spec-kit/workflows/git-stage.py` asks the released finalization interface for every finalized pending record of the clone's pending stores at that evidence cut, whichever run, worktree or hook produced it, and stages them under the repository's `records/timing/` beside the submitted paths and `tasks.md`, as one commit; each run keeps its own file. It stages every record file under `records/timing/` that `HEAD` does not track, whether or not the repository's ignore rules match it (ai's own `.gitignore` ignores `*.jsonl`), and never a deletion or an edit of a published record ([research *Native-Git publication of timing records*](research.md#native-git-publication-of-timing-records)). A commit step that makes no commit of its own publishes nothing. The checkpoint's own hook records are the records that hook processes write through the released QC T002 recorder; the production hook timer's records enter this publication when QC T008 connects them, which T007 routes. The agent lists only its own paths in `commit-paths.txt`. Records observed after the cut, including those of the checkpoint's own hooks, stay in their pending store and enter the next checkpoint's cut. A trivial commit (`SPECKIT_TRIVIAL=1`) is not a checkpoint and publishes none. Unit path ownership never refuses these records, no commit hook adds them, and the checkpoint reruns nothing. A repository without recorded runs publishes nothing; a finalization failure fails the checkpoint with its message before the step stages anything and leaves the unpublished records pending, and `speckit-flow resume` retries the step, which also stages the record files that the failed attempt already moved. Every native commit now needs the installed `ai-review-ci`, so the *Install test dependencies* step of `.github/workflows/tests.yml` runs `uv tool install ai-review-ci --from git+https://github.com/dzackgarza/ai-review-ci.git@c1678a64b930d50a6a4c67220abb750d67d952d2`, and the existing native-commit regression cases `TaskBoundCommitTest.test_two_units_land_as_two_bound_commits` and `TaskBoundCommitTest.test_explicit_checkpoint_inputs_and_native_failure_output` keep passing with the changed commit path; the Tests workflow runs the whole `test_task_bound_commits` suite. State this in the runbook *Native Git checkpoints* and in the `owner-sdd.yml` execute gate, replacing their rule that the commit holds exactly the listed files and `tasks.md`. Completion: a native checkpoint after two ordinary runs recorded through the released recorder, one of them in another worktree of the clone, publishes both finalized runs with their identities once while `commit-paths.txt` lists only the agent's paths; the hook records of that checkpoint appear in the next checkpoint; and a fresh checkout reads them with the positional reader, also when the repository's ignore rules match `*.jsonl`. **Fixed checks**: add `spec-kit/workflows/test_native_timing_publication.py` cases `NativeTimingPublicationTest.test_cut_publishes_finalized_runs`, `NativeTimingPublicationTest.test_cut_includes_other_run_and_worktree_records`, `NativeTimingPublicationTest.test_listed_paths_exclude_published_records`, `NativeTimingPublicationTest.test_post_cut_hook_records_stay_pending`, `NativeTimingPublicationTest.test_next_checkpoint_publishes_prior_hook_records`, `NativeTimingPublicationTest.test_trivial_commit_publishes_none`, `NativeTimingPublicationTest.test_commit_step_without_commit_publishes_none`, `NativeTimingPublicationTest.test_ignored_records_are_published` (the temporary repository carries ai's `.gitignore`), `NativeTimingPublicationTest.test_fresh_checkout_reads_published_records` and `NativeTimingPublicationTest.test_finalization_failure_keeps_pending` (it then resumes and asserts that every moved record lands exactly once), run in a temporary repository with a local bare remote and the released recorder, whose hooks record through that recorder, and a public `just test-native-timing-publication <case>` recipe with the default 60-second focused bound. **Commit gate**: `just test-commit` (private), whose `test-native-unit-acceptance` runs the planning-scaffolded private recipe `_accept-000-t004`, which runs each of these ten cases through that public recipe, checks statically that `.github/workflows/tests.yml` contains that exact install command, and runs those two regression cases, each through `just test-task-bound-commits <case>` with its existing 180-second bound, in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."

### Unit 11: T011
Paths: spec-kit/workflows/test_native_timing_publication.py, scripts/tests/test_native_push_without_outgoing.py, :(glob)scripts/tests/fixtures/native-git/**, justfile, spec-kit/workflows/README.md, specs/000-feedback-loop/debt.md

**Acceptance**: The native-Git tests run their recorder program, SSH transport and hooks from tracked fixture files that take paths from arguments or environment values, with unchanged assertions; the T004 boundary acceptance proves nothing by searching workflow text.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication. The focused acceptance below remains required; these gates do not replace it.

- [x] T011 id = "T011"
    order = 5
    prerequisites = ["T004"]
    requirements = []
    evidence = {"pending":"Workflow-owned result of this task's focused checks and complete stated acceptance at its commit."}
    goals = []
    description = "[US4] Apply the three holding findings of contribution audit 1 of run 492d2e1b (contribution-review-1.md in that run). H3: `spec-kit/workflows/test_native_timing_publication.py` and `scripts/tests/test_native_push_without_outgoing.py` stop writing Python and shell programs from string literals; the recorder program, the SSH transport and the pre-commit and pre-push hooks become tracked files under `scripts/tests/fixtures/native-git/`, which read the work tree, bare remote, helper, recorder interpreter and hook log from arguments or environment values, and every assertion stays unchanged. H2: `_accept-000-t004` no longer checks the text of `.github/workflows/tests.yml`; the T004 commit-gate clause that names that check is deleted at this run's audit checkpoint, where the task list may change existing unit text. H1: Tests run 51263727136 (`workflow_dispatch`, targets `test_task_bound_commits`, at 3cbe9a2a, which holds T004) is the evidence for the CI install line and the changed commit path; its result is read and recorded in that run's directory, and a failure is separated into environment and code causes and corrected at its owner. The runbook *Native Git checkpoints* says that the push hooks run when the step pushes, and debt.md records audit 1's debt rows. **Fixed checks**: the ten `NativeTimingPublicationTest` cases through `just test-native-timing-publication <case>` and `NativePushWithoutOutgoingTest.test_published_head_skips_the_push` and `NativePushWithoutOutgoingTest.test_outgoing_commit_pushes_through_the_hook` through `just test-file scripts/tests/test_native_push_without_outgoing.py <case>`. **Commit gate**: `just test-commit` (private), whose `test-native-unit-acceptance` runs the private recipe `_accept-000-t011`, which runs each of these twelve cases through those public recipes, in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."
### Unit 12: T012
Paths: specs/000-feedback-loop/debt.md

**Acceptance**: The failing `test_task_bound_commits` cases outside T004 have one open bug issue on dzackgarza/ai; dzackgarza/ai#181 carries a checked acceptance tasklist and stays closed as completed; debt.md holds audit 2's debt rows.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication. The focused acceptance below remains required; these gates do not replace it.

- [x] T012 id = "T012"
    order = 6
    prerequisites = ["T011"]
    requirements = []
    evidence = {"pending":"Workflow-owned result of this task's focused checks and complete stated acceptance at its commit."}
    goals = []
    description = "[US4] Apply the two holding findings of contribution audit 2 of run 492d2e1b (contribution-review-2.md in that run). F1: the `test_task_bound_commits` cases that fail on main for causes outside T004 (Tests run 51263727136, and the Tests run on main after the returned-unit and finishing-order repairs) get one bug issue on dzackgarza/ai under git-guidelines *Filing Issues*, naming each case, its observed failure, the commit whose rule it conflicts with, and the Tests run that shows it on main; the issue number is recorded in that run's converge.md. F2: dzackgarza/ai#181 states its required behaviour and acceptance as a tasklist, each item checked only with its evidence (red test 9beabae0, fix 5cb46f12, the Tests run on main that passes `test_magic_unit_paths_declare_their_files`), and is closed as completed so that the Issue completion workflow does not reopen it. debt.md corrects the justification of row T004-C1-D1 and records audit 2's debt findings N-D1 and N-D2. **Fixed checks**: the Issue completion run for ai#181 after its closure ends without reopening it; the bug issue is open with label `bug`. No private commit gate: the unit changes only debt.md and its task box."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."
### Unit 3: T006
Paths: (none in this repository)

**Acceptance**: On each receiving owner's main, QC T009 and each core adopter task list in their prerequisites a local routing task for AI T004 (and, outside ai-review-ci, for the QC T009 tuple), naming the owning issue URL in its unit heading or description; those owner revisions are this task's evidence.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication. The focused acceptance below remains required; these gates do not replace it.

- [ ] T006 id = "T006"
    order = 7
    prerequisites = ["T001"]
    requirements = []
    evidence = {"pending":"Owner revisions of the amended receiving tasks."}
    goals = []
    description = "[US4] At each receiving owner, through that owner's planning route, add one local routing task per provider and list each in the prerequisites of the receiving task: [ai-review-ci feature000 T009][qc-tasks], [lean-cas-dsl-leaves feature089 T001 and feature000 T001](https://github.com/dzackgarza/lean-cas-dsl-leaves), [lean-categories feature010 T014](https://github.com/dzackgarza/lean-categories), [lean-cas-dsl-leaf-contracts feature001 T036](https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts) and [cas-dsl feature001 T160](https://github.com/dzackgarza/cas-dsl). The routing tasks name this feature's T004 as the publication of a repository with `speckit.nativeGit` and, outside ai-review-ci, the QC T009 tuple; each names its owning issue URL ([ai#84](https://github.com/dzackgarza/ai/issues/84) for AI T004, [ai-review-ci#573](https://github.com/dzackgarza/ai-review-ci/issues/573) for QC T009) in its unit heading or description, so that no receiving task is ready before its first core feedback invocation can record and publish. QC T009 publishes AI T004 in the tuple it hands to the adopters. The ai implementer requests each amendment by a comment on the receiving feature's owning issue and hands the comment locations to the coordinator, which dispatches each owner's planner. Accepted on the delivered result: each owner's main shows the routing task in the receiving task's prerequisites, and those revisions are this task's evidence. **Commit gate**: `just test-commit` (private), in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."

### Unit 5: T007
Paths: (none in this repository)

**Acceptance**: The published ai-review-ci feature000 T008/T009 release is on ai-review-ci main, and its revision is this task's evidence.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication. The focused acceptance below remains required; these gates do not replace it.

- [ ] T007 id = "T007"
    order = 8
    prerequisites = ["T001", "T004"]
    requirements = []
    evidence = {"pending":"Published ai-review-ci feature000 T008/T009 release revision."}
    goals = []
    description = "[US4] Route [ai-review-ci feature000 T008–T009][qc-tasks] ([ai-review-ci#573](https://github.com/dzackgarza/ai-review-ci/issues/573)), the focused and hook records and the core publication release, to its separate implementer. Accepted on the delivered result: the published T008/T009 release on ai-review-ci main, whose revision is this task's evidence. **Commit gate**: `just test-commit` (private), in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."

### Unit 6: T008
Paths: (none in this repository)

**Acceptance**: The published ai-review-ci feature000 T010 release is on ai-review-ci main, and its revision is this task's evidence.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication. The focused acceptance below remains required; these gates do not replace it.

- [ ] T008 id = "T008"
    order = 9
    prerequisites = ["T001", "T004"]
    requirements = []
    evidence = {"pending":"Published ai-review-ci feature000 T010 release revision."}
    goals = []
    description = "[US4] Route [ai-review-ci feature000 T010][qc-tasks] ([ai-review-ci#573](https://github.com/dzackgarza/ai-review-ci/issues/573)), the complete profile matrix, to its separate implementer. Accepted on the delivered result: the published T010 release on ai-review-ci main, whose revision is this task's evidence. **Commit gate**: `just test-commit` (private), in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."

### Unit 7: T002
Paths: justfile, :(glob)scripts/**, :(glob)opencode/**, README.md, spec-kit/workflows/README.md, :(glob)records/timing/**

**Acceptance**: All actual ai feedback work uses the complete published central implementation and preserves its native outcome.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication. The focused acceptance below remains required; these gates do not replace it.

- [ ] T002 id = "T002"
    order = 10
    prerequisites = ["T001", "T004", "T008"]
    requirements = []
    evidence = {"pending":"Workflow-owned result of this task's focused check and complete stated acceptance at its commit."}
    goals = []
    description = "[US4] Wire the public recorder/reader of the complete [ai-review-ci feature000 T010][qc-tasks] release into this repository's existing `justfile`, `scripts/` and `opencode/` feedback execution boundaries as needed. Record each actual test, setup, fixture, build, construction and nested computation with the required context, including recipes that currently print only to the terminal. Keep each existing focused/CI owner's native selectors/results, launch-error handling, logging, bound where applicable and cancellation policy; common observation must not impose focused timeout/group cleanup on CI. Reuse the released pending-reader lifetime when native descendants survive the caller, without joining capture or adding another recording owner. Reconcile README and shared runbook operator references with the exact published QC command/schema; do not copy recording code here. Completion: real ai feedback runs cover all exercised work kinds and preserve their original outcomes, including a failed/interrupted run and a nested setup/construction run. **Fixed checks**: add the thin integration cases in `scripts/tests/test_feedback_timing.py` and a public `just test-feedback-timing <case>` recipe using the existing literal-file/exact-case Python test pattern and the existing focused bound. The future selectors are `FeedbackTimingTest.test_actual_constituents`, `FeedbackTimingTest.test_native_scope_and_result`, `FeedbackTimingTest.test_source_input_context`, and `FeedbackTimingTest.test_incomplete_concurrent_reader`, and `FeedbackTimingTest.test_local_and_published_history`. Use actual prepared native commands and the released shared recording interface: require separate setup/body/nested observations with their real parent IDs; unchanged native selection/output/exit and staged/outgoing scopes, including distinct focused and CI native signal/group/launch-error handling, with an original missing-executable exception distinct from a real exit1 and observer failure; two source/input revisions and actual per-child relevant environment names, presence and fingerprints attributed to their correct invocations, separating unset from empty and keeping raw selected and unselected environment values captured by observation out of persisted history, evidence attachments and diagnostics including parse failures; separate concurrent files and unfinished/no-duration evidence where interruption or truncated delivery actually leaves an unmatched start; a legitimately surviving native descendant must not delay the original caller return, and the same pending history must receive its actual later terminal/capture completion. Native failure/interruption with complete observation is distinct from recording loss. In the local-reader case, run the actual focused command twice on distinct source/input revisions before the next authorized publication, then invoke the existing positional reader at caller records/timing/. It must show both local runs and retained published history without re-execution, manual archival action or forced publication, including before the publication directory has been populated. Preserve actual identities without duplicates across the pending/published stores and eventual publication cut. A known continuing capture remains pending with unfinished/no-duration operations; independently interrupted capture remains interrupted rather than inferring interruption solely from a missing finish. Do not replace these with synthetic event-only cases. Focused cases build or install nothing; explicit preparation and complete CI additionally exercise every actual recipe/work-kind in the specification's current-state inventory, including build/CI commands. The new cases and recipe are required outputs of this task, not existing implementation. **Commit gate**: `just test-commit` (private), in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."

### Unit 8: T003
Paths: :(glob)records/timing/**, specs/000-feedback-loop/spec.md

**Acceptance**: A fresh checkout compares the complete real nested and interrupted evidence with source/input context; the separately allocated leaf and contract workers receive the actual accepted release tuple.

**Checkpoint**: run the existing private `just test-commit` gate before the workflow-owned commit, then `just test-push` before its publication. The focused acceptance below remains required; these gates do not replace it.

- [ ] T003 id = "T003"
    order = 11
    prerequisites = ["T002"]
    requirements = []
    evidence = {"pending":"Workflow-owned result of this task's focused check and complete stated acceptance at its commit."}
    goals = []
    description = "[US4] Publish the recorded evidence of T002's real runs at a finite cut through the existing workflow and verify from a fresh checkout that `records/timing/` supports comparison of the real runs by source/input revision and environment, preserves interruption and child provenance, and requires no expired artifact or ignored local directory. Verify publication did not rerun measurements and later publication-hook observations remain durable pending records. Legitimately continuing native capture stays in the same durable pending history across the caller's original return and publication cut, with later actual terminals eligible for the next cut; neither invented terminal timestamps nor additional native cancellation may force it into the earlier cut. Have an independent reviewer qualify the complete AI/QC producer interface and history tuple against FR-005–FR-010 and its full producer acceptance using the actual revisions and native caller evidence; fix every producer gap before publication. After this complete qualification and publication, hand the exact public interface/revision tuple to separately allocated `lean-cas-dsl-leaves` [feature000 T003][leaves-tasks] and `lean-cas-dsl-leaf-contracts` [feature001 T035][contract-tasks] implementers. Those receiving tasks complete their full actual integrations using this published tuple. Contract T035 also consumes its existing T003 harness and preserves raw captures separately from normalized published history. This task completes the full producer qualification and publication without waiting for its downstream consumers. Unrelated feature000 requirements and ai#84 are not closed by documentation. **Fixed publication check**: in the fresh checkout run the specification's existing positional history-reader command on `records/timing/` with the literal operation IDs produced by T002's real complete and interrupted runs. The returned rows must preserve exactly their recorded revision/input/environment/outcome and parent-child associations; the interrupted observation has no fabricated duration. Compare the same run/event identities already visible in T002's prepublication reader with the published files at the evidence cut and verify the measured operation IDs were not rerun to publish them. The later publication-hook IDs must occur in durable pending history, not disappear or be falsely included before the cut. Missing history and a nonmatching filter must produce the stated diagnostic. These explicit checks supplement the complete independent FR-005–FR-010 review. **Commit gate**: `just test-commit` (private), in addition to this task's stated acceptance."
    acceptance = "The complete requirement in the description and the stated acceptance of its unit."
<!-- itree-task-document:v1:end -->

## Dependency edges

The ai worker never performs QC, leaf or contract implementation under its own allocation; exact receiving task IDs,
separate implementer identity and published output belong in each handoff.

[qc-tasks]: https://github.com/dzackgarza/ai-review-ci/blob/55445ebcafa7b810de454460566b86a4a53d59df/specs/000-feedback-loop/tasks.md
[leaves-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaves/blob/b92c5124c764831d71a930b52c61650629e86d8d/specs/000-feedback-loop/tasks.md

The [checked dependency graph](timing-dependencies.dot) records the exact owner-task prerequisites. The existing Spec Kit task files remain the allocation and completion authority.

[contract-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts/blob/892c5954f1317762567c720880b9db523f8d9606/specs/001-released-contract-v2/tasks.md

[native-tasks]: https://github.com/dzackgarza/lean4/blob/68814bad22bbed9eaec1c31e5ca05108cb398334/specs/001-native-build-observations/tasks.md
