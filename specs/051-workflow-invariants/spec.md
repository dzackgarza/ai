# Feature Specification: Invariants of the agent workflows

**Feature Directory**: `specs/051-workflow-invariants`

**Status**: The list of invariants is complete as a first derivation and **has had no
independent review**. The failure classes are in [failure-classes.md](failure-classes.md);
the invariants with their marks are in [invariants.md](invariants.md) and
[invariants.tsv](invariants.tsv). The first units of work are in
[tasks.md](tasks.md); most open entries have none yet. The register is checked: see "The check".

**Owner**: [#158](https://github.com/dzackgarza/ai/issues/158), requirements R1 to R6.

## The laws

The invariants serve the [laws of the agent workflows](../../docs/workflow-laws.md), which
state the threat and the seventeen plain rules that answer it. The list below was derived from
the programs, before the laws were written, so it does not yet say which law each entry serves.
An entry that serves no law either shows a missing law or is ordinary correctness of a program.

## Problem

The workflows were moved to Lean so that the recorded failures could not occur
again. They occur again. [failure-classes.md](failure-classes.md) groups 853
records into 40 classes; 20 classes occurred again after a theorem, a register row
or a Lean port was recorded for the program in question.

The cause is measurable in the source at `2a8371d1`. The register
`spec-kit/workflows/formal/Assurance.lean` has 115 rows. The call closure of each
`flow` subcommand was computed from the compiled definitions and compared with the
functions that each cited theorem is about. For 49 rows no cited theorem is about a
function that `flow` calls. For 25 more rows only the generator of the YAML
definitions calls it. The guards that refuse a run (`bind`, `releaseUnit`, the order
check, `planCheck`, the push check, `reclaim`) are IO functions without a theorem.

## Proof status

Each invariant is marked **proved** or **open**. An open entry has one reason.

| Mark | Reason | Meaning |
| --- | --- | --- |
| proved | | A theorem states the whole entry about a function that the live program calls, and the program tests each hypothesis before the decision. |
| open | part proved | A theorem about a live function states only a part of the entry. |
| open | model only | A theorem states it about a definition that no running workflow evaluates, or with a hypothesis that the program does not test. |
| open | false | A reachable state of the present program is a counterexample, which the entry gives. |
| open | not-stated | No theorem states it, and no counterexample is known. |
| open | assumption | It is a fact about the world outside the program. The entry names the mechanism that observes or enforces it, or states that there is none. |

A mark is evidence only with its method: "run" (the program was executed on the
state), "read" (the source was read) or "computed" (the call closure).

## The check

`just check-invariants` refuses a mark that has no proof behind it. The check is part of
`just check-workflow-definitions`, so CI runs it. Its rules are in
`spec-kit/workflows/invariants/Coverage.lean`:

- A constant is **live** if the executable `flow` reaches it, or if it belongs to the
  generator that `flow workflows check` runs. Compiled definitions decide this, not names.
- A theorem of the register's column "running program", and each theorem in the column
  `proofs` of the list, must be about a live function, and may use only the axioms
  `propext`, `Quot.sound` and `Classical.choice`. `sorry` is an axiom outside that set.
- An entry is `proved` if and only if its column `proofs` names at least one theorem.
- `spec-kit/workflows/invariants/Goals.lean` holds the statement that the planner fixed for
  an entry, as `OpenMath.Goals.<ID>`. The proof is `OpenMath.Invariants.<ID>` in
  `Invariants/<ID>.lean` and must have exactly this goal as its type, so a worker cannot
  weaken a statement.

The check cannot decide whether a statement says what its entry means. That is read by the
planner who writes the goal and by the reviewer of the entry.

`just check-invariants W5-031` checks one entry and builds only what it needs.
`just record-invariants` enters accepted proofs in the list and refreshes the counts.
