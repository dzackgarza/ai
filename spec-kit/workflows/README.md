# Shared Spec Kit workflow

`owner-sdd.yml` is the single shared native Spec Kit graph for an authorized
work unit. It is not a second task tracker or agent launcher. Spec Kit owns
the persisted run, definition, control flow, stage results and resume state.
The owning itree issue and feature artifacts own the substantive work.

Install the global command with `just install-speckit-flow` in the shared AI
repository (also part of `just install`). It uses the installed `specify` CLI
and the central YAML by absolute path, so it needs no copy or workflow
registry edit in each project. The installer excludes native run state and the
command lock from Git globally. Run from the root of an initialized Spec Kit
project (or set Spec Kit’s `SPECIFY_INIT_DIR`). An already active agent executes each stage itself; gate steps pause
the native engine and return the next instruction as JSON, rather than
spawning a CLI agent.

```sh
speckit-flow list
speckit-flow start 'https://github.com/OWNER/REPO/issues/123'
speckit-flow next RUN_ID
speckit-flow advance RUN_ID OCCURRENCE_ID RESULT
```

For a feature with a complete existing spec, plan, checklist and task list,
start with `--entry existing` to analyze those artifacts instead of replacing
them. Start only once for a work unit. Keep the native run ID with the existing
issue/workstream handoff, use the same project/worktree after conversation
replacement, and read the actual next stage. The work unit is the input to
every instruction. For issue-owned materialization use the established
`SPECIFY_FEATURE_DIRECTORY` mechanism. The native state stays under the
project's `.specify/workflows/runs/` and is not a new tracker; do not commit
private inputs, run logs or local lock files.

The graph runs specify, clarify, plan, checklist and tasks, then analyzes.
Analysis findings route to artifact repair and back to analysis. Implementation
routes to convergence. A finding appends real tasks and returns to
implementation. Only full convergence permits delivery. Delivery findings
also return to implementation; only verified delivery completes the run.
The engine requires a finite loop limit; the exceptional 1,000,000-iteration
guard fails the run if still unconverged and cannot mark work complete.

`next` reads Spec Kit's actual structured status, including the scope path and step ID, combined into a unique
occurrence ID even for nested repeated stages. `advance` validates the current occurrence
and result, clears previous gate verdicts and resumes the native run; do not
call raw resume with a saved verdict. Each result is the executing agent's
substantive assertion, not a proof inferred from a checkbox or a timer. A
blocked stage stays pending. `resume` retries a failed native engine step
without a stage verdict; it does not override a failed acceptance. The command
does not claim success from an interrupted or running engine process.

Native inspection remains available with `specify workflow status RUN_ID --json`
and `specify workflow definition RUN_ID --json`. The workflow uses documented
Spec Kit gate, conditional and do-while primitives. No independent transition
state is maintained by the command.
