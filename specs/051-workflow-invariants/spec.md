# Feature Specification: Invariants of the agent workflows

**Feature Directory**: `specs/051-workflow-invariants`

**Status**: The list of invariants is complete as a first derivation and **has had no
independent review**. The failure classes are in [failure-classes.md](failure-classes.md);
the invariants with their marks are in [invariants.md](invariants.md) and
[invariants.tsv](invariants.tsv). The independent review, the proof tasks and the
correction of the register are not started.

**Owner**: [#158](https://github.com/dzackgarza/ai/issues/158), requirements R1 to R6.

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
