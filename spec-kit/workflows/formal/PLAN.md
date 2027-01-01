# Plan: executable, proved Lean for every workflow program

Owner: [#158](https://github.com/dzackgarza/ai/issues/158). Library choices and
their evidence: [docs/lean-workflow-programs.md](../../../docs/lean-workflow-programs.md).
Order of work: [port-order.dot](port-order.dot).

## Result

Every decision of a shared workflow is computed by a Lean function that has a
theorem in this directory. One executable, `flow`, built from this directory,
is the only program that the generated Spec Kit definitions, the timers and the
agents call. The Python programs named below no longer exist.

## Present state

Measured on `main` at `4e145ffe` by reading each program and each Lean
definition body. A decision point is a place where a program chooses an outcome.
SAME: a Lean definition computes the same decision. PARTIAL: a Lean definition
computes part of it. NONE: no Lean definition computes it. Counts depend on how
related checks are grouped; the effect share is an estimate from reading.

| Program | Lines | Points | SAME | PARTIAL | NONE | Effect and parsing |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `task_graph.py` | 223 | 30 | 2 | 12 | 16 | 35% |
| `disk.py` | 128 | 9 | 0 | 1 | 8 | 85% |
| `scripts/openmath-lanes` | 154 | 12 | 0 | 3 | 9 | 65% |
| `hourly-implementation.py` | 189 | 22 | 1 | 4 | 17 | 45% |
| `research-review.py` | 750 | 43 | 1 | 21 | 21 | 50% |
| `scripts/systemic_investigation.py` | 980 | 15 | 0 | 6 | 9 | 75% |
| `scripts/native_operations.py` | 1126 | 16 | 0 | 7 | 9 | 70% |
| `git-stage.py` | 2394 | 35 | 0 | 9 | 26 | 50% |
| `openmath-cycle.py` | 2325 | 38 | 4 | 18 | 16 | 30% |
| `scripts/openmath-cycle-reap` | 1094 | 15 | 0 | 6 | 9 | 80% |
| `scripts/repository-issue-cycle-reap` | 1425 | 21 | 0 | 3 | 18 | 65% |
| `scripts/speckit-flow` | 3328 | 69 | 5 | 19 | 45 | 50% |
| Total | 14116 | 325 | 13 | 109 | 203 | |

The table does not hold the programs of the review host in [clerk](../clerk).
They are ported. [ReviewQueue.lean](ReviewQueue.lean) is `flow review-queue`.
[ReviewRequest.lean](ReviewRequest.lean) is `flow review-request`, which the
queue starts for one request. [ReviewChat.lean](ReviewChat.lean) is
`flow review-chat`, the reader of one request.
[ReviewClients.lean](ReviewClients.lean) starts the clients of a reading;
`speckit-flow reviewer` calls it, and `flow reviewers` prints the capacity
of the host. The change listing of a follow-up review is
[ReviewChanges.lean](ReviewChanges.lean). The files `clerk/review-queue`,
`clerk/review-request` and `clerk/review-chat` are launchers of `flow`,
because the rules of sudo on the host name their installed paths. The two that
write files set the file mode mask first, and the programs refuse to start
without it. The cases are theorems and guards in
[ReviewQueueCases.lean](ReviewQueueCases.lean),
[ReviewChangesCases.lean](ReviewChangesCases.lean) and
[ReviewHostCases.lean](ReviewHostCases.lean). `just test-flow-cases` runs the
programs on a register, a published repository and the Sandbox Runtime on disk.

The Lean library reads neither the owner nor the mode of a file. The reader
therefore has one Bash process open every name and keep it open. `stat` reads
the facts of the open files through `/proc/self/fd`, and `cat` reads the
same open files. `ReviewChat.judge` decides on those facts, so the check and
the read are of one file. The time limit of a client is `timeout` with the
signal KILL on a program that leads its own session, and a lock is
`IO.FS.Handle.tryLock`.

[ReviewMaterial.lean](ReviewMaterial.lean) fetches the filed revision and classifies
the changed paths for the reader. The planning steps come from `Stage`.
The proofs cover the merge subject, generated paths and the feature boundary.

Consequences:

- The theorems of this directory cover 13 of 325 decisions as the programs
  compute them. The other decisions need Lean definitions that are extended or
  new, and theorems over them.
- The Lean models and the programs use different data. `Evidence.Commission`
  and the Python `RepairCommission` have no field-for-field match. The models
  must take the record types that the programs read and write.
- The 13 SAME decisions are `Ordered.orderedHead`, the four predicates that
  Lean emits as Python text, three `Management.allowed` cases,
  `Handoffs.intakeOnly` and `Management.supplied`.

Conflicts between the Lean models and the programs, to settle in the model before
the port of the program:

| Lean | Program | Conflict |
| --- | --- | --- |
| `Handoffs.mathDomains` | `MATHEMATICAL_DOMAINS` in `speckit-flow` and `research-review.py` | 8 entries against 6 |
| `Evidence.Verdict` | `research-review.py` routes | Four verdicts; the repair routes have no Lean type |

## Method

1. **Reduce first.** Delete duplicated and dead Python before any port, so that
   each decision is ported once. The cases that remain are in the next table.
2. **One model, real data.** Each decision becomes one Lean function over the
   typed records of the boundary. A PARTIAL definition is extended; a NONE
   decision gets a definition and a theorem that states its governing property.
   The abstract types that no program uses are removed.
3. **Pure decision, thin effect.** Each command reads its observations into typed
   records, calls one pure function and performs the effects that the result
   names. A failed observation is a value of the observation type, never an
   exception that ends the command.
4. **Keep the Spec Kit engine.** It still interprets the generated definitions and
   stores each run. Its shell steps call `flow`.
5. **Delete as you port.** A program is ported when its file is deleted and its
   callers use `flow`. No program runs in both languages after its unit lands.

Reductions that remain:

| Duplicate or dead code | Locations | Route |
| --- | --- | --- |
| Process, launch, descendant closure, automation stop | `openmath-cycle-reap`, `repository-issue-cycle-reap` | Ported: `Driver.lean` and `Reap.lean`. `Driver.lean` imports the option parser, the clock and the model name from `Reap.lean`. |
| Legacy migration for two hard-coded root sessions, about 460 lines | `repository-issue-cycle-reap` 886-1345 | Live code: `repository-issue-cycle.timer` waits for the `assert-migrated` receipt (`just` line 548). Delete it, unported, when that receipt exists. |
| Issue-URL parsing | `task_graph.py`, `git-stage.py`, `speckit-flow`, `hourly-implementation.py`, `openmath-cycle.py` | One Lean parser in phase 4. |
| Delegation-chain walk | `openmath-cycle.py` 338-368, `speckit-flow` | One Lean function in phase 5. |

Where two copies differ in behaviour, the Lean function takes the stricter
behaviour. The commission reader is the known case: `speckit-flow` checks schema
and digest, and `git-stage.py` checks only the digest because it runs without
pydantic.

## Phases

| Phase | Work | Acceptance |
| --- | --- | --- |
| 3. Decisions | `flow decide NAME` reads one JSON line and prints `{ok}` or `{error}`. It serves `ordered-head`, `authorized`, `delivered`, `can-resume`, `matches-epoch` and `account-cycle`; the Python callers reach them through `flow.py`. | No Lean definition emits Python text. |
| 4. Boundary | Typed records with derived JSON codecs for run state, lane index, commission, task document, operation contract and provider inventory. The Lean models take these records. | Each record decodes the fixtures under `scripts/tests/fixtures`; a malformed fixture gives a typed fault. The six conflicts above are settled. |
| 5. Programs | Port each program in the order of the graph. One program is one unit. Ported: `disk.py` (`Disk.lean`, `flow disk`); `hourly-implementation.py` (`Hourly.lean`, `flow hourly`); `scripts/openmath-lanes` (`Lanes.lean`, `flow lanes`); `task_graph.py` (`Tasks.lean`, `flow tasks`); `scripts/systemic_investigation.py` (`Contract.lean`, `Investigation.lean`, `flow investigation`). itree stays the reader of task documents and of the issue tree: `itree_records.py` prints its reading as JSON and decides nothing. A larger program moves one command at a time: the command and the code that only it uses leave the Python file in the commit that adds the Lean command, so each command exists in one language. Moved so far from `openmath-cycle.py`, all in `Orchestrator.lean`: `stop` (`flow orchestrator stop`); `answers` and the validation of answers (`flow orchestrator answers RUN [STEM]`). The confirmation of a receipt and the reconciliation of a pending command are the decisions `confirmed-receipt` and `reconciled`. `receipts` and `command-receipts` (`flow orchestrator receipts RUN`, `flow orchestrator command-receipts RUN`). `collect` (`Collect.lean`, `flow orchestrator collect RUN`), with the facts, the questions, the pending receipts and the recurring obstacles; the Python commands that remain ask the decisions `admitted-lane`, `research-holder`, `issue-slug` and `render`. `decide` and `check-effect` (`Decide.lean`, `flow orchestrator decide RUN`, `flow orchestrator check-effect RUN KEY`); `actions.sh` calls the Lean guard. `holds` and `compose` (`Holds.lean`). `dispatch` with the recovery delivery and the routed failure (`Dispatch.lean`). Still in Python: `receive-recovery` only. The worker host executes it, so it moves when `flow` is on that host. `receive-recovery` runs on the worker host and moves when `flow` is delivered there. Lean reads a JSON object in key order: a program that needs another order receives a list. A value from a wire record is blank by `Wire.blank`, which uses the whitespace set of Python `str.strip`. `Wire.lean` holds the JSON readers and the ordered check list that the ports share; `Hourly.locator` is the one parser of issue and pull-request URLs. | See below. |
| 6. Steps | `Shell.run : String` becomes a typed call of a `flow` command with typed arguments. `Instruction.code` keeps the command. | No definition holds a program string, a heredoc or a blob hash. |
| 7. Generator | Lean writes the definitions and the manifest; the Spec Kit parser check stays as one CI command. | `build.py` is deleted; the manifest has no `adapters` section. |
| 8. Monitor | `flow monitor` evaluates the bounded forms of the progress properties on the live record, from the `Replay` kernel. | The recorded history of 2026-12-12 to 2026-12-16 fails on its first violating cycle. |

Phase 7 is done. `build.py` is `flow workflows generate|check|verify|replay REPO` (`Generate.lean`, `Manifest.lean`). `Generate.catalog` and `Generate.extra` list the definition modules, and the generator refuses a list that differs from the files in `Definitions/` and `Extensions/`. The generated certificates are checked by `lean` as before. External tools do the formats: `yq` reads and writes YAML and reads `lakefile.toml`, `jq` formats the manifest, `sha256sum` gives the digests, and `bash -n` checks each shell step. A definition file whose content already equals the Lean document keeps its bytes; any other is written by `yq`. `scripts/tests/test_native_parser.py` is the Spec Kit parser check: it reads each generated file with the Spec Kit parser and compares it with the document that `flow workflows documents` prints. All 45 definitions passed it when every file was written by `yq`. `check.sh` builds `flow`, runs the generator, and runs that test.

Phase 8. `Monitor.lean` evaluates the bounded forms of the progress properties on the lane records. `collect` calls it in every cycle and writes the violations into `facts.json` under `monitor`; the capacity check of `coordinate-workstream` calls it in every wake of every workstream, on the newest cycle that has a lane record (`Coordinate.watched`). `flow orchestrator monitor RUN` prints the violations of a run, `flow monitor holds SNAPSHOT [TIME]` those of one `flow lanes` record, and `flow monitor stall BEFORE AFTER` compares two records.

| Property | Violation | Bound |
| --- | --- | --- |
| `dead_hold` | A lane in a stopped state (`Monitor.held`, with `stuck` and `unsettled`) is older than the bound, and no remedy moved within the bound. | `Monitor.bound`, 24 hours |
| `unchanged_hold` | A stopped lane is the same in the recorded cycles, and no remedy changed in that time. | `Monitor.repeats`, 12 cycles |
| `stalled_cycle` | The last cycle changed no lane, commissioned no remedy and recorded no owner decision. | 1 cycle |

A remedy names the run of the hold in its work unit, or is the run `prerequisite:OWNER:UNIT` of the same project for the unit of the hold. The issue states no value for the two bounds. They are choices of the sessions that wrote the monitor.

`Decide.supervised` adds the decision `monitor`, owned by `dzackgarza/ai`, for all violations. The decision does not depend on the actions of the cycle: a repository in which the cycle acts does not hide its violation (`violation_routed`, `supervision_keeps`). Its text names the `workflow-design` run of the graph and the remediation run of the obstacle. `flow account-cycle` reads the `state.json` of each run that the evidence names. `Cycle.account` accepts the result only if each violation has its `workflow-design` run and each hold also has its remediation run (`routed_each`). A run counts under the rule of the monitor: not finished, not blocked, updated within `Monitor.bound`, and for a remediation run in the project of the hold. A hold with a recorded owner pause needs no answer (`Cycle.reserved`). A run that did not move in the cycle answers a violation but is not progress. A wait for an active writer is not progress. `Cycle.conclude` fails a cycle without progress (`concluded_progress`). Its continuations are written first, so the next cycle has them, and the next start supersedes the failed cycle.

On the record of cycle 630ee5f7, run 899be072 (blocked 2026-12-12 12:23 UTC) first fails at 2026-12-13 13:00 UTC (`scripts/tests/test_monitor.py`). Open: the monitor has run on recorded data and in the orchestrator cases, not in a production cycle.

[DeadHold.tla](../openmath-cycle/DeadHold.tla) is the temporal model of a hold, its remedy and the monitor. `SuppressedDisk.cfg` encodes the disk rule of 2026-12-16, in which a blocked `disk-repair` run counted as the remedy of its own hold. `ExhaustionOnly.cfg` encodes the former successor rule, which admitted only an exhausted run. TLC gives a counterexample for each, and none for the present rules in `DeadHold.cfg`. The model separates the actions by owner: `Cycle` starts or supersedes a disk repair (`Collect.due`), and `Reassign` is the start of a successor by the holder of the lane, which `Successor.path` admits. `LaneMoves` and `LaneProgress` assume weak fairness of `Reassign`: a holder starts the successor that is admitted. No cycle action emits that start for an ordinary lane; `dead_hold` reports the lane when no holder does. The pass is daily: a repair that changed within 24 hours defers it, and an older one does not, whatever its state (`stopped_repair_due`). The pass does not supersede a repair that the owner paused (`Decide.admissible`).

`Coordinate.outcome` sends the coordination procedure to `workflow-design` in two cases: two consecutive wakes hold the same unmet commitment (`stuck_repeated`), or the last two wakes were unfulfilled and the later one adds no readable owner evidence (a wake that still runs is not counted) (`idle_repeats`).

## Successors, seals and intake

`Successor.path` is the total decision on a stopped run: `finished`, `running`, `resume`, `unblock` or `supersede`. An aborted run, an exhausted run, a run that was resumed twice without a completed step, and a block older than `Monitor.bound` admit a successor. `Successor.reassignment_total` proves that each stopped run reaches one. `SpeckitStart` uses it for each shared workflow, and `Generate.successors_admitted` proves that each shared definition has the input `supersedes`.

`Stage.close` seals a commission only if its delivery is the one that the checkout admits, so `Stage.admits` cannot refuse it later on that ground (`sealed_admissible`). `Stage.prepareFocused` reads the task list at `HEAD`, and a preparation step counts a landed unit as delivered (`preparation_delivers`).

`Intake.route` computes the `owner-sdd` route from the record `intake.json`. The author records observations and does not select a precedence. `Workflow.validate` refuses a shell step that branches, so a definition cannot hold a decision in shell text.

Acceptance for each program of phase 5:

- The file is deleted and no caller names it.
- Every decision point of the program is a call of a Lean function with a
  theorem; the theorem is cited in `Assurance.lean`, and the scope column of
  that requirement no longer assigns the decision to an adapter.
- Each historical failure of the program is a trace in `Regression.lean` that
  the command rejects. Known failures: an inventory timeout that stops every
  repository (180 wakes, 2026-12-20 to 22; `Lanes.inventory_required` states that no snapshot exists without the inventory, so the route of a wake with no snapshot belongs to the port of `openmath-cycle.py`); a push-check
  failure with no correction route (#193) and an empty checkpoint (#178) in
  `git-stage.py`; a cycle that completes with no lane advanced and a blocked
  remedy that suppresses itself (`openmath-cycle.py`); a successor that needs
  an unreachable exhaustion and a start that the commission check refuses (#175)
  in `speckit-flow`.
- The behaviour tests of the program run against `flow` and pass.

## Operation contracts

`Occurrence.lean` owns the decisions on a delegated operation (`initial`, `persistedDecision`, `migration`) and the seal of an operation contract; `flow occurrence` exposes them. `scripts/speckit-flow` sends its contract records to `flow occurrence` as JSON, and `scripts/tests/test_operation_contract.py` checks the records and decisions through that command.

## Repository issue cycle

`Reap.lean` is the repository issue cycle program: `flow reap OPERATION` with the operations `reap`, `wake`, `inventory-legacy`, `stop-dispatch-legacy`, `retire-legacy` and `assert-migrated`. It reads the OpenCode server through `curl`, and takes its decisions from `Occurrence.lean`. `scripts/repository-issue-cycle-reap` is a two-line shell launcher of it, because `dotfiles/systemd/repository-issue-cycle.service` and the tests name that path.

## OpenMath cycle driver

`Driver.lean` is the OpenMath cycle driver: `flow driver` drains the sessions that an earlier cycle left, and `flow driver wake` measures the fleet, starts the cycle session when the measurement is actionable, and posts the result to the cycle results issue. It holds the wake journal, the bounded commands with the process census, the fast-forward of the ai checkout, the meter decision and the publication. Its decisions are pure functions with theorems (`allowed_declared`, `unobserved_outstanding`, `held_outstanding`, `measured_fresh`, `drained_known`) and `#guard` cases in the same file; `scripts/tests/test_openmath_cycle_reap.py` runs the command against stand-in commands and a results issue with fixed data. External commands do the work that the Lean runtime has no call for: `git`, `curl`, `jq` (key order of a run record), `date` (ISO 8601 times), `stat`, `sync`, `kill` and `gh auth token`. `scripts/openmath-cycle-reap` is a two-line shell launcher of it, because the installed `openmath-cycle.service` and `scripts/install-delivered-source` name that path. The wake calls `Manifest.verify` on the production checkout.

## Git stage port

A unit can pause while it waits for a dependency or for its worker.
The old `hoursSince` counted all time since binding. It now converts
`Clock.used` to hours. `earlierHours` accounts for earlier attempts.
`Clock.read` reconstructs `Stage.Clock` from the binding. `Clock.millis`
converts decimal seconds or hours to milliseconds. `Clock.used` deducts
closed pauses from the time between binding and the current instant or the
start of the open pause. `Clock.frozen` proves that an open pause makes use
independent of the present time. `Clock.stop` preserves the first stop time.
`Clock.go` adds the interval to closed pauses and restarts the clock.
`Clock.continuous` proves that either operation preserves use at that instant.

`statusPaths` reads both names of a Git rename or copy. `lastActivity` takes
the latest evidence from the run, index and changed files. Under
`SpeckitLanes.locked`, `Clock.observe` reads that evidence before the command
can overwrite it. `SpeckitMain.step` handles command admission, evidence
and workflow state for block and unblock. It calls `Clock.observe` with
the command. That IO function skips the activity scan for an explicit block
or an already blocked clock. It passes the sampled times and command to
`Clock.transition`, which decides the change. `Clock.save` writes it. `Clock.idle_threshold` proves the hour
threshold for an active clock. `Clock.idle_resume` proves that only later
activity closes an idle pause and the interval ends at that activity.
`Clock.block_start` proves promotion retains the original stop time.
`Clock.block_resume` proves that only explicit unblock restarts a blocked unit.

`Clock.totalMillis` adds earlier work once. `Clock.tenths` rounds to tenths
of an hour. `bind` marks new budgets with `trailer_required`. The old
IO version of `budgetTrailer` now takes the instant as an argument.
`budgetLine` formats the milestone, used tenths and limit for both
`commitUnit` and existing delivery. `landedHours` checks the committed
value against this format and binding before `performWrites` opens
the ledger. Only historical bindings allow an absent line.
`Clock.usageAt` ends that interval at the earlier of the commit and
any open pause. `Clock.usage_active` proves agreement with nonnegative
active use at the commit. `Clock.usage_stopped` proves the corresponding
equality at the start of a pause spanning the commit. The row keeps
the original revision, even when recording resumes much later.

`Stage.lean` (`flow stage OPERATION`) is the Git stage program: the two Git guards, the commission guard, `bind`, `assign`, `admit-unit`, `validate-tasks`, `prepare-focused`, `stage-unit`, `commit` and `push` with the merge of the remote `main` and the replacement of a refused unit commit. `git-stage.py` only starts it, because frozen runs and the Git hooks name that path. `flow speckit` starts `flow stage` for `bind`, `assign`, `admit-unit` and `stage-unit`, and reads the task documents of another repository through `flow stage read task-documents`. `assign` takes the reading `assignment` of `itree_records.py` (slug, issue tree, pending closing pull requests, first ready work unit); that adapter stays Python because the itree library is Python.

`Tasks.lean` reads the prerequisites that name a task of another repository. `Tasks.mirror` keeps the bare, blob-less mirror of one branch under `SPECKIT_MIRRORS`, and `SpeckitOrder.owningFeature` uses it too. `Tasks.published` reads the task lists at the head of each mirror, pins that commit at `refs/speckit/published` with the time in `published-at`, and falls back to the pinned lists when a fetch fails. The decision is the pure `Tasks.publication` (`published`, `open` or `absent`), proved by `Tasks.publication_published`: a published prerequisite has a checked box in a list whose first line names its issue. `Tasks.validate` adds such a prerequisite as a node of no unit, so it stops only the unit that names it.

Proved in `Stage.lean`: a commission that admits a claim is pending, names the claimed workflow and this checkout, and has the delivery of this checkout (`admits_pending`, `admits_here`, `admits_delivery`); an accepted plan holds no milestone above 48 hours (`milestones_bounded`); a commit that passes the guards without a run and without the trivial declaration changes workflow definitions only (`ownPaths_definitions`).

The definitions call `"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow" stage OPERATION`. `git-stage.py` stays only as the path that frozen runs name (Frozen runs); `Stage.nativeSteps` reads both forms in a frozen definition.

## speckit-flow port

`Clock.idleSince` selects the start of an idle pause. `Clock.idle_visible`
proves exactly when it returns a timestamp. In IO, `OpenMath.Speckit.idleSince` in `SpeckitLanes.lean`
omits an absent instant and calls `isoTime` to format a present one.
`lane` in that module and `describe` in `SpeckitStart.lean` both call this function.
The latter also shows the current `budget_trailer` for a budgeted binding.

`scripts/speckit-flow` is a two-line shell launcher of `flow speckit ARGS`. The program is Lean, in the order of the retired Python file:

| Module | Content |
| --- | --- |
| `Proof.lean` | Statement and proof schemas on `Contract.Schema`, statement and proof bindings, Lean source export, publication checks, attempt count, reduction check, comparator call |
| `Table.lean` | Generated by `flow workflows generate`: the shared workflow names, public parameters, prose workflows, guarded steps, exhaustion steps |
| `SpeckitBase.lean` | Spec Kit engine calls, native-main preflight, guarded steps, delegation and corrective operation contracts, connector supervision |
| `SpeckitLanes.lean` | Lane index, refusal record, worktree reclaim, research bindings, correction authority, the run lock |
| `SpeckitOrder.lean` | Task-list and repository-order parsing, plan check, artifact ranges, recovery of a head run, the issue, feature and mathematical allocation decisions |
| `SpeckitAllocate.lean` | Local order at the receiving boundary, decomposition unit, run order, readiness of a repository, the `allocate` commands |
| `SpeckitStart.lean` | Run description, argument shapes, the `start` command |
| `SpeckitMain.lean` | The gate commands (`next`, `receive`, `advance`, `block`, `unblock`, `resume`), `bind`, `lanes`, `reclaim`, the proof commands, and `flow speckit read NAME` |

Proved: `Proof.checked_permitted` (an accepted reduction uses only permitted axioms), `Speckit.guarded_listed` (a guarded step is in the generated table of its workflow), `Speckit.correction_names_artifact` (a correction authority names one artifact unit).

The generator writes `Table.lean` where it wrote a section of the Python file; `Table.lean` is a generated section in the manifest and is not a hashed source. A change of a table therefore needs `just generate-workflows`, which builds `flow` again after it writes the table. The digest of a shared definition is not compiled: the program compares the definition file with its entry under `native` in `manifest.json` of the same tree, so the manifest is the one record of each generated definition.

The facts that a readiness decision reads (the `itree next` issue, the issue head, the owning feature, the acceptance comment, the plan check, the plan text, the artifacts) are a parameter of the decision. The commands read them from itree, gh and git. `flow speckit read readiness` takes them as JSON, and `test_ordered_allocator.py` states them there. `flow speckit read NAME` gives the other decisions that tests state directly: `allocate-check`, `require-local-order`, `assignment-error`, `correction-exact`, `artifact-head`, `decomposition-unit`, `research-binding`, `mathematical-action`, `construction-assignment`, `rejected-self-reference`, `held`, `require-native-main`, `check-reduction`.

Differences from the Python program: JSON output has sorted keys; an uncaught failure prints one line and no traceback; `allocations.json` has sorted keys.

`flow stage read` keeps one reading, `task-documents`, which the allocator calls in the repository it reads. `scripts/lean_actions.py` and `scripts/lean_statement.py` stay for the review helper blobs of frozen runs. `scripts/prepare-lean-statement` is `speckit-flow prepare-statement RUN` (`preparedStatement` in `Proof.lean`), which reads the project, module and proposition from the run's `bind-lean-statement` result. `allocate` calls `Review.authorize` for the signed allocation.

## Embedded programs

Phase 6 moves each Python program that a definition holds as a string to a `flow` command. Moved: the two compiler checks of `disk-repair` (`flow disk compilers PHASE RUN`; `Disk.kept_compilers` proves that an accepted second check found each compiler of the first), the authority step of `systemic-investigation` (`flow investigation authority RUN_DIRECTORY`). The six programs of `workflow-design` (`Design.lean`, `flow design authority|document|proposal|installed`); the command reads an installed definition through `yq -o=json` and gives the planned decision as JSON text, and `Design.studied_specs` proves that an accepted work unit names a feature under `specs/`. The eight programs of `coordinate-workstream` (`Coordinate.lean`, `flow coordinate portfolio|existing|usable|capacity|uptake|fulfilled`); proved there: an allocation that is ready and started is not open work (`started_ready_closed`), the owner of an evidence file is a directory under `.specify/workflows/runs` (`owner_in_runs`), and an established fulfilment has an evidence line and no fault (`established_evidence`). The three programs of `openmath-orchestrator` (`Returns.lean`, `flow orchestrator inspect-holds|check-dispatch|check-returns`); proved there: a return accepted as unchanged belongs to a blocked assignment (`unchanged_blocked`), and the recorded recovery decision is `intervened` exactly when a delivery was confirmed (`agrees_intervened`). The three programs of `research-plan` and `statement-construction` that loaded the former Python `speckit-flow` (`Proof.lean`, `speckit-flow construction-assignment|construction-publication|statement-constructions`); proved there: when no construction is reported missing, each assigned construction is among the checked ones (`uncovered_none`).

`scripts/install-delivered-source` is a launcher of `flow install delivered AUTHOR TARGET` (`Install.lean`). `flow install scoped` prints the paths that a scoped installation may write, and `flow install attributable AUTHOR RUN PUBLISHED` prints the commits of a run by path. Proved there: a scoped installation changes only listed paths (`scoped_member`), an accepted revision has 40 or 64 characters (`revised_length`), and a file whose mode did not change between base and accepted keeps its current mode (`mode_kept`). `openmath-cycle.py` is deleted: its last operation, the receipt of a staged recovery in a sibling worktree, is `flow orchestrator receive-recovery CHECKOUT RUN HOLDER DIGEST` (`Dispatch.receive`; `named_plain` proves that an accepted run name has no path separator). The state check of a preparation command is `flow orchestrator held STATE EXPECTED UNIT BLOCK`. Both run in the worker home, which therefore needs the built executable at `~/ai/spec-kit/workflows/formal/.lake/build/bin/flow`. The runtime of the mathematical-research extension, `spec-kit/extensions/mathematical-research/scripts/research.py` (744 lines), is `flow research packet|inspect|check|decision|finish ROOT` (`Research.lean`); ROOT is the installed extension directory. The 16 Python programs that its workflow definitions held as strings (6 in `Extension.lean`, 10 in `Extensions/`) are `flow research context NAME`. The command checks a contract, a result and a proof binding against the extension's JSON Schema files with the `jsonschema` command of the extension's `uv` project: the schema files stay the one statement of those formats, which the role documents link, and Lean has no validator for them. Proved there: an accepted scope name has 1 to 160 characters (`scopeChars_bounded`), a stage with no remaining allowance is unavailable (`spent_unavailable`), a favourable examination is a listed outcome or a reconstruction (`favorable_listed`), a reconstruction may read only kinds that a review may read (`blind_open`), and the attempt and direction contexts do not add the statement surface (`dropLast_surface`). The 46 sample inputs of the 16 context programs gave equal values in Python and in Lean before the Python was deleted. `ResearchSchema.lean` uses the installed JSON schemas directly for contracts, results and proof bindings. `scripts/openmath-disk-due` is `Collect.due`, which `collect` calls directly; the script is a launcher of `flow orchestrator disk-due SNAPSHOT`. Two projects whose disk measurements name the same roots are one machine and get one assignment. `stopped_idle` proves that a stopped state is not a state in progress. The count of the programs that remain is `rg -c PYTHON Definitions`.

## Frozen runs

A run executes the copy of its workflow definition that it froze at its start. A helper path that such a copy names must stay executable until every run that names it has ended. `scripts/systemic_investigation.py` is therefore a forwarder to `flow investigation`: the open systemic-investigation runs call that path. Before a helper is deleted, search the `workflow.yml` of every run directory that is not completed or aborted for its name.

## Contracts

`Contract.lean` holds each strict record as a `Schema` value. `check` refuses an unknown field, fills the stated defaults and returns the record in one normal form; `canonical` gives the bytes that the commission digest covers. A derived `FromJson` codec accepts unknown fields and cannot fill a literal default, so the records are schema values and not derived codecs.
## The review helper

`research-review.py` is `flow review` ([ResearchReview.lean](ResearchReview.lean)). The research definitions
(`research-plan`, `research-task`, `review`) call the installed binary, as every other workflow calls `flow`.
The allocator calls `Review.authorize` directly, which files the assignment with the clerk
([Register.lean](Register.lean)); this module holds no key. Proved there: a delivery review in a mathematical domain can
return only `accepted` or `repair` (`mathematical_delivery`), a judgement with no finding is `accepted`
(`routed_accepted`), and a judgement with a finding is `accepted` only if a policy names that route
(`routed_finding`).

Before this port each step read the helper from a Git blob that the definition recorded, so a frozen run always
executed the helper of its own definition. A compiled program cannot be read from a blob. A run of a current
definition now executes the installed helper, also after a later change of it. A frozen run of an older
definition keeps its recorded blob and is not affected; `scripts/lean_actions.py` and `scripts/lean_statement.py`
stay for those blobs, which import them. Two alternatives keep more of the old property at a cost: `flow review`
refuses a definition that records another source digest (each change of the helper then stops the open runs), or
one binary is built for each recorded digest (a build cache and a build from a past revision on each host).

The policy registry is still read from the Git blob that `policiesBlob` in
[ResearchReview.lean](ResearchReview.lean) records.

## Delivery of the executable

`flow` is the `lean_exe` target of [lakefile.toml](lakefile.toml). Each host builds it with
`lake build flow`: `just install-speckit-flow` on a development host, `scripts/production-sync`
on rack when the binary is absent or `formal/` changed, and [check.sh](check.sh) in CI before
its Python tests. A fixture that copies a partial tree links the binary at
`formal/.lake/build/bin/flow`.

One call of `flow decide` takes about 0.2 s, most of it start-up. A decision that a Python
loop calls once per lane stays slow until phase 5 moves the loop into Lean.

## Constraints

- The frozen definition and state of an existing run are not rewritten.
- No second runtime, no compatibility layer, no Python generated from Lean.
- A new dependency needs a row in the notes file with its evidence.
