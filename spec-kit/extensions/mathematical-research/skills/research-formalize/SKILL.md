---
name: research-formalize
description: Use when a precise mathematical target must be formalized and checked without changing its meaning or concealing mathematical gaps.
---

# Formalize the fixed mathematical target

Read [the formalization workflow](../../workflows/formalization.yml), [the protocol](../../references/protocol.md), and [context boundaries](../../references/context.md). Use their native states, artifact identities, configured checker, and actual execution instructions. Do not invent a checker command, accept an unrelated successful build, or replace the native workflow with an ad hoc success flag.

As a stage worker, perform the assigned role and return its artifact and disposition. Let the native workflow dispatch subsequent roles. The template below serves its authorized dispatcher; do not recursively relaunch skills to simulate stages.

## Fix the target surface

Receive the intended mathematical proposition, definitions, explicit hypotheses, accepted dependencies, and current informal argument. Identify whether the goal is to prove the proposition or to settle it. A checked negation is a permitted completion only when the goal authorizes that outcome.

Keep the formal statement and definition surface inspectable separately from the proof implementation. Record the actual target declaration, its meaning-bearing definitions, namespaces, notation, coercions, instances, domains, and permitted foundational assumptions. Do not rely on matching theorem names or printed formulas alone.

Use [semantic review](../research-semantics/SKILL.md) to compare that surface with the intended claim. Formal development and semantic examination may proceed concurrently. Acceptance requires current evidence from both; neither supplies the other.

Do not weaken the target, change a predicate into an easier one, add the desired conclusion as a hypothesis, insert an unapproved axiom, or alter the trusted environment to make a proof pass. A proposed equivalent reformulation needs an explicit mathematical correspondence. A genuine change of question follows the target-change authority in the protocol.

## Separate the reduction from the constructed instance

Identify the actual mathematical obligations carried by each artifact. A project may contain a general implication, its application to a particular object, finite certificate data, a computation checking those data, and a later manuscript proving a stronger or differently formulated theorem. These can support one argument, but they are not interchangeable.

For a certificate argument, write the chain explicitly: the selected data satisfy precise finite conditions; those conditions supply the analytic hypotheses with the exact parameter and perturbation ranges consumed by the conditional theorem; that theorem constructs the required object; the object gives the original conclusion. Identify which arrows are native-checked, which are supplied by a permitted imported theorem, and which remain mathematical or computational obligations. An approximate object or a certificate hash supplies no missing implication.

Inspect the certificate's actual interpretation: field representation, normalization, coefficient domains, symmetries, arithmetic, error enclosure, and parameter range. A certified numerical inequality is useful only through the reduction that proves it is sufficient. Conversely, a checked reduction with unsupplied premises is still a conditional theorem. Preserve both its legitimate mathematical content and the outstanding instantiation work.

The Navier–Stokes source is a concrete example of this separation: its §1.5 describes formalized earlier theorem statements, while certificate satisfaction is checked by interval arithmetic outside that formalization; §1.6 describes a rewritten proof that no longer follows the initial Lean proof. This source practice does not itself satisfy this package's stricter exact-target closing rule. See [the source cases and scope comparison](../../references/mathematical-methods.md).

For the active prove or settle goal, obtain the required native derivation of the entire exact target under its already permitted trust policy. If an external validation or a stronger rewritten conclusion remains outside that derivation, discharge the missing native obligation; do not relabel the conditional proof as completion or broaden the trusted assumptions to accommodate it. The native closure rule is an owning-workspace adaptation, not an assertion that every source project followed one formalization policy or sequence.

## Develop the proof

Inspect the existing formal library and exact theorem signatures before rebuilding known mathematics. Read primary documentation or source for the configured prover and dependencies. Reuse established declarations with their actual assumptions; a familiar name is insufficient.

Decompose only at mathematical interfaces useful to the proof: exact hypotheses, conclusion, parameter dependencies, and consumers. A worker may finish a conditional deduction before a predecessor lemma is proved, but the global target remains open until every required hypothesis is supplied.

Classify each obstacle by what is actually missing:

- Syntax, elaboration, typeclass search, or other implementation work.
- A library lemma whose mathematical proof is already available.
- A theorem imported under stronger assumptions than the argument permits.
- A missing mathematical estimate, construction, compatibility, or existence result.
- A mismatch between the intended target and its formal expression.

Resolve implementation work in the formalization branch. Return a genuine mathematical gap to [repair](../research-repair/SKILL.md) or exploration with the exact failed obligation. Return a semantic mismatch to the statement auditor. A compiler error is not automatically a mathematical discovery, and passing compilation is not a semantic audit.

Use a failed formal obligation to inspect the actual mathematical interface. Compare the hypotheses provided by the preceding construction with those demanded by the next theorem. Check whether the failure is a missing uniform bound, an incompatible witness, a limit taken in the wrong order, a lost domain margin, or an identification that was never proved. For a genuinely new gap, provide the surrounding derivation and the exact implication that must be established, not only an error message or a request for a lemma with the desired conclusion.

An apparent circular dependency can sometimes be removed by proving a theorem for an independently specified admissible class and separately constructing an instance of that class. For example, conditional linear estimates can precede a nonlinear construction that later verifies the coefficient hypotheses and identifies its actual linearized operator. State the admissibility inequalities without using the unconstructed object as their definition. Then prove both the abstract theorem and the application checks. This changes the mathematical organization; it does not allow the difficult application to be assumed.

Where the actual operator comes from a constrained problem, coordinate change, localization, or evaluation map, derive its full expression before applying an available theorem. Dropping constraint-curvature, multiplier, commutator, or boundary terms because a familiar operator has the desired estimate leaves a mathematical obligation, even if the simplified operator is easy to formalize.

Intermediate unfinished obligations must remain visible under the protocol's actual status mechanism. Do not label an admitted development complete. A replacement proof is a new candidate and needs the checks applicable to its changed dependencies.

## Obtain checkable evidence

Use the configured native proof-checking path against the exact target and current artifact/dependency revisions. Preserve the checker identity and version, invocation or supported tool action, result, target declaration, permitted assumptions, and relevant logs through the protocol.

Ensure the evidence concerns the exported target, not only helper files. Inspect the actual proof dependencies and trusted assumptions required by the configured verification policy. A successful build that leaves the target admitted, assumes an unapproved theorem, or checks another declaration does not close the task.

If an independent checker implementation is required by the contract, obtain its result separately. A second checker checks proof validity; it does not establish originality or semantic correspondence.

When the checker is unavailable, preserve the formal work and diagnose the operational block. Continue useful authorized mathematical work, but do not fabricate check evidence or substitute informal agreement for the required native check.

## Keep acceptance independent

The proof author cannot provide the required independent semantic verdict merely by reviewing its own code under a different persona. Dispatch a genuinely fresh process or context with the informal target and formal definition/statement surface. Withhold the proof implementation and prior favorable verdicts initially when the semantic assignment does not require them.

If definitions or statements change, obtain a new semantic comparison for the changed surface. If implementation or dependencies change, refresh the affected proof checks. Preserve valid evidence about unchanged artifacts instead of resetting everything indiscriminately.

The default goal criterion is a native-checked derivation of the exact proposition, or its explicitly permitted negation for a settle goal, together with current independent semantic agreement. A process exit, reviewer majority, or proof of a modified proposition cannot substitute.

Formalization can also reveal a better representation or a reusable structural lemma. Preserve that complete mathematics and send it to the appropriate reconstruction, exploration, or concept assignment when it advances the authorized objective. Do not force a discovery back into the old proof architecture merely because implementation began there. Recheck the changed proof and any meaning-bearing definitions before adoption.

## Outputs

Use the shared protocol to return:

1. Intended target and exact formal statement/definition revisions.
2. Formal proof artifact and dependency identities.
3. Native checker evidence for the actual exported target and allowed assumptions.
4. Independent semantic comparison for the same revision.
5. Any unresolved formal obligation, mathematical gap, or operational block.
6. Imported mathematical sources and attribution.

## Formalization prompt

> Formalize and prove [EXACT TARGET] with intended definitions [DEFINITIONS], hypotheses [HYPOTHESES], and permitted dependencies [DEPENDENCIES AND TRUST POLICY]. Work in [ASSIGNED ARTIFACT SCOPE] using [CONFIGURED PROVER AND TOOLCHAIN]. Keep the statement surface inspectable separately from the proof. Inspect existing library declarations and reuse the actual results they provide. Do not change the target, add an unapproved axiom, or assume the conclusion to obtain a successful build. When an obligation fails, distinguish implementation work from missing mathematics or a semantic mismatch. Supply the exact missing implication to the appropriate repair work. Run the configured native check for the exported target and preserve evidence tied to its artifact versions. Obtain independent semantic agreement for the same target surface. The goal is [PROVE OR SETTLE]; a proof of a modified statement or an unauthorized negation does not complete it.
