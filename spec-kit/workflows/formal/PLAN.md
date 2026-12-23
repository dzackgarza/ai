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
| `Ordered.amend` | `task_graph.py` `replacement` | `amend` keeps every pending duty; a decomposition must remove the replaced parent task, so `amend` refuses it |
| `Handoffs.mathDomains` | `MATHEMATICAL_DOMAINS` in `speckit-flow` and `research-review.py` | 8 entries against 6 |
| `trimAscii` in every nonblank test | Python `strip()` | Unicode whitespace gives different results |
| `Supervision.reclaimed` | `disk.py` `empty` | The program prints the freed bytes; nothing accepts or refuses on them |
| `Supervision.round`, `System.dispatch` | `scripts/openmath-lanes` `inventory` | A failed global inventory stops every repository; isolation covers per-repository reads only |
| `Evidence.Verdict` | `research-review.py` routes | Four verdicts; the repair routes have no Lean type |

## Method

1. **Reduce first.** Delete duplicated and dead Python before any port, so that
   each decision is ported once. Known cases are in the next table.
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

Reductions known now:

| Duplicate or dead code | Locations |
| --- | --- |
| 59 identical top-level definitions | `systemic_investigation.py` 28-464, `native_operations.py` 23-412 |
| Commission lookup and matching, 8 functions, with behaviour that differs in 6 | `speckit-flow` 626-868, `git-stage.py` 55-440 |
| Process, launch, descendant closure, automation stop | `openmath-cycle-reap`, `repository-issue-cycle-reap` |
| Legacy migration for two hard-coded root sessions, about 460 lines | `repository-issue-cycle-reap` 886-1345 |
| Issue-URL parsing | `task_graph.py`, `git-stage.py`, `speckit-flow`, `hourly-implementation.py`, `openmath-cycle.py` |
| Delegation-chain walk | `openmath-cycle.py` 338-368, `speckit-flow` 1611 |
| No production caller | `investigation_commission_validates`, `validate_commission_binding`, `resolve_causal_admission`, `WorktreeDecision`, `WakeDecision` |

Where two copies differ in behaviour (for example `sealed_commission` checks
schema and digest in `speckit-flow` and only the digest in `git-stage.py`),
the Lean function takes the stricter behaviour.

## Phases

| Phase | Work | Acceptance |
| --- | --- | --- |
| 1. Package | `lakefile.toml` with one library and the `flow` executable; `Cli` pinned. `just` recipes and CI call `lake build`. | `lake build` checks every module that `build.py` compiles today; the per-file loop in `build.py` is deleted. |
| 2. Reduce | Delete the duplicates and dead code of the table above in Python. | Each listed definition has one location; the existing tests pass. |
| 3. Decisions | `flow decide NAME` reads JSON and prints JSON for the 13 SAME decisions. The Python callers call it. | `Ordered.python`, `Recovery.python`, `Supervision.python`, `Cycle.python`, `ordered_head.py` and the generated policy sections are deleted. |
| 4. Boundary | Typed records with derived JSON codecs for run state, lane index, commission, task document, operation contract and provider inventory. The Lean models take these records. | Each record decodes the fixtures under `scripts/tests/fixtures`; a malformed fixture gives a typed fault. The six conflicts above are settled. |
| 5. Programs | Port each program in the order of the graph. One program is one unit. | See below. |
| 6. Steps | `Shell.run : String` becomes a typed call of a `flow` command with typed arguments. `Instruction.code` keeps the command. | No definition holds a program string, a heredoc or a blob hash. |
| 7. Generator | Lean writes the definitions and the manifest; the Spec Kit parser check stays as one CI command. | `build.py` is deleted; the manifest has no `adapters` section. |
| 8. Monitor | `flow monitor` evaluates the bounded forms of the progress properties on the live record, from the `Replay` kernel. | The recorded history of 2026-12-12 to 2026-12-16 fails on its first violating cycle. |

Acceptance for each program of phase 5:

- The file is deleted and no caller names it.
- Every decision point of the program is a call of a Lean function with a
  theorem; the theorem is cited in `Assurance.lean`, and the scope column of
  that requirement no longer assigns the decision to an adapter.
- Each historical failure of the program is a trace in `Regression.lean` that
  the command rejects. Known failures: an inventory timeout that stops every
  repository (`openmath-lanes`, 180 wakes, 2026-12-20 to 22); a push-check
  failure with no correction route (#193) and an empty checkpoint (#178) in
  `git-stage.py`; a cycle that completes with no lane advanced and a blocked
  remedy that suppresses itself (`openmath-cycle.py`); a successor that needs
  an unreachable exhaustion and a start that the commission check refuses (#175)
  in `speckit-flow`.
- The behaviour tests of the program run against `flow` and pass.

## Constraints

- The frozen definition and state of an existing run are not rewritten.
- No second runtime, no compatibility layer, no Python generated from Lean.
- A new dependency needs a row in the notes file with its evidence.
