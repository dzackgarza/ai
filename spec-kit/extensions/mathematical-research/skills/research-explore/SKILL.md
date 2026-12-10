---
name: research-explore
description: Use when exploring distinct mathematical mechanisms, toy models, representations, or dual quantities toward a fixed research target.
---

# Explore mathematical mechanisms

## Execution and context

Read [protocol](../../references/protocol.md) and [context boundaries](../../references/context.md). Execute the branch through the native Spec Kit engine using [exploration.yml](../../workflows/exploration.yml). Use its configured bounds, checkpoints, and handoffs; do not invent a separate scheduler.

Receive a target and version, one precise obligation, permitted imports and predecessor artifacts, shared controls, and the branch's proposed mechanism. Treat the mechanism as revisable and the target as fixed. Record what neighboring complementary tasks supply without assuming their conclusions have been proved.

For competing branches, use the permitted common foundation and selected prior results while preserving independent initial reasoning. For complementary branches, share exact interfaces. Do not read independent reviewers' unpublished findings or another branch's live reasoning to defeat the configured context boundary.

## Seed genuinely different routes

Choose seeds by their mathematical mechanism and diagnostic value. Vary the object or the decisive implication, not merely wording or persona.

| Axis | Useful differences to investigate |
| --- | --- |
| Representation | Geometric objects, operators, arithmetic structures, variational formulations, combinatorial models |
| Direction | Construct a witness, derive a contradiction, find a counterexample, prove a sufficient criterion |
| Structure | Positivity, signature, symmetry, integrality, duality, rigidity, cancellation |
| Regime | Local or global, finite or limiting, small or large parameter, endpoint or interior |
| Model | A simpler case retaining the disputed mechanism |
| Route | Adapt an established proof, replace a difficult lemma, derive a different endgame |

For every seed, name the object, the exact desired implication, the strongest usable prior result, and the first discriminating investigation. Specify an example where it should work and a control that would expose an invalid step.

Compare seeds by what uncertainty their next result would resolve, how directly they can reach the target, their dependence on unproved assumptions, and whether their failure would differ from recorded obstructions. Do not count several routes that all assume the same missing lemma as independent mechanisms.

Use the campaign's permitted breadth. Concentrate effort after an explicit construction, lemma, or reproducible calculation removes an obstruction. Do not concentrate merely because a worker reports confidence.

## Conduct the branch's mathematical work

Write an early checkpoint of the actual mathematics in the assigned output directory: the exact obligation, definitions and imports inspected, the derivation so far, and its first open implication. Update it as each lemma, counterexample, or computation becomes usable, and before changing mechanisms or starting a long computation. Keep complete arguments and reproduction material in these files throughout the investigation; do not wait for the final answer to create them. A checkpoint preserves work for continuation; it does not discharge the obligation.

1. Reconstruct the relevant source mechanism or predecessor argument sufficiently to use it correctly. Request targeted source work when a citation carries an unresolved step.
2. Derive the proposed implication using explicit objects and parameter choices. Track the first implication not yet justified.
3. Select a concrete next act: prove that lemma, construct a diagnostic example, compute a testable quantity, compare a source theorem, or change the representation.
4. Inspect the result against the target and controls. Distinguish a mathematical failure from an implementation or precision problem.
5. Repair the step or replace the mechanism when the evidence supports a change. Carry valid derivations forward with their dependencies.
6. Write the substantive result in the assigned artifact before compressing the return message.

Continue while a concrete operation can resolve a specific remaining obligation within the authorized run. Change direction when repeated attempts restate the same unsupported step without new evidence. A resource limit or interrupted process leaves a process outcome, not a mathematical disproof.

Do not stop at a convenient reduction when the assigned task requires its completion and a concrete continuation remains available. If the run must return unresolved, identify the exact missing implication and preserved state. Do not present that state as completion of the target.

## Use toy models to expose a mechanism

Choose the simplification for a stated purpose. Preserve the feature responsible for the suspected obstruction while removing a separable difficulty. Solve the toy question completely at its stated scope.

Construct a transfer table:

| Toy component | Required native counterpart |
| --- | --- |
| Objects | Construction of corresponding objects under the target hypotheses |
| Operations | Maps preserving the operations used in the proof |
| Structural property | Actual positivity, symmetry, compactness, integrality, or other required property |
| Estimate | The required range and uniformity of the native bound |
| Conclusion | A proved implication to the fixed target |

Locate the first transfer that lacks justification. Turn it into a precise native obligation. If the toy works because the decisive obstruction was removed, record that fact and redesign the toy; do not use analogy as evidence for the missing transfer.

## Change the representation or inspect the dual

When an estimate is vacuous, determine exactly which discarded information caused the loss. Inspect the opposite inequality, dual quantity, kernel, cokernel, extremizer, or positive/negative subspace when that object is mathematically defined in the current setting.

Derive the relation between the alternative quantity and the target before investing in its bound. Check signs, dimensions, degeneracies, and parameter ranges on controls. A failed upper bound can suggest a useful lower bound, but the existence of a duality must be proved or imported with its hypotheses.

When switching coordinates, taking a quotient, applying a transform, or replacing an object by an invariant, prove the reconstruction or comparison needed for the target. Preserve information that the final implication consumes.

When the route accumulates unexplained technical machinery, isolate the few implications that actually carry it. Ask whether a weaker intermediate statement, different construction, or better definition would remove the obstruction without weakening the target. Route sustained definition work to the concepts workflow.

## Return inspectable mathematics

Produce a branch result containing:

- The target version, obligation, mechanism, and sources actually used.
- The complete argument or construction for every claimed conclusion.
- The exact relation of each conclusion to the target.
- Controls and computations, with reproduction material and their limited inferential scope.
- The first unresolved or invalid implication, when present.
- The counterexample or obstruction supporting rejection of a route.
- Reusable proved statements and objects, with the assumptions they retain.
- A concrete continuation or reopening condition when the target remains open.

Apply the protocol's evidence types. Keep a candidate proof distinct from a reviewed theorem, a conditional implication distinct from available premises, and a numerical observation distinct from a proof.

Begin the compact handoff with the verdict on the assigned obligation. Then identify the exact established result, its relation to the target, the decisive argument's location, the first remaining gap, and the next discriminating action. The handoff directs the next reader to the full mathematical artifact; its brevity must not shorten or replace that artifact. Follow an explicit assignment's message limit without treating a historical example's limit as universal.

Freeze a reviewable candidate as required by the workflow. Do not certify it through self-review or integrate another branch's conjecture as an established import. Return rejected mechanisms to salvage with their evidence.

## Prompt templates

### Generate seeds

> Propose mathematically different routes to the fixed target. For each, name the object, desired implication, usable prior result, decisive missing step, and discriminating control. Explain how its possible failure differs from the recorded obstructions. Prefer routes with a concrete next mathematical investigation; do not rename one missing lemma into several seeds.

### Investigate one branch

> Establish the assigned implication under the supplied definitions and hypotheses. Derive the mechanism, inspect the controls, and identify the first unresolved step. You may replace the proposed mechanism while preserving the obligation. Write an early substantive checkpoint and maintain the proof and computations in the assigned artifacts as you work. Return a compact verdict-first handoff identifying exactly what is established, how it bears on the target, where the decisive argument is written, and the next implication requiring work.

### Transfer a toy proof

> Construct and solve a simpler model that preserves the feature responsible for this obstruction. State every simplification. Map each object and proof step back to the native setting, and prove the required preservation properties. Identify the first transfer failure and the exact lemma that would repair it.

### Inspect a vacuous bound

> Compute why this estimate loses force. Identify the information discarded by the relevant inequality or representation. Examine a well-defined dual or complementary quantity and derive its relationship to the target. Test signs and degenerate cases. Return a new justified route or a precise obstruction, not a heuristic reversal of the inequality.
