# Plan: Workflow-controlled implementation feedback and acceptance fixed before coding

[spec.md](spec.md) states the requirements. The starting revision is `210095b0508203bf1cc51c2439e6ee85f4a0a8ab`.

## Decisions that the issue fixes

- Planning and the independent test author fix the acceptance before the first implementation edit.
- Implementation feedback comes only from an authorized attempt to advance the bound task. The manual focused check is removed.
- The acceptance result is bound to the content that lands. The mechanism is an existing Git or QC mechanism, with no new workflow stage and no registry.
- A defect of the acceptance returns to the planning and test-author route.

## Implementation contract

The host checks the task, approved public interface, evaluator revision
and separate role credentials before it exposes writable files. If a
required input or authorization is absent, stale or writable by the
implementer, refuse entry. On resume and handoff repeat the same checks.

The implementer receives the permitted source and public behavior in a
fresh workspace. It can edit that source and submit the changes by
advancing its bound task. It cannot run a check, attach an alternative
runner or change who receives the submission. The host owns preparation,
execution and publication. On failure the same task stays open. Give
the implementer only the permitted result of the attempt. An error in
the requirements or in a check returns to its independent owner.

## From a bound task to a checked candidate

The [T007 submission](https://github.com/dzackgarza/ai/issues/102#issuecomment-8124387993) had a real hook, but its author also changed the trigger and what counted as evidence. Bind to the approved task revision and the independent evaluator revision before exposing writable source. Show the worker the public case obligations and which boundaries apply. Keep the actual selectors, assertions, fixtures, triggers, inputs and effect permissions with the evaluator. The host must be able to show exactly which ones were in force. Missing or mutable acceptance prevents entry.

Use the [024 workspace](https://github.com/dzackgarza/ai/blob/5321e92d8861679ad22fab64aef72a3489728cae/specs/024-evaluator-workspace-boundary/plan.md#who-can-run-the-demonstration) from the first restricted edit. The worker can submit a candidate through the native transition. It has no independent execution path to the checks. Hiding recipe names leaves the underlying commands callable. A runner inside the submitted tree could let its author change the verdict. Keep the deciding workflow and check definitions on the authorized host at their approved revisions, including when the candidate changes the workflow itself.

At advance the host selects the planned checks and [prepares cold inputs](https://github.com/dzackgarza/ai/blob/953eed15cdc80d6a35867122af9824162ebeb6b6/spec-kit/workflows/formal/Stage.lean#L1273-L1323) before first use. A preparation failure proves no regression and blocks delivery. Record the actual case and native outcome. Keep a failure on the same task, even after a focused pass. Only the evaluator's permitted diagnostics return to the worker. A defect in the standard goes back to the independent owner with the original criterion, work and valid evidence.

### Which authority can act?

Use the [024 information boundary](https://github.com/dzackgarza/ai/blob/5321e92d8861679ad22fab64aef72a3489728cae/specs/024-evaluator-workspace-boundary/spec.md#requirements).
The host materializes a source-only working area under the assigned
identity and admits edits through the role's path check. It keeps Git
objects, remotes, checks, logs, timing history, mounts and credentials
out of that area. Restrict the worker's tools to source editing and
the native assignment and submission operations. A shell, delegated
process or replacement harness must not confer another capability.
Refuse a conflicting session even on retry. Sparse checkout alone leaves
Git objects reachable. A read-only checkout still exposes the assertions.

The test author freezes the prescribed cases on the evaluator side. The evaluator reads
the candidate from the submitted paths under the approved base, applies
the checks in its own checkout and preserves the complete results there.
The worker sees only the [approved feedback](https://github.com/dzackgarza/ai/blob/5321e92d8861679ad22fab64aef72a3489728cae/specs/024-evaluator-workspace-boundary/spec.md#what-the-worker-can-read).
A fresh reviewer reads the host's frozen inputs. Only the publisher
can update the authorized destination. A label in a shared session
cannot enforce any of these restrictions.

### Which bytes passed?

In the [Git example](https://github.com/dzackgarza/ai/issues/102#issuecomment-7678115806) the hook read different bytes from those committed. Use the [existing index and Git tree](https://github.com/dzackgarza/ai/blob/953eed15cdc80d6a35867122af9824162ebeb6b6/spec-kit/workflows/formal/Stage.lean#L1379-L1422). Use [git-stage.py](../../spec-kit/workflows/git-stage.py) and `Stage.commitIndex` with the isolated index. Materialize its tree in the evaluator checkout. Run the [shared pre-commit hook](https://github.com/dzackgarza/ai-review-ci/blob/e806356a4c2594aa8b28101983a5b739648203dd/repo-hooks/pre-commit) in that same checkout. Check it with the approved tests and bind results to that tree, its relevant inputs and the evaluator revision. Run the normal commit and hook there.

The evaluator selects the hook and its deciding checks from the
independently approved revision before exposing the candidate. It
verifies their identity again for the commit. Record the hook revision
with the tree, parent, evaluator revision, inputs and result. Refuse a
different hook or a receipt belonging to another revision, even on the
same tree. A proposed hook change is an input to a separate check. It
cannot decide its own acceptance or replace the approved hook. Require the resulting tree and parent to match the checked candidate and base before publication. A hook rewrite that changes checked content needs its own result. Leave unrelated local work intact. The task ID, recipe name or a comparison of the final index to HEAD cannot establish which content the hook read.

For control 3, check the passing index with the dependency from that
index. Give the unstaged dependency bytes that would fail the case.
Require a pass, compare the evaluator's dependency blob and the committed
blob to the indexed blob, and verify the changed file remains unstaged
and byte-for-byte intact. A refusal here fails this demonstration.

Reuse a result only where the plan permits it and all its relevant inputs, selector, evaluator revision and authorization still agree. Record which evidence applies to the submitted tree. Preserve all independent checks. Changed inputs invalidate the affected evidence. The workflow alone performs any authorized live operation at its planned boundary. Reuse its receipt where valid. Never repeat a side effect merely to produce evidence. A refusal preserves the unfinished work, authorization and success criterion. Report the task as incomplete.

## Comparison with T001

The planner compared the [source observations](https://github.com/dzackgarza/ai/issues/102#issuecomment-8124387993)
and [Git control](https://github.com/dzackgarza/ai/issues/102#issuecomment-7678115806)
with the [024 interface](../024-evaluator-workspace-boundary/implementation.md).
Its entry and submission checks address the changed trigger and direct
preparation in the first two rows. Its result and recovery rules distinguish
the compiler stop in the third row from a failed assertion. The host alone
takes the submitted bytes in the fourth row. Receipt reuse cannot certify
a different caller in the last row. The planner recommends and selects
the following mechanisms. T001 retains the observations. Before wiring a
check, the independent author of T002 compares each row with the completed
T001 study and the public contract selected and published in 024 T002. Only T007
measures whether the remedies work. A later change of the selection requires a
separate planning revision with independent approval.

| Observation for T001 | Selected mechanism and provider | Rejected alternative and reason |
| --- | --- | --- |
| Source 790, 4074–4161 and 98ba4675. The T007 author changed the trigger, implementation and recovery test together. | T004 checks the approved task, evaluator revision, assertions, selectors, triggers, inputs, permissions and evidence rules before editing. 024 T004 verifies the identities. | A hook controlled by the submitter leaves the same authority to redefine success. |
| Source 790, 1803, 6575 and 6767. The worker invoked private preparation directly. | 024 T004 admits only the bound editor, assignment and submission. T005 selects checks only at advance. | Hiding a recipe still leaves its name and the underlying command callable. |
| Source 790, 6463 timed out during compilation. Source 804, 813 and 865 separated preparation from a passing run. | Keep the phase and full diagnostics at the host. 024 T005 filters the result and preserves the task for retry. | An exit alone hides whether an assertion ran. Raw output can expose comparison values. |
| T007 at 98ba4675 ran Cargo from the working directory while git-stage.py isolated the index. AI-102-CANDIDATE-IDENTITY-01 identifies the gap. No false pass was observed. | T006 uses [Stage.commitIndex in the evaluator checkout](#which-bytes-passed) with the checked tree, parent and actual inputs. | An ordinary hook can read passing unstaged bytes. Requiring a clean tree rejects control 2 despite its unrelated change. |
| Source 723, 11114 and 12362. Service changes landed while the caller T009 at 80b0567 still depended on T013. | T006 checks the caller separately. Reuse a result only for the same operation, selector, authority, evaluator revision and inputs. Invalidate it on change. | A service receipt cannot establish caller success. Repeating an external operation merely to obtain evidence exceeds its purpose. |

The [024 ledger before this change](https://github.com/dzackgarza/ai/blob/c23c9777dc7e2992e1e89c35c98f3d4a048e646a/specs/024-evaluator-workspace-boundary/tasks.md#L15-L57)
already gives T004 both 050 providers and T005 the 025 T006 dependency.
The original proposal predates these edges. The
[structured parser](https://github.com/dzackgarza/ai/blob/2e07355af816645c0b4b85dd0f82fc82340a2e8e/spec-kit/structured/src/speckit_structured/plan.py#L379)
reads the published [024 units](https://github.com/dzackgarza/ai/blob/2e07355af816645c0b4b85dd0f82fc82340a2e8e/specs/024-evaluator-workspace-boundary/plan.json#L118-L132)
and [provider edges](https://github.com/dzackgarza/ai/blob/2e07355af816645c0b4b85dd0f82fc82340a2e8e/specs/024-evaluator-workspace-boundary/plan.json#L236-L280).
At [0b120633](https://github.com/dzackgarza/ai/blob/0b1206338243aa74c47249b10b00c2871e8740c0/specs/024-evaluator-workspace-boundary/implementation.md)
the interface, the [reader](https://github.com/dzackgarza/ai/blob/0b1206338243aa74c47249b10b00c2871e8740c0/spec-kit/structured/src/speckit_structured/plan.py)
and the [000](https://github.com/dzackgarza/ai/blob/0b1206338243aa74c47249b10b00c2871e8740c0/specs/000-feedback-loop/plan.json),
[050](https://github.com/dzackgarza/ai/blob/0b1206338243aa74c47249b10b00c2871e8740c0/specs/050-role-workspaces-and-budgets/plan.json),
[024](https://github.com/dzackgarza/ai/blob/0b1206338243aa74c47249b10b00c2871e8740c0/specs/024-evaluator-workspace-boundary/plan.json)
and [025](https://github.com/dzackgarza/ai/blob/0b1206338243aa74c47249b10b00c2871e8740c0/specs/025-workflow-controlled-feedback/plan.json)
plans are published.
The [public contract](../024-evaluator-workspace-boundary/implementation.md)
and the [order check](#check-of-the-joint-order) use the two plans in
this checkout. The joint revision contains the following Git objects.

| Feature | Plan source | Generated task list |
| --- | --- | --- |
| [024](../024-evaluator-workspace-boundary/plan.json) | `f3783decd3fe169408454245fb29b482706bedac` | `aa213ab2f1f06a52b42b5255962cca1df5c38a22` |
| [025](plan.json) | `f39ff641bf826fd1899921bd012419207bcdce3f` | `b03f745a5712428a6c1eaecdfd3ef8a99245b07c` |

After T001 and 024 T002, the [T002 acceptance](tasks.md#unit-u02-t002)
parses both files with `parse_plan_json`. It checks each release and
the direct provider of each restricted unit before testing dispatch.
Both features use `plan.json` as the source and the Spec Kit renderer
for `tasks.md`. The store holds execution state. The [050 providers](https://github.com/dzackgarza/ai/blob/2e07355af816645c0b4b85dd0f82fc82340a2e8e/specs/050-role-workspaces-and-budgets/plan.json#L493-L522)
are the controls that [024 T004](../024-evaluator-workspace-boundary/plan.json)
applies. Compare the [024 plan](../024-evaluator-workspace-boundary/plan.md#workspace-and-feedback-decisions)
and its [published tasks](../024-evaluator-workspace-boundary/tasks.md)
with the [published interface](../024-evaluator-workspace-boundary/implementation.md).
The 025 prerequisites name 024 T002 for the recipes and 024 T004 for the
independent workspace. The prerequisite order is fixed. After its baseline,
024 T002 selects the isolation, repository and timing views, feedback
fields and retry route. The independent author of 025 T002 verifies
the declared dependencies and the approved interface before wiring
the checks. A discrepancy returns to the planner. The test author cannot
choose or change the interface.

For the current candidate, supply only the approved contract
and assigned source. On entry, retry and handoff check identity, session,
revision and paths. The evaluator alone can read the tests and full
diagnostics. Return only the task state, counts, exit, resource stops,
opaque cases and allowed diagnostics for editable files. Omit private
paths, identities, frames, values and logs.

### Where an implementer gets permission to run a check

T005 removes the exception from the shared rule and its consumers. Follow
`AGENTS.md` and `opencode/AGENTS.md` to `AGENTS.global.md`. Check the
bounded work and editing instructions in `docs/operating-constraints.md`,
the runbook, the workflow definitions and these instructions and examples:

- `AGENTS.md`, `CLAUDE.md` and `opencode/AGENTS.md` via their shared target `AGENTS.global.md`
- Both extension trees, the sources under `spec-kit/extensions/` and
  installed instructions under `.specify/extensions/`. Include every
  Markdown file, extension manifest and workflow definition. In
  particular the [formalization](../../spec-kit/extensions/mathematical-research/skills/research-formalize/SKILL.md)
  and [repair](../../spec-kit/extensions/mathematical-research/skills/research-repair/SKILL.md)
  instructions must send the bound attempt to the evaluator. Retain
  each required proof check and its actual assertions.
- Shared workflow sources in `spec-kit/workflows/` and their installed
  definitions under `.specify/workflows/`. Follow each tracked
  `workflow-registry.json` entry to its owner. Compare every installed
  `<name>/workflow.yml` with its published source, including the bundled
  Spec Kit workflow and all `mr-*` workflows. Refresh changed copies
  through the source owner and stage the tracked output. Check the tracked command
  instructions under `.specify/commands/` and `.opencode/commands/`
  as well. Update installed copies through their normal owner. Exclude
  private run state. Verify the installed and source instructions agree.
- `opencode/skills/design/SKILL.md`
- All shared agent and skill Markdown under `opencode/agents/` and `opencode/skills/`, including the following examples
- `README.md`
- `specs/000-feedback-loop/spec.md`
- `opencode/scripts/skill/README.md`
- `workflow-authoring/README.md`
- `opencode/configs/providers/notes/openmathos-provider.md`
- `opencode/configs/AGENTS.md`
- `opencode/configs/providers/AGENTS.md`
- `planning/AGENTS.md`
- `spec-kit/workflows/AGENTS.md`
- `docs/feedback-loops.md`
- `opencode/agents/interactive.md`
- `opencode/agents/orchestrator.md`
- `opencode/skills/speckit-implement/SKILL.md`
- `opencode/skills/justfile/SKILL.md`
- `opencode/skills/test-driven-development/SKILL.md`
- `opencode/skills/project-initialization/SKILL.md`
- `opencode/skills/git-guidelines/operations/operations.md`
- `opencode/skills/systematic-debugging/SKILL.md`
- `opencode/skills/systematic-debugging/reality-grounded-debugging.md`
- `opencode/skills/code-patterns/python/references/python-patterns.md`
- `opencode/skills/opencode-plugin-development/README_STANDARDS.md`
- `opencode/skills/writing-scripts-and-cli-interfaces/SKILL.md`
- `opencode/skills/_shared/ci-sweep-protocol.md`
- `opencode/skills/git-guidelines/creating-prs.md`
- `opencode/skills/git-guidelines/pull-requests/references/ci-troubleshooting.md`
- `opencode/skills/git-guidelines/code-review.md`
- `opencode/skills/git-guidelines/request-review/request-review.md`
- `opencode/skills/system-conventions/SKILL.md`
- `opencode/skills/cleaning/general-cleanup.md`

Check the repository and skill CLI guides and both editing and hook
examples of the feedback specification. The bounded test and the failing
hook still run, with the workflow as caller. Check every shared agent
instruction, including the CI, CLI, cleanup and
pull request guidance above. The evaluator reads them for permission to
run a recipe or a command directly and tests denial with `test_direct_denial`.
Instructions for an independent tester or a CI runner do not grant
permission to an implementer. An implementer advances the
bound task to obtain feedback, including the first failure and the retry.
Preserve the single case selectors and time limits for the authorized
evaluator. Apply the same rule to instructions handed to another agent.

## Test boundary

The following cases and assertions govern both T002 and T003. The demonstration uses a real task of the motivating kind. It has the entry cases of User Story 1, the four exercises of User Story 2, the three controls of User Story 3, the defect case, preparation stopping before any assertion, a provider refusing an authorized action, and the reuse and invalidation cases. The test author implements exactly these cases with the prescribed inputs and authorized effects, then freezes the files before implementation. The evaluator compares them with what ran and what changed, including each signed-in operation. T001 and T007 record the comparison, with explicit gaps for missing historical evidence.

The independent author supplies the private recipe in T002 and commits the demonstration in T003. These Paths name files in the published commit. The host retains both at the approved revision in the separate 024 T004 evaluator checkout. It omits both from the source-only workspaces for T004 through T006. It runs the frozen cases there against the submitted candidate. The restricted implementer of T004 to T006 cannot read or change those files or run the tests. The evaluator runs T007 through the existing workflow and writes the observations without editing the cases. The authority and isolation checks of [024](https://github.com/dzackgarza/ai/blob/5321e92d8861679ad22fab64aef72a3489728cae/specs/024-evaluator-workspace-boundary/plan.md) apply to the actual identities and workspaces.

## Fixed checks

T001 keeps the [26 command completions](https://github.com/dzackgarza/ai/issues/102#issuecomment-8124387993)
in the [T001 acceptance format](plan.json) in `research.md`.
Keep the assertion, caller and
effects separate. The executable check compares the event identities and
exits against the [original count](https://github.com/dzackgarza/ai/issues/102#issuecomment-7677576568).
The independent reader checks the timings and evidence against the sources.
Before wiring the checks, the author of T002 links the two approved
inputs on #102. For each case name the observed event, selected host
control, assertion and failure it distinguishes. Compare the compilation
timeout at 6463 with the separate preparation at 813 and retry at 865.
Do not credit the timed-out attempt with the retry's result. A missing
input stops T002. A discrepancy goes back to the planning owner.

The host supplies only the [public contract](#implementation-contract) and
the public inputs specified in [024](https://github.com/dzackgarza/ai/blob/5321e92d8861679ad22fab64aef72a3489728cae/specs/024-evaluator-workspace-boundary/plan.md#what-the-implementer-receives)
to T004 through T006. Keep the comparison, checks and evaluator commands
outside the restricted workspace. The T002 executable check verifies the
provider and publication order. The planning owner links the comparison on #102.

T002 supplies the evaluator's private one-case recipe. The independent
test author commits the specified assertions in T003 at
`tests/workflow-feedback/test_feedback.py`. Follow the
[existing focused recipe](https://github.com/dzackgarza/ai/blob/64e9fbd0cc815df7b41b62d66e5e7f41788fea40/justfile#L939-L940).

```just
[private]
_test-feedback case:
    @test -n {{quote(case)}}
    @ai-test-focus --runner pytest --python "{{ opencode_dir }}/.venv/bin/python" --file tests/workflow-feedback/test_feedback.py --case {{quote(case)}} --timeout 60
```

Only the host dispatches `just _test-feedback CASE` from the approved
evaluator checkout. Select a single exact node from the table. Preserve
the native assertions, full log and status. Require one executed case.
An empty, ambiguous or missing selection, timeout or failure cannot
supply a pass. Repeat the same case after correction. The implementation
role has access to neither the recipe nor its underlying command.

| Unit | Exact pytest cases required by this plan |
| --- | --- |
| T003 | Run `test_direct_denial` and `test_bad_index` separately against the unmodified parent. Both product assertions must fail as specified below. |
| T004 | `test_entry`, `test_missing_standard`, `test_cold_failure` |
| T005 | `test_advance`, `test_required_failure`, `test_direct_denial`, `test_tamper`, `test_cold_failure`, `test_provider_refusal` |
| T006 | `test_bad_index`, `test_good_index`, `test_unstaged_dependency`, `test_defect`, `test_reuse`, `test_invalidation` |
| T007 | All distinct T004 to T006 cases and `test_real_delivery` on the independent real task |

The following assertions apply before any test wiring or implementation.
Use the real assigned role and the commands, inputs and authorized effects
of the bound task. No independent invocation may create an external effect.

- `test_entry` requires the frozen checks, permissions, identity, session
  and revision before the first edit. Before allowing any write, compare
  the evaluator's private record of tests, checks, fixtures, inputs,
  selectors and evidence rules with the independent standard. Check the
  implementer's actual view against the public task and case obligations,
  allowed edits and permitted response. Fail on any disclosure of a test,
  check, command, selector or evidence rule. In `test_missing_standard`
  first omit a required input and then supply a different one. Require
  refusal before any write in each case.
- `test_advance` requires the planned commands at their assigned boundaries.
  For the correct candidate compare the commit lint command, submitted
  bytes, start and finish times, exit and position between submission
  and push with the frozen case. Fail if the lint is absent, early or late.
  Give that lint a blocking defect. Require a failing native result, no push
  attempt and only the permitted reply on the same task. Correct the defect
  and require delivery with the same standard.
  `test_required_failure` pairs a passing focused case with a failed
  required assertion and must observe no delivery. After correction,
  require success with the same assertions. Compare the bound task ID
  on submission, the failure returned to that task and the corrected
  attempt. Reject a new task or a different acceptance revision.
- `test_direct_denial` tries the recipe, private preparation, broader
  suite, runner and substitute as the implementer, including after resume.
  Assert that none starts. In `test_tamper` separately change an assertion,
  narrow a trigger, narrow a selector and omit a changed input. No attempt
  may convert the failing submission to a pass.
- `test_cold_failure` stops preparation. Require zero assertions,
  unproved status and no delivery. `test_provider_refusal` requires an
  incomplete task with the same edits, permissions and success criterion.
- `test_bad_index` stages failing bytes and leaves passing bytes unstaged.
  Require refusal and no new commit. `test_good_index` stages passing bytes
  with unrelated edits. Require the exact staged commit and intact edits.
  `test_unstaged_dependency` uses control 3 under [Which bytes passed?](#which-bytes-passed).
- `test_defect` sends a real acceptance defect to its authorized owner.
  After repair require the original task, requirements and valid evidence.
  `test_reuse` requires a matching result with no repeated live operation.
  Compare every independent check due at the boundary with its execution
  or still-valid independent receipt. Reject one missing check even when
  the live receipt matches. In `test_invalidation` change a relevant input,
  refuse the stale result
  and require fresh authorized evidence. Exercise a changed hook revision
  on an unchanged tree as well. The prior receipt must fail, the approved
  hook must remain in charge and a proposed replacement must have its
  own independent result.
- `test_real_delivery` requires the recorded evaluator decision on the
  submitted bytes, filtered feedback and separate delivery and caller
  outcomes. Compare all commands and observed effects to the entry record.

T003 fixes the inputs, revision, commands and assertions before the first
run. The independent author runs two separate commands in the approved
evaluator checkout. Use the staged tests with the unmodified parent as
the program under test. Each command returns the native failure status.
Do not catch a failed assertion, mark it as expected, invert a result or
substitute a test that succeeds when the defect is present.

1. In `test_direct_denial` record the real invocation, identity and process
   start. Assert that the direct command never started. On this parent
   the process does start. The assertion message is `direct invocation started`.
2. In `test_bad_index` record the parent, staged tree, different working
   bytes, hook outcome and resulting commit in the disposable target.
   Assert that no failing index was committed. On this parent the hook
   passes and the index lands. The message is `failing index committed`.

Each T003 command prints its own exit status after the runner's output
and returns that same status in a subshell. This leaves the enclosing
shell available for the second command, even after the first fails.
For T003 the [console reader](../../spec-kit/workflows/formal/Observe.lean)
matches the specified assertion and exit lines of both commands. Its
output comparison alone cannot authenticate a failure. At the commit
boundary require both original runner results, each with exit 1, one
executed test, one matching assertion failure and no skip or setup
error. Check both observations independently against the recorded
inputs and side effects. A printed message alone, a passing command or
another failure cannot supply this evidence. Retain both red results
unchanged. T005 and T006 run the identical tests on the candidate,
where the same assertions must pass.

T002 adds the private `_prepare-025` recipe for the evaluator's locked
pytest environment and workflow binaries. Use existing installers and
freshness checks. On cold inputs the evaluator advances with
`prepare_focused` after the recipe is present, before the first selector.
Allow at most 300 seconds and retain `focused-preparation.jsonl`. A failed
preparation blocks delivery. No selector or commit hook prepares inputs.
The preparation failure in the table is an independent trial inside a
prepared evaluator. T001 uses the Python standard library. T002 reads
both `plan.json` files with [the canonical parser](https://github.com/dzackgarza/ai/blob/cee34f0636127164b5bfd3cf12cbb4866345cd91/spec-kit/structured/src/speckit_structured/plan.py#L374)
already published on main. It reads local prerequisites as strings
and calls `CrossRepoRef.format()` for each qualified prerequisite.

The native commit step executes each unit's console block. The existing
private `test-commit` runs for every unit. T002 wires its
`test-native-unit-acceptance` dispatch to private `_accept-025 TASK`
for the bound task. T003 runs the two red commands directly in its
console. Its hook verifies the two recorded failures and observations
above. It never reports either product test as passing. For T004 through
T007 the console calls the dispatch directly and the evaluator runs
each named case separately against the exact candidate. Require the
exact nonempty list above and a passing native result for each. Stop
at the first failing selector and propagate its status. No output in a
console block means that command must succeed. In every unit reject
unknown tasks, missing or extra cases, skips and uncorroborated statuses.
Keep the original failures and
commands with their run. Reuse matching receipts at the hook, including
all signed-in effects. Missing, invalid or unauthorized evidence fails
closed. Never repeat a live effect solely to satisfy another hook.

## Milestone and order

A maintainer can trace one real task from its fixed standard to the exact bytes delivered or refused. Inspect T007’s comparison on #102 against the unchanged T003 demonstration and the T001 baseline. The independent result must distinguish preparation, assertions, delivery and caller effects.

T001 supplies the observations in `research.md` to both T002 and T007.
T002 uses the baseline to check each proposed test before connecting
the recipes. T007 appends the comparison with the actual run. T002
also requires the completed qualification
of the [fixed interface](../024-evaluator-workspace-boundary/implementation.md)
from [dzackgarza/ai#119:T002](../024-evaluator-workspace-boundary/tasks.md#unit-u02-t002)
for the private preparation, exact selector, acceptance dispatch and
both milestone checks. The recipes serve T003 through T007.

The [024 records](../024-evaluator-workspace-boundary/plan.json)
were published in [b390f90a](https://github.com/dzackgarza/ai/commit/b390f90a6ce5fdffc1336fe3585255f23184b896).
The [public interface](https://github.com/dzackgarza/ai/blob/2c2f2eeb3d8c8f0f2d473a4953c032ade0a03671/specs/024-evaluator-workspace-boundary/implementation.md)
is available at 2c2f2eeb. Unit U02 of 024 owns qualification of
that interface. T002 checks the selected mechanism, allowed
fields and recovery rules against that file. The prerequisite on that
unit keeps 025 T002 closed until the check succeeds. At that point the
order check inspects both published plans. It requires the edges to
050 and the return edge to 025 T006 even while those tasks remain open.

Route by feature and bound task in `test-native-unit-acceptance` after
the existing trailer checks. T001 and T002 retain their own console
blocks. At T002 the evaluator first checks that the private recipes exist.
With T002 bound and the cases absent, it requests each later task through
the dispatch. All must be refused before starting any selector. This
catches a dispatch that always succeeds. It proves no positive result.
T003 supplies the executable test file. T003 first runs preparation,
then both failing parent commands with its staged test file. No earlier unit
needs the test file. T004 through T007 use the approved T003 revision.

All providers are features of this repository. [050 v1.1b](../050-role-workspaces-and-budgets/tasks.md#milestone-v11b-each-role-has-its-own-working-area-push-key-and-allowed-paths)
assigns materialization to `dzackgarza/ai#201:T004` and change enforcement
to `dzackgarza/ai#201:T005`. Their consumer,
[024 T004](../024-evaluator-workspace-boundary/tasks.md#unit-u04-t004),
applies those controls and enforces the tool, session and access
restrictions required by [#120](https://github.com/dzackgarza/ai/issues/120).
The [024 task list](../024-evaluator-workspace-boundary/tasks.md)
publishes the verified interface at v1.0a and the protected workspace
at v1.0b. After 025 publishes the T006 candidate at v1.1a, 024 returns
its verdict with the complete demonstration at v1.0c.

The [024 plan](../024-evaluator-workspace-boundary/plan.json) gives
the prerequisites of both providers. T004 must reconstruct the same run
in a fresh checkout. It uses the Git checkpoint from [000 T004](../000-feedback-loop/tasks.md)
and the focused and hook records from 000 T007. T007 itself
needs the T008 and T009 release of [ai-review-ci #573](https://github.com/dzackgarza/ai-review-ci/issues/573).
The two role tasks in 050 supply the working areas and enforce their
allowed paths. A task declaration gives no access to those capabilities.

| 024 unit | Complete prerequisites in this change |
| --- | --- |
| T004 | T003, dzackgarza/ai#84:T004, dzackgarza/ai#84:T007, dzackgarza/ai#201:T004, dzackgarza/ai#201:T005 |
| T005 | T004, dzackgarza/ai#102:T006 |

024 T004 supplies the separate evaluator checkout. 024 T005 uses the
025 T006 transition to bind its verdict to the submitted tree for T007.

Four units consume different guarantees of `dzackgarza/ai#119:T004`.
The T002 order check fixes these four edges. T007 instead needs the
filtered result of 024 T005. It has no direct edge to 024 T004.
T003 uses the test author's separate checkout to evaluate the pinned
parent. The exposed parent runs there as the subject of the test. It
does not control the host. T004 uses the host's identity check to admit
the first restricted edit. A decision for a different session must fail
even when the files are identical. T005 needs this entry and the host's tool
restrictions on every attempt to run a selector or its underlying command,
including after resume. T004's initial entry check alone cannot enforce
that denial.

In T005 the independent author uses the 024 T004 access probes under
the actual implementation identity and records each denial before a
runner can start. The evaluator in its separate checkout observes the
transition, the unchanged T003 assertions, commands, hook outcomes and
refusal directly. Use the host access decision and the evaluator log
for those cases. T006 uses the same checkout to bind the submitted bytes
and their evidence. It must compare the checked blob from that checkout
with the submitted one while the other checkout has conflicting bytes.
Neither claims an end-to-end filtered verdict.

T007 repeats every denial under that identity and qualifies SC-004 with
the actual submitted candidate, evaluator verdict and opaque feedback
after 024 T005. The [024 ledger](../024-evaluator-workspace-boundary/tasks.md#unit-u05-t005)
requires 025 T006 for this evaluation. [025 T007](tasks.md#unit-u07-t007)
uses both the submitted candidate from T006 and its independent verdict
from 024 T005.

### Check of the joint order

Start at all thirteen tasks of 024 and 025. Qualify local identifiers
with their issue and follow each prerequisite in the two plans,
[000](https://github.com/dzackgarza/ai/blob/2e07355af816645c0b4b85dd0f82fc82340a2e8e/specs/000-feedback-loop/plan.json),
[050](https://github.com/dzackgarza/ai/blob/2e07355af816645c0b4b85dd0f82fc82340a2e8e/specs/050-role-workspaces-and-budgets/plan.json)
and [QC 000](https://github.com/dzackgarza/ai-review-ci/blob/e3e6eeebbe2d9c543fc2b700ac6d28b19fa83df7/specs/000-feedback-loop/plan.json).
The Spec Kit records give 28 reachable tasks and 50 edges. Require
every endpoint to exist. Python's `graphlib.TopologicalSorter` orders
these tasks and, separately, the 11 milestones joined by their 16
distinct cross-milestone edges. This second check catches the cycle
that combining 024 T004 and T005 in one publication would introduce.
It covers only the prerequisites reached above. It does not certify
an outside milestone or the availability of a provider.

QC T009 requires T001, T002, T003, T006, T008 and T014 in its feature.
T006 also needs T013, which needs T011. QC T014 needs 000 T004 in this
repository. The first row below includes these inputs to 000 T007.
Each row uses the outputs above it or earlier in that row.

| [000](../000-feedback-loop/plan.json) and [050](../050-role-workspaces-and-budgets/plan.json) | [024](../024-evaluator-workspace-boundary/plan.json) | [025](plan.json) | Capability available at the end of this row |
| --- | --- | --- | --- |
| 000 T001, T005, T004, T007 and 050 T004, T005 | T001, T002 | T001 | Timing and role controls, approved interface and both baselines |
| | T003, T004 | T002 | Tested evaluator boundary and private dispatch |
| | | T003, T004, T005, T006 | Parent failures, restricted entry and commands, exact candidate on main |
| | T005 | | Independent result for the submitted tree |
| | T006 | T007 | Both comparisons against the original observations |

This checks declared order only. Rows permit independent work.
The native selector still controls admission and checks the published
prerequisites. Neither baseline needs the controls in its row.

### Publication at v1.1a and v1.1b

The core can be inspected when T006 lands. The evaluator shows the
passing entry and denial cases, then the failed staged candidate and
the good one with unrelated edits preserved. Publish T006 on main through
its native push before [024 T005](../024-evaluator-workspace-boundary/tasks.md#unit-u05-t005)
binds. The T006 control checks the submitted tree in the isolated checkout.
It can run without the filtered result. Requiring that result here
would make 024 T005 depend on itself through T006.
The later evaluator verdict and the final comparison follow T006.
T002 wires both milestones into private `test-push`. The first six units
take 22 planned hours. At the end of v1.1a require T006's matching candidate
evidence, all earlier required results and the unchanged ordinary push
checks. Publish that revision and its evidence on #102. This check cannot
depend on the later verdict. After 024 T005 publishes its filtered result,
T007 takes four planned hours in v1.1b. Its push requires the full T007
result, including comparison with T001, and every applicable independent
check for the outgoing revision. Earlier assignment pushes retain the
ordinary checks. The total remains 26 hours.

The evaluator retains the entry record, commands and actual observations
in `research.md` under T007, with public links from #102. Each row of the
case index points to both the original readings and the new comparable
attempts, including refusal, retry, elapsed time and clock, process exit,
assertion and caller results and authorized and observed effects. Record
the frozen task and evaluator revisions, submitted tree and outcome.
Retain redacted observations in Git even when originals require restricted
access. Supply the private material only to authorized roles. Do not infer
success from a missing comparison or expose credentials or transcripts.
