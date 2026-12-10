---
name: research-salvage
description: Use when extracting precise obstructions and reusable mathematics from rejected or interrupted routes and designing justified successors.
---

# Preserve mathematics from a failed pursuit

## Execution and context

Read [protocol](../../references/protocol.md) and [context boundaries](../../references/context.md). Use the native Spec Kit engine and the salvage handoff in [exploration.yml](../../workflows/exploration.yml). Follow [repair.yml](../../workflows/repair.yml) when the active task is to repair a diagnosed defect.

Receive the fixed target, branch obligation, actual proof and computation artifacts, precise findings, and last intact checkpoint. Inspect those artifacts instead of relying on the branch's success/failure summary. Preserve the difference between an unsuccessful method and an unresolved target.

Use the workflow's authority for pruning, resumption, and publication into shared context. Recommend the next mathematical action with evidence; do not close the campaign merely because one mechanism failed.

## Classify what failed

Locate the first invalid or unresolved implication and distinguish these cases:

| Failure | Establish before routing |
| --- | --- |
| False assertion | A counterexample satisfying every hypothesis and contradicting the exact conclusion |
| Defective proof | An invalid inference, missing premise, or application mismatch; leave the statement's truth undecided unless separately settled |
| Underpowered estimate | The exact loss, range, or extremizer preventing this estimate from reaching the target |
| Unavailable input | The required theorem or construction and why the inspected sources or prior work do not supply it |
| Failed transfer | The toy-to-native or source-to-target structure that is not preserved |
| Repeated unresolved step | The same obligation is being restated without a new derivation or test |
| Operational interruption | Lost execution, unavailable tool, malformed output, or missing checkpoint rather than mathematical evidence against the route |

Check whether a reported counterexample attacks the intended statement, an unnecessarily strong intermediate lemma, or an accidental implementation. Do not promote failure of one sufficient route into impossibility of the target.

If the proof relies on an unproved premise, identify the conditional implication actually established and leave the premise open. Do not remove the premise in the retained record.

## Extract only warranted residue

Trace each potentially reusable statement back through its dependencies. Retain it as proved only if its argument survives independently of the failing step. Recheck any shared definition or parameter choice touched by the defect.

Preserve:

- Exact constructions and examples, including how to reproduce them.
- Lemmas with complete arguments and explicit hypotheses.
- Conditional reductions with their unsupplied premises visible.
- Exact identities, sign calculations, sharp losses, or extremizers that explain the obstruction.
- Source correspondences and checked citations.
- Diagnostic programs and numerical observations at their actual evidential strength.
- Alternative quantities or structures exposed by the failure, as proposals until proved.

Keep candidate results and numerical clues separate from established mathematics. An attractive residue is not automatically safe to import into another branch.

Reduce transcript material to the mathematical information needed for reuse. Preserve definitions, quantifiers, parameter order, assumptions, proof locations, and source lineage. Do not compress away a condition that made a statement valid.

## State the obstruction at the right scope

Describe the failing mechanism sufficiently to recognize recurrence: the decisive reduction, required inequality, normalization, and assumptions. Avoid broad labels such as “spectral methods failed.”

State whether the obstruction is:

- A proved impossibility for this defined class of mechanisms.
- A counterexample to one proposed lemma.
- A lower bound or extremizer showing this particular estimate cannot suffice.
- A missing argument that might still exist.
- An inability of the present attempt to make progress.

Use a stronger classification only when its proof supports it. Failure to find a construction does not show that none exists.

For an estimate, compare the obtained strength with the exact strength needed by the consumer. Identify the term, dependence, or loss that prevents composition. This often gives a sharper successor question than asking the same broad problem again.

Preserve the admissible domain of the failure. A counterexample found after removing a sign, phase, normalization, or compatibility restriction refutes that enlarged claim; it may identify why the original restriction matters. Failure of a componentwise sufficient estimate leaves the full coupled inequality open. Record the exact implication defeated and retain the original expression so the next worker can seek a different proof instead of inheriting a false impossibility claim.

Retain the source of a quantitative ceiling: whether it comes from the actual native objects, an unattainable extremizer introduced by relaxation, or one particular way of assigning pieces to different estimates. Repartitioning the same construction can change its useful consequence without changing the underlying lemma. State the tested partition and consumer so that a local ceiling does not become a prohibition on the entire construction.

## Design a successor that changes the mathematics

Formulate a reopening condition that would remove or bypass the actual obstruction. Examples include a new hypothesis proved from the original inputs, a different construction, an improved bound with the required uniformity, a changed representation preserving the target, or a source theorem supplying the missing implication.

Check the proposed successor against the recorded failure before launching it. Explain what changes in the decisive step. Renaming variables, increasing confidence, or asking another agent the same unsupported question is not a new mechanism.

Define a dual or complementary quantity and its admissible objects before probing it. A small exploratory calculation may expose a pattern before its relation to the target is understood; preserve that pattern as a lead. Before investing substantial work in its optimization or claiming a target consequence, derive the bridge that would make the quantity useful and identify the new implication still needed. If a toy proof survives, identify the structural feature it uses and the exact native construction still required.

Keep incidental theorems separate from completion of the original task. Reuse them when they provide a justified path toward the target. Do not offer a reduced theorem as a substitute for an unfulfilled request.

## Recover interrupted work

Identify the last complete mathematical artifact and the unfinished obligation. Check that the referenced inputs still match the active versions.

Resume from a preserved derivation when it exists. If only a brief survived, restart from that brief and do not invent the missing reasoning. Preserve valid work from a failed process, and do not treat process completion as proof that an unfinished argument was resolved.

For an unavailable tool or source, determine which mathematical obligation depends on it and whether an authorized alternative can supply the same evidence. Keep access failure separate from mathematical failure.

## Required mathematical artifacts

Return an obstruction/residue record with:

1. The original target and branch obligation.
2. The attempted mechanism and the exact first failure or open implication.
3. Evidence for that classification, including a counterexample or reproduction material when applicable.
4. Surviving statements with complete supporting arguments and retained assumptions.
5. Useful objects, computations, or source connections with their protocol evidence types.
6. The relation of the residue to the target.
7. A concrete reopening condition or a precise reason the proposed successor repeats the obstruction.
8. The last intact state when resuming interrupted work.

Keep the record compact enough to seed another worker while retaining everything needed to inspect the mathematics. Link to full proofs and computations. Do not create administrative summaries that replace those artifacts.

## Prompt templates

### Extract an obstruction

> Inspect the actual attempt and findings. Identify the first invalid or unresolved implication and prove the scope of the failure. Separate a false statement, defective proof, insufficient estimate, missing premise, and operational interruption. Return the exact obstruction and the evidence that supports it.

### Preserve reusable mathematics

> Trace the candidate residue through its dependencies. Retain only statements whose arguments survive the defect, with all hypotheses and parameter choices intact. Preserve constructions and reproducible computations at their warranted evidence types. Explain how each retained item could bear on the original target without claiming that the target is complete.

### Design a meaningful successor

> Propose a route that evades this specific obstruction. State what changes in the decisive mathematical step and why the old counterexample or loss no longer defeats it. Give the next discriminating lemma or experiment. Reject cosmetic restatements of the failed mechanism.

### Resume a worker

> Inspect the surviving artifacts and their input versions. Locate the last complete derivation and the exact unfinished obligation. Resume from that state, preserving the proof in the assigned artifact. Do not infer mathematical failure from interruption or completed reasoning from a process status.
