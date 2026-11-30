# Shared autonomous Spec Kit workflow

`owner-sdd.yml` is the single shared native Spec Kit graph for authorized
work. Spec Kit owns its run, immutable definition, transitions, stage results
and resume state. Existing issues, feature artifacts and assignment handoffs
own the substantive requirements and evidence. This is neither another task
tracker nor an agent launcher.

## Mandatory scope and initialization

Every repository uses this workflow. Every authorized work assignment enters
through `speckit-flow` before carrying out the assigned work. This includes new and
existing features, bug repairs, research, refactoring, review and convergence
work, diagnosis, documentation, policy or configuration edits, and even a
one-line source correction. An assignment to update only one artifact still
uses the source route; it does not authorize product implementation. A pure
question without a work assignment requires an answer, not a workflow run.
No agent may decide that an assignment or repository is too small, unusual,
or insufficiently initialized to use Spec Kit.

Install the shared command with `just install-speckit-flow` in `~/ai`
(also part of `just install`). Run it from the owning project root or set
Spec Kit's `SPECIFY_INIT_DIR`. The global command uses the installed
`specify` CLI and shared YAML, without copying the owner-sdd graph into each
repository. If the project lacks native Spec Kit infrastructure, first
initialize it with the installed Specify CLI, following the Native Spec Kit
section of
[project-initialization](../../opencode/skills/project-initialization/SKILL.md).
For an existing checkout, preserve its files and instructions and use the
appropriate installed integration and noninteractive initialization. For a
harness without project-local slash commands, the native generic integration
accepts `--integration generic --integration-options="--commands-dir .specify/commands"`.
Execute the installed stage instructions in the current agent. Repair only
missing infrastructure in a partially initialized project. Never
reinitialize an existing feature or replace its governing artifacts. Initializing
Spec Kit is a prerequisite, not an exemption from the workflow or a mandate
to invent a feature, issue, separate plan, or unrelated repository setup.

Native gates are machine checkpoints: the already executing agent performs
the stage, records its result, and advances. They are not prompts for a
human operator.

## Global Frontier hooks

There is one shared Frontier extension and skill installation, owned by
`~/ai/spec-kit/extensions/frontier-simplify/`. The shared workflow executes
its command instructions at the matching stages, regardless of whether the
owning project has an extension registry. Do not install separate copies of
Frontier in each repository.

| Native stage | Required shared command |
| --- | --- |
| Before plan | `commands/speckit.frontier-simplify.plan.md` |
| After tasks | `commands/speckit.frontier-simplify.plan.md` |
| Before implement | `commands/speckit.frontier-simplify.audit.md` |
| Before converge | `commands/speckit.frontier-simplify.audit.md` |

Read and apply the command in the current agent; respect its stated scope.
These are instructions within existing stages, not extra gates. The final
contribution audit applies all relevant Frontier skills and test-guidelines.
Run other registered mandatory project hooks too. If an existing local
Frontier registration already executed the same shared instruction for
unchanged relevant inputs, reuse that result rather than running it twice.
Apply this rule also when resuming earlier immutable native runs.

On OpenMath OS, the team VM has project-specific writable homes and the
container-level home is not writable by project workers. From a math
repository run `just setup-openmath-os`. This delegates to the shared
AI repository's setup recipe, which installs the native CLI, workflow,
skill sources, GitHub CLI, issue-tree tool and QC tools once per accessible
worker home. Use the existing GitHub authorization; installation does not
create or export credentials.
When `just` itself is absent on a fresh worker, bootstrap with Git and Bash:

```sh
if [ ! -e "$HOME/ai/.git" ]; then
    git clone --depth 1 --single-branch --branch main https://github.com/dzackgarza/ai.git "$HOME/ai"
else
    git -C "$HOME/ai" pull --ff-only
fi
bash "$HOME/ai/scripts/setup-openmath-os"
```

This is the same implementation as the recipe. No root access, desktop
configuration or per-repository Frontier copy is needed. Read
`~/ai/AGENTS.global.md` and resolve required skills using `skill-cli`.
Verify the commands in the actual worker shell before starting the native
workflow. Missing installation is a prerequisite, not a bypass.

## Single entry point

```sh
speckit-flow start WORK_UNIT
speckit-flow next RUN_ID
speckit-flow advance RUN_ID OCCURRENCE_ID RESULT
speckit-flow list
```

For every assignment, start or recover the native run before doing the
assigned work. Read the returned gate or use `next`. Perform the complete
stage in the current agent, including its applicable skill, referenced
requirements, mandatory hooks, and actual verification; then advance only
with the evidence-backed result that the current occurrence permits. Repeat
for each stage selected by the native graph. The graph alone determines
ordering, branching, reuse of completed artifacts, and convergence. Do not
substitute a hand-picked sequence of Spec Kit commands, skip a required
stage, declare a gate complete on an assertion, or carry out work outside
the run. Missing setup, a small change, or an apparently successful test is
not a bypass. Follow the graph through verified delivery; genuine blockers
use its explicit blocked state and are resumed at the same stage.

The agent starts or resumes the workflow without asking the owner to choose
a mode. Use the canonical issue identity
(`owner/repo#123` or its GitHub URL), an existing feature path, or the stable
assignment identity in the existing workstream handoff. For a direct feature
request, use the actual request as the requirements source; find its existing
owner or use the current assignment identity. For itree-selected work, read
the issue, comments, and dependencies. A GitHub issue is a source of work,
not a type of work. An independent review has its own stable assignment
identity tied to the issue and exact reviewed result, rather than advancing
the implementation worker's run. Review-only authorization does not grant
permission to repair or publish the subject. The owning issue retains the actual requirements, plan,
tasks, progress, and evidence. Migrate earlier vault or tracker records at
their owner, preserving IDs, order, prerequisites, acceptance criteria, and
evidence before retiring the old tracker.

`start` reuses an existing run for the same identity, including a completed
run. GitHub issue URL and shorthand normalize to the same key. A new run
requires a genuinely new authorized work unit or revision (use its distinct
stable identity). Do not create a new run just because a conversation
ended. If multiple existing runs make identity ambiguous, inspect evidence
and select the authoritative run ID explicitly.

Intake classifies the actual requirements and current evidence:

| Intake result | Next stage and obligations |
| --- | --- |
| `feature` | Specify new requirements, then plan, checklist, tasks and analysis. |
| `revise` | Revise the existing specification in place, then update affected downstream artifacts. |
| `plan` | Complete missing/stale plan; reuse the valid spec. |
| `checklist` | Complete required requirements review; reuse valid spec and plan. |
| `tasks` | Complete missing/stale tasks; reuse valid preceding artifacts. |
| `analyze` | Analyze complete current feature artifacts. |
| `bug` | Reproduce the observed failure and commit its meaningful red regression before correction. Then establish the focused repair and acceptance plan. |
| `research` | Establish the research question, literature, definitions, and proof/verification obligations. |
| `source` | Perform the authorized source or artifact correction directly; no manufactured feature or implementation authorization. |
| `diagnose` | Reproduce and diagnose only; no repair or scope expansion. |

A reported defect or failed acceptance takes the bug route regardless of its
issue label; a mixed request retains every authorized requirement. Already
verified red evidence can be reused, and an already repaired defect requires
decisive evidence of the repair, not a manufactured failing test. The
unchanged regression must pass after the real fix. A direct text/policy
correction without a behavioral defect does not require an artificial red
test. A pure question is not an execution assignment, and a spec-only or
planning-only request does not authorize product implementation.

Feature analysis findings route to artifact repair and reanalysis. All
applicable routes execute their own substantive work, verify convergence,
review contribution alignment, and deliver the requested result. The native
loop is:

    execute -> converge -> audit-contribution -> deliver

A finding at convergence, contribution alignment, or delivery returns to
execution. In particular, functional convergence alone cannot reach delivery.
A successful audit of an earlier iteration does not authorize a later
iteration. The exceptional native loop guard fails the run if exhausted
without verified delivery; no iteration count is acceptance evidence.

## Contribution alignment

### Focused feedback and evidence reuse

Select one exact case or one small relevant file during implementation. Use the
repository's focused recipe with complete logs and a 60-second default process bound.
Plan any necessary slower scenario from its measured setup/runtime cost. Give each
worker the selector, process bound, one red and one post-fix run, log path, and explicit
build/install ownership. Inspect the first failure before another changed hypothesis.
File batches, regex unions, story loops, fan-out, and repeated flake trials are broader
campaigns, even if described as focused. Keep them in the explicit milestone/CI plan.

Every acceptance obligation must have valid evidence. Preserve evidence at its existing
owner while the tested code, tests, fixtures, configuration, dependencies, and required
environment remain unchanged. Record the command, exact selector, result/log and tested
inputs there; no separate evidence registry is needed. Review the actual diff to decide
which results a change invalidates. A new commit, chat turn, checkbox, unrelated prose,
or formatter change does not by itself require a rerun. A changed shared dependency can
invalidate several cases; rerun those affected cases and required final acceptance.

Preparation runs only when its real inputs change. Use development binaries and native
incremental builds for local proof; verify installed/release artifacts at the required
delivery boundary. Commit/push hooks run their declared bounded checks once and state
their scope. A syntax-only hook is not a behavioral test. Required complete acceptance
still runs at its specified milestone/CI boundary; reuse that result across workflow
stages when its inputs remain valid.

### Review procedure

This is an actual review of the complete contribution in the existing
convergence loop, not a new task tracker, user approval or process-only
checklist. It applies to every route, including source-only, bug repair and
research contributions.

1. At intake identify the actual starting revision, attributable changes,
   affected worktrees and pre-existing unrelated changes. Keep this evidence
   at the existing owner. At review inspect the entire attributable
   contribution, including its earlier commits, staged and unstaged changes,
   tests, documents, dependencies and generated results. Trace indirect
   affected behavior; include changed paths, old and new locations of moved
   files, and affected interfaces outside the original plan's file list.
2. Discover and read in full the applicable current constitution,
   contributing documents (including CONTRIBUTING.md and relevant
   directory-specific rules), global instructions, root and all applicable
   ancestor/nested AGENTS.md, and their required referenced policies or
   skills. Read the owning specification, plan, tasks, contracts,
   acceptance criteria, issue and owner instructions. Do not invent absent
   documents for a non-feature route or review unrelated work merely because
   it exists in the repository. Where a governing document is itself changed,
   review that change against the pre-change authority and explicit
   authorization.
3. Compare every applicable obligation against the actual contribution and
   resulting implementation, proofs, tests, documentation, and behavior.
   Check forbidden/unrequested changes, required positive and negative
   acceptance, existing tasks regardless of their checkbox, and required
   project checks. Passing CI alone is not semantic compliance. Use the
   repository's real authority and independent evidence (including live
   checks or mathematical justification when required). Reuse evidence
   already verified for unchanged relevant inputs and governing requirements rather
   than repeating identical checks. Apply the evidence rule above to each obligation.
   Before accepting this evidence, perform the following required skill-based
   reviews as part of the same checkpoint:

   - **Test quality:** Read `test-guidelines` in full and load its required
     policy-index and applicable references. Review every introduced, changed,
     moved, weakened or removed test, including fixtures, helpers and affected
     existing coverage. Judge each assertion against a nontrivial owned
     guarantee, real public/production boundary, representative input,
     independent oracle, and an actual defect it would detect. Reject mocks,
     masking, tautologies, helper-only proof, dependency-owned checks,
     content-free assertions and process meta-tests. For mathematical code
     use true mathematical assertions at the owner with independent
     mathematical evidence. Confirm real red/green regression evidence;
     retain the required proof burden when cleaning tests under the skill's
     cleanup procedure. Run the required real tests; no green count substitutes
     for audit of the tests themselves.
   - **Frontier:** Discover and read the current `frontier-*` skills; the shared
     installation currently includes `frontier-simplify`,
     `frontier-simplify-audit`, and `frontier-simplify-review`. Apply
     simplification to introduced plans, documents, tooling and checks;
     apply the audit's evidence-based machinery/churn analysis at its
     milestones or when work stalls, including newly introduced support
     machinery; apply the review's source-first defect/refutation/reproduction
     method and sibling checks to the contribution. Keep the existing
     authorization, required behavior, real tests and owner-selected
     infrastructure. Do not add an approval workflow, invent independent
     reviewers or bypass the actual optional PR runner's attempt limits.
     Exhaustion of a runner budget is not substantive convergence. Reuse
     evidence for unchanged relevant inputs from already executed extension hooks.

   Findings from either review are ordinary contribution findings: they
   must be corrected, not waived or reduced to a report. Missing required
   skills must be recovered from their owning source, not silently skipped.

4. For each actual violation or missing required evidence, identify the
   specific governing source, affected path/behavior, evidence and concrete
   correction. Record only actionable obligations at the existing owner;
   reuse an existing open task instead of duplicating it. Return
   `tasks_appended` for any unresolved violation. Execute the correction,
   then rerun convergence and this review. Do not change the rules, narrow
   the spec, weaken acceptance, or explain away a known violation to pass.
   Return `aligned` only after all applicable obligations are met, with
   concise evidence tied to the actual reviewed contribution.
5. Deliver only that reviewed contribution. If integration, hook,
   formatting, generated output, changed specifications or governing
   requirements alter the result, repeat the affected review and acceptance
   against the integrated result before declaring delivery. A new violation
   or stale required evidence returns to execution and then both convergence
   and alignment. Do not publish known nonconforming work or close an issue
   without verified delivery.

Existing native workflow runs retain their immutable graph. For a run started
before the explicit alignment checkpoint, perform this review during its
convergence and final delivery stages instead. Do not use a standalone
convergence invocation to bypass workflow routing. An explicitly requested
inspection-only review does not authorize implementation or delivery outside
the run. There is no routine owner permission to disregard a finding.

## Autonomous decisions and blockers

There is no mandatory interactive clarification stage. Resolve uncertainties
through actual source evidence, contracts, literature, and delegated
reversible decisions. The standalone interactive clarification skill remains
available for a specifically requested interactive session. A failing
requirements checklist calls for correction at its owner, not permission to
ignore the problem. Required hooks still execute within the authorized stage.

An indispensable decision reserved for the owner, or a genuinely unmet
external dependency, is a blocked state, not a successful stage. Persist the
specific evidence at the existing owner and run the command returned by
`next`:

```sh
speckit-flow block RUN_ID OCCURRENCE_ID owner 'Specific indispensable decision and evidence'
speckit-flow block RUN_ID OCCURRENCE_ID dependency 'Specific unmet prerequisite and evidence'
speckit-flow unblock RUN_ID OCCURRENCE_ID 'Evidence that the prerequisite was resolved'
```

Only unblock after the actual resolution; this reopens the same stage.
The wrapper reports the native run status plus an `execution_state`: ready,
blocked_owner, blocked_dependency, engine_paused, failed, running, created,
completed, or aborted. `list` exposes each work unit and its state so a
scheduler can select ready work instead of repeatedly prompting blocked
work. A blocked stage cannot advance. Failed or interrupted native steps can
be retried with `speckit-flow resume RUN_ID` when the native engine permits
resumption; no status is converted into a success verdict.

## Durable identity

Keep the returned run ID in the owning issue or existing workstream handoff.
Use the same project/worktree and run after conversation replacement. For
issue-owned local materialization use the established
`SPECIFY_FEATURE_DIRECTORY` mechanism with `SPECIFY_FEATURE_NO_PERSIST=1` and
preserve that directory identity throughout the run. Use the shared global Frontier hooks described above. Read the
current owning issue before recording a stage result and confirm the result at
its owner.
Native state lives under `.specify/workflows/runs/`; the installer excludes
native run state and the command lock from Git. Do not commit private inputs
or run logs.

`next` returns Spec Kit's exact gate, instruction, and occurrence ID
(including nested loop scope). `advance` validates that occurrence and its
permitted result, clears previous gate verdicts, and resumes the native
graph. Substantive stage results are assertions by the executing agent backed
by evidence in the owning artifacts, not an automatic proof from a checkbox.
Never submit a successful result merely to move the pipeline forward.
Do not call raw native resume with saved gate verdicts.

Native inspection remains available with `specify workflow status RUN_ID --json`
and `specify workflow definition RUN_ID --json`. The shared graph uses native
gate, conditional, and do-while primitives; the command stores no parallel
transition ledger. Blocker inputs are persisted in the same native run.

## Constitution defaults

A Spec Kit constitution should normally include:

- **Test tiers.** Focused feedback selects one case or one small file and should run in seconds,
  with a 60-second default process bound. Tier 1 contains the required core behavioral acceptance. Fix slow-feedback
  papercuts immediately. Higher tiers add evidence; tier N is the long tail of examples,
  permutations, edge cases, and weird combinations.
- **Test design.** Follow `test-guidelines` and the applicable code style skills, and keep
  rechecking tests against them as development goes. Test externally observable, end-to-end
  behaviour through real user stories. Minimize or remove mocks, unit tests of internals, and
  tests that poke internals to skip the path a user actually takes -- but keep the intended
  behavioural coverage through the real path. For mathematical libraries, test mathematical
  assertions through the public operations, at the owner of each operation.
- **Contribution lessons.** `CONTRIBUTING.md` is a record of lessons from past mistakes.
  Policies get stable alphanumeric IDs grouped by category. Each one covers a general class of
  contribution and, wherever possible, shows a concrete bad contribution next to its good
  replacement. E.g. `TEST001`: setting an internal completion flag and asserting it is set =>
  perform the user action and assert the resulting observable output.
- **Feedback cadence.** Keep builds, installs, live-service campaigns, full suites and corpus
  scans out of focused loops and checkpoint hooks. Prepare invalidated inputs explicitly;
  run required broader acceptance once at the planned milestone or in CI. Diagnose slow
  setup and retained failure output before rerunning. Repair expensive hooks at their owner.
- **Platform scope.** Multiple platforms only when explicitly requested.
- **Logging.** Detailed application logging from the start. Test runs produce durable logs
  you can review historically.
- **Timing history.** Record timing for every test and computation from day one -- setup,
  fixtures, construction, nested work. Keep the records durably and ship them with the repo.
  Include enough run, revision, environment, and input context to compare measurements.
- **Timing triage.** For any timing problem, measure first and keep a triage burndown table
  before optimizing anything: operation, cost per call, multiplicative factors, aggregate
  cost, priority, proposed remedy, remaining measured cost. Price work as cost per call times
  calls, examples, fixtures, repetitions, and every other real multiplier. Go after small
  costs that compound badly and costs that are objectively huge on their own. Pick work from
  this table, not from micro-optimization hunches.
- **Mathematical construction.** Constructing a mathematical object should be close to
  instant. Defer expensive computation until it's queried, unless an explicit flag asks for
  eager computation. Internal setup must not dominate computational cost; when it does, run
  timing triage.
