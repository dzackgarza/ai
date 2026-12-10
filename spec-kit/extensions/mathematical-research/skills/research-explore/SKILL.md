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

## Design a representation around the mechanism

A useful ansatz does several jobs at once. Identify the effect that must grow, the obstruction that growth creates, the state needed to start the next step, and the quantities that must remain controlled. Derive a proposed representation from those requirements. An appealing explicit solution of a simplified equation is not yet a repeatable construction.

First identify the admissible choices. Distinguish prescribed data, variables that the construction may choose, quantities determined by constraints, and defects that the target permits. A correction available for a forced equation may be unavailable for the unforced target; a pressure or multiplier determined by a constraint is not a free control. If a former control disappears, find an allowed replacement, such as selecting initial data to meet an endpoint condition, and prove that replacement solves the actual problem.

Work through the following mathematical questions before committing to a long technical development:

1. **Exact reduced equations.** Substitute the proposed fields into the actual equation or identity. Separate exact cancellations from approximations. Keep every remainder, including terms introduced by a cutoff, coordinate change, projection, normalization, or nonlinear interaction. Identify the equation and object to which each remainder belongs.
2. **Useful gain and its cost.** Calculate the gain in the quantity required by the target and the simultaneous cost in other norms, components, degrees, domains, or arithmetic denominators. A parameter that improves one estimate may worsen the next step's hypotheses. Write these effects in the same normalization before comparing them.
3. **Preparation of the next step.** State the endpoint conditions that make the operation repeatable. Growth may have to be followed by steering, cancellation, renormalization, or a return operation. Prove that this preparation retains the useful gain and preserves the previously constructed objects to the extent the next step needs.
4. **Local realization.** If the model uses affine fields, a constant coefficient, an exact eigenvector, or a homogeneous object, construct the region or representation where that property really holds. Otherwise derive the variable-coefficient or nonlinear replacement. Do not replace the actual background by only its newest term when all previous terms enter the equation.
5. **Admissible correction.** Determine which defects can be corrected without destroying the mechanism. Derive the correction equation, its solvability conditions, its effect on supports or domains, and its quantitative cost. Retain the final residual in the actual construction; an error called small has not disappeared.
6. **Global closure.** Check that the repeated operation yields the original endpoint, limiting object, regularity, or nonvanishing conclusion. Do this with one admissible parameter scheme and the exact accumulated errors.

For example, the forced Boussinesq construction uses a transverse wave to remove self-advection, a profile that is exactly linear near the origin to realize an affine background, and a common rotation of the phase and temperature gradient to return a harmful vorticity amplitude while retaining temperature growth. The forced Euler transfer changes the calculation because the elliptic symbol and coupling vary in space; its amplitudes depend on material position and its transport includes the complete earlier corrections. In the later unforced Euler construction, the pressure is constraint-determined, wave evolution supplies the next orientation, and residuals must be removed. These are particular source mechanisms, not instructions to use waves or rotations in every problem. See [the worked mathematical methods](../../references/mathematical-methods.md) for the source statements and the limits of this inference.

Derive the estimate from the operation it must enable. A coercive quadratic form can require an upper bound on an operator rather than smallness of its entire norm; forcing a stronger two-sided estimate may destroy the intended mechanism. Show exactly how the proposed bound implies solvability, stability, or the next-stage invariant, and design the representation to preserve the useful effect while controlling the part that enters that implication. The unforced Euler paper's fixed-endpoint correction and one-sided pressure-Hessian bound supply a concrete example in the worked methods. The inference is to seek the sufficient estimate the proof actually consumes, while preserving the original target.

When a human collaborator supplies an analogy, a preferred ansatz, or a curated source dossier, extract the mathematical work that input proposes: the representation to try, the cancellation to test, or the obstruction to remove. Investigate that proposition. Treat the suggested route as revisable and return a concrete derivation or failure that can improve the next intervention. Do not turn expert taste into an assumed lemma, or require human approval for routine choices the assignment already authorizes.

## Preserve quantitative room through an iteration

An iterative mechanism needs a proved invariant describing what the next step can consume. For each stage, record the available regularity, domain margin, smallness, decay, positivity, or arithmetic divisibility and the amount consumed by each proposed operation. Include the bounds on the complete earlier construction, not only the newly added term.

Separate four obligations:

- **Finite realization:** the next object exists for the data and finite derivative orders actually available.
- **One-step estimate:** the gain and all losses are proved on that object's actual domain.
- **Renewal:** the output supplies the input hypotheses of the next operation.
- **One global choice:** a single sequence of choices satisfies every required finite-order estimate and yields the claimed limit or endpoint.

Calculate the order of choices before selecting parameters. Fix structural constants and positive gaps first when the proof needs them to be independent of later scales; then select correction orders, scales, or stopping rules in the justified dependency order. Check that making a later parameter large does not change a constant that was required to be fixed earlier.

Do not strengthen the step's demand faster than its available estimates permit. If a more accurate correction, smaller exponent, or larger number of iterations requires extra input regularity or a smaller domain, prove that the current stage supplies it. Where it does not, investigate whether the old regime can be continued to accumulate the missing margin. A retain-or-improve rule needs proofs that retention preserves the invariant, that improvement becomes admissible, and that indefinite retention cannot prevent the final objective. This is a mathematical choice rule, not a fixed number of agent rounds.

The IPM paper supplies one concrete instance: Fourier smoothing prevents derivative loss, and a scale exponent is retained until enough verified derivative orders are available to halve it. The reusable question is what quantity measures the available room and how the construction replenishes it. Neither that exponent nor its particular numerical thresholds are universal research settings.

For a conclusion involving all orders, distinguish a single construction working at every order from a family of constructions chosen separately for each order. Prove that every fixed requested order eventually lies in the controlled range, that the remaining tail is summable in that order, and that the finitely many earlier terms have the required regularity. For a limit or a first-passage argument, also establish that the selected stages actually reach the required regime.

If the local lemmas are established but no common choice closes them, the next work is the joint construction or compatibility argument. Do not send the same conditional lemmas through more general reviews in place of solving that problem. If the proposed invariant cannot renew, identify the precise loss and redesign the representation, intermediate statement, or scheduling rule.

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

A brief diagnostic calculation with a well-defined alternative quantity can precede discovery of the full bridge to the target. Check its definition, signs, dimensions, degeneracies, and parameter ranges on controls; use the result to identify what relationship would make it useful. Before adopting that quantity as the route to the theorem or undertaking sustained optimization of its bound, prove or correctly import the required relationship to the target. A failed upper bound can suggest a useful lower bound, but the diagnostic observation alone does not establish a duality or the target implication.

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

> Compute why this estimate loses force. Identify the information discarded by the relevant inequality or representation. Probe a well-defined dual or complementary quantity on a discriminating example, checking signs and degenerate cases. Use that result to formulate the relationship to the target; prove or correctly import it before adopting the route or undertaking sustained optimization. Return a justified route, a concrete bridge to investigate, or a precise obstruction. Do not treat a diagnostic pattern as a proof of the target.

### Design a repeatable mechanism

> Starting from [TARGET EFFECT AND OBSTRUCTION], identify the permitted choices, prescribed data, and quantities determined by constraints. Derive a representation or ansatz for the actual objects. Compute its exact reduced equations and every residual. Identify the useful gain, the harmful effect it creates, and the endpoint conditions needed by the next step. Construct an admissible correction or return operation that preserves the gain and the previously required structure. Derive the precise estimate its solvability consumes. Explain what changes under [SOURCE-TO-TARGET TRANSFER], especially available controls, variable coefficients, nonlinear transport, support, and normalization. Return the repeatable mechanism and its full cost, or the first precise failure.

### Close the quantitative induction

> Given these local constructions and estimates, construct one parameter sequence realizing the original global conclusion. State the available margin or derivative reserve, the requirements of each operation, the renewal invariant, and the order of choices. If an improved step is not yet admissible, prove whether continuing the current regime supplies what is missing and whether improvement must eventually occur. Check common constants, all accumulated errors, every fixed requested order, and the actual limiting or endpoint conclusion. Separate a proved conditional iteration from construction of the sequence on which it applies.
