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
