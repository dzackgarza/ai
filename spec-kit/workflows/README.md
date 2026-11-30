# Shared autonomous Spec Kit workflow

`owner-sdd.yml` is the single shared native Spec Kit graph for authorized
work. Spec Kit owns its run, immutable definition, transitions, stage results
and resume state. Existing issues, feature artifacts and assignment handoffs
own the substantive requirements and evidence. This is neither another task
tracker nor an agent launcher.

Install with `just install-speckit-flow` in the shared AI repository
(also part of `just install`). Run from any initialized Spec Kit project
(or set Spec Kit's `SPECIFY_INIT_DIR`). The global command uses the installed
`specify` CLI and shared YAML, without copying a workflow into each repository.
Native gates are machine checkpoints: the already executing agent performs
the stage, records its result, and advances. They are not prompts for a
human operator.

## Single entry point

```sh
speckit-flow start WORK_UNIT
speckit-flow next RUN_ID
speckit-flow advance RUN_ID OCCURRENCE_ID RESULT
speckit-flow list
```

An agent starts or resumes the workflow for its authorized assignment without
asking the owner to choose a mode. Use the canonical issue identity
(`owner/repo#123` or its GitHub URL), an existing feature path, or the stable
assignment identity in the existing workstream handoff. For a direct feature
request, use the actual request as the requirements source; find its existing
owner or use the current assignment identity. For itree-selected work, read
the issue, comments, and dependencies. A GitHub issue is a source of work,
not a type of work.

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
and deliver the requested result. Convergence or delivery findings return to
the applicable work, not to an unrelated feature-generation stage. The
exceptional native loop guard fails the run if exhausted without verified
delivery; no iteration count is acceptance evidence.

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
`SPECIFY_FEATURE_DIRECTORY` mechanism and preserve that directory identity.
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
