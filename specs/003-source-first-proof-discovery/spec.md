# Mathematical workflows return to the literature at an obstruction

**Issue**: [dzackgarza/ai#51](https://github.com/dzackgarza/ai/issues/51).

## Problem

`research-plan.yml` and `research-task.yml` already have library discovery, scouting, falsification, a bounded attempt loop and diagnosis. The gap is at an obstruction: the `diagnose-attempt` stage sends a missing lemma to decomposition and a wrong route to a route already in `scout.md`. It never sends the worker back to the literature and to existing formalizations for a known proof, construction or equivalent formulation. The skill `opencode/skills/mathematics/research/research.md` is strong on formal retrieval and weak on this method. Workers then invent arguments and repeat tactics.

## Solution

Extend the existing stages and the existing skill. No new stage with its own approval, no reviewer role, no search service, no query counts, no ledger.

## Requirements

- **FR-001 Method in the skill.** `research.md` gains one section, "Proof discovery", with the method as actions:
  1. Start from the exact problem, its source proof when one exists, and the hypotheses and conclusions of the cited results. For a new result, find the nearest established theorems and read how their proofs work and which parts transfer. Search under alternate names, dual formulations and equivalent constructions.
  2. Find the actual definitions, statements and proofs in formalizations: local declarations and goal- or type-based Lean search; Mathlib; external Lean projects and paper formalizations; the `formalization-corpus` (its agent instructions and OpenAPI); upstream repositories directly when an index does not cover them. A proof in another prover can inform the argument. Read the source and the proofs that it depends on, not names or summaries. An index hit is not evidence that a result exists or is valid.
  3. Before reuse, check semantic correspondence, hypotheses, version compatibility and proof dependencies. Reuse the declaration or adapt the construction.
  4. Choose the approach from what was learned, name the steps that are really missing, and build them. Use small compilable experiments, actual goals, counterexamples and exact computation.
  5. At a new obstruction or a failed approach: state the mathematical reason first, then search again for that obstruction before another tactic attempt.
  6. A directly applicable known solution is used at once. A novel argument is right when the known methods do not settle the problem. No proof that prior art is absent is required.
- **FR-002 Statement workflow.** The `formalize-statement` gate of `research-plan.yml` points to the section and tells the worker to apply steps 1 to 3 to the definitions and the statement.
- **FR-003 Proof workflow, scouting.** The `scout` gate of `research-task.yml` points to the section; the proof worker applies the method itself, also when the statement producer already found the definitions. `scout.md` records the sources read and the routes they give.
- **FR-004 Proof workflow, obstruction.** The `diagnose-attempt` gate gains a third outcome beside decomposition and an existing route: return to scouting for this obstruction. The worker writes the mathematical reason of the failure in `attempts.md`, searches the literature and the formalizations for that obstruction, and adds each new route to `scout.md`. The return does not use an attempt of the budget. The next approach after a wrong route comes from the new search and is not limited to the routes that `scout.md` listed before. A missing lemma no longer forces decomposition. The `falsify` gate makes no test when `scout.md` records a compiled term of type `P`.
- **FR-005 Preserved.** The proposition `P`, its defining semantics, the one-way separation of statement and proof workflows, statement fidelity review, native Comparator and kernel checks, and publication do not change. A refutation addresses the exact `P`. Auxiliary research does not change the target or the task order.
- **FR-006 Pins.** After the workflow edits, `just pin-research-blobs` runs and the workflow parser test passes.
- **FR-007 Inspection after adoption.** On at least one real statement assignment and one real proof assignment run under the changed workflows, read the run directory. Record on #51 whether the worker found and used or adapted pertinent mathematics, and whether its approach changed at an obstruction, with locators in `scout.md` and `attempts.md`. Gate advances and search logs are not the evidence.

## Acceptance

- `research.md` has the section; each of the three gates names it.
- A run that reaches `diagnose-attempt` can take the return to scouting, and its attempt count is unchanged by the return (one test of the workflow graph in the existing research-task test file).
- The comment of FR-007 exists with locators from real runs.

## Out of scope

Episodic proof search (#53); a change of problem #666; a new index or service.
