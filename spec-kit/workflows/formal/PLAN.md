# Plan: executable, proved Lean for every workflow program

Owner: [#158](https://github.com/dzackgarza/ai/issues/158). Library choices and
their evidence: [docs/lean-workflow-programs.md](../../../docs/lean-workflow-programs.md).
Order of work: [port-order.dot](port-order.dot).

## Result

Every decision of a shared workflow is computed by a Lean function that has a
theorem in this directory. One executable, `flow`, built from this directory,
is the only program that the generated Spec Kit definitions, the timers and the
agents call. The Python programs named below no longer exist.

## Method

1. **Reuse the proved functions.** `Ordered`, `Recovery`, `Supervision`,
   `Evidence`, `Cycle`, `Discharge` and `System` already define the decisions
   as pure functions. The executable calls them. No decision is written twice.
2. **Pure decision, thin effect.** Each command reads its observations into typed
   records, calls one pure function and performs the effects that the result
   names. A failed observation is a value of the observation type, never an
   exception that ends the command.
3. **Keep the Spec Kit engine.** It still interprets the generated definitions and
   stores each run. Its shell steps call `flow`.
4. **Delete as you port.** A program is ported when its file is deleted and its
   callers use `flow`. No program runs in both languages after its unit lands.
5. **No transliteration.** Before a program is ported, its duplicated and dead
   logic is removed and its decisions are matched to existing Lean functions.
   Only decisions with no Lean counterpart get new definitions and theorems.

## Phases

| Phase | Work | Acceptance |
| --- | --- | --- |
| 1. Package | `lakefile.toml` with one library and the `flow` executable; `Cli` pinned. `just` recipes and CI call `lake build`. | `lake build` checks every module that `build.py` compiles today; the per-file loop in `build.py` is deleted. |
| 2. Decisions | `flow decide NAME` reads JSON and prints JSON for each function that Lean now emits as Python text. The Python callers call it. | `Ordered.python`, `Recovery.python`, `Supervision.python`, `Cycle.python`, `ordered_head.py` and the generated policy sections are deleted. The existing Python tests pass unchanged. |
| 3. Boundary | Typed records with derived JSON codecs for run state, lane index, commission, task document and provider inventory. | Each record decodes the fixtures under `scripts/tests/fixtures`; a malformed fixture gives a typed fault. |
| 4. Programs | Port each program in the order of the graph. One program is one unit. | See the next table. |
| 5. Steps | `Shell.run : String` becomes a typed call of a `flow` command with typed arguments. `Instruction.code` keeps the command. | No definition holds a program string, a heredoc or a blob hash. |
| 6. Generator | Lean writes the definitions and the manifest; the Spec Kit parser check stays as one CI command. | `build.py` is deleted; the manifest has no `adapters` section. |
| 7. Monitor | `flow monitor` evaluates the bounded forms of the progress properties on the live record, from the `Replay` kernel. | The recorded history of 2026-12-12 to 2026-12-16 fails on its first violating cycle. |

## Programs

| Program | Lines | Candidate Lean functions | Historical failure that becomes a rejected trace |
| --- | ---: | --- | --- |
| `task_graph.py` | 223 | `Ordered.Plan.valid`, `Ordered.amend` | A cyclic or reordered task document is accepted |
| `disk.py` | 128 | `Supervision.reclaimed` | A repair that frees no bytes is credited |
| `scripts/openmath-lanes` | 154 | `Supervision.observe`, `System` round | One inventory timeout stops every repository (180 wakes, 2026-12-20 to 22) |
| `research-review.py` | 750 | `Evidence.accept`, `Evidence.sealRun` | A verdict is reused for a changed request |
| `git-stage.py` | 2394 | `Ordered.submit`, `Evidence.authorize`, commission match | A push-check failure has no correction route (#193); an empty checkpoint commits nothing (#178) |
| `openmath-cycle.py` | 2325 | `Recovery`, `Cycle.accounted`, `Discharge.step` | A cycle completes with no lane advanced; a blocked remedy suppresses itself |
| `scripts/openmath-cycle-reap` | 1094 | `Supervision.decideAction`, `Supervision.advance` | A failed preflight leaves no owner; a stopped wake keeps descendants |
| `scripts/speckit-flow` | 3328 | `Ordered.next`, `Ordered.submit`, `Management`, `Handoffs` | A successor needs an exhaustion that cannot be reached; start and commission refuse each other (#175) |

The candidate functions are matched by name and subject; each match is confirmed
or replaced when its program is read for porting.

`scripts/repository-issue-cycle-reap`, `scripts/native_operations.py`,
`scripts/systemic_investigation.py` and `hourly-implementation.py` enter this
table after they are read; they are not yet classified.

Acceptance for each row:

- The file is deleted and no caller names it.
- Each decision in the command is a call of a function with a theorem; the
  theorem is cited in `Assurance.lean`, and the scope column of that requirement
  no longer assigns the decision to an adapter.
- The historical failure is a trace in `Regression.lean` that the command
  rejects.
- The behaviour tests of the program run against `flow` and pass.

## Constraints

- The frozen definition and state of an existing run are not rewritten.
- No second runtime, no compatibility layer, no Python generated from Lean.
- A new dependency needs a row in the notes file with its evidence.
