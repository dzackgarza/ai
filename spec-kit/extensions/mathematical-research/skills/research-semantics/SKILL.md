---
name: research-semantics
description: Use when an informal target and a formal statement or revised formulation need an independent check that they express the same claim.
---

# Audit the meaning of the target

Read [the formalization workflow](../../workflows/formalization.yml), [the protocol](../../references/protocol.md), and [context boundaries](../../references/context.md). Follow their native comparison states, evidence mechanics, and revision rules. This skill judges mathematical correspondence; it does not certify a proof implementation.

As a stage worker, perform the assigned role and return its artifact and disposition. Let the native workflow dispatch subsequent roles. The template below serves its authorized dispatcher; do not recursively relaunch skills to simulate stages.

## Receive the two exact formulations

Identify the intended proposition from the user's task and authoritative mathematical sources. Obtain the exact candidate statement and the definitions on which its meaning depends. For a reformulation or simplification, identify both the earlier and proposed interfaces.

Include the goal mode: proving a proposition is different from settling it. If the candidate proves a negation, determine whether that outcome was authorized. Do not silently reinterpret a prove goal as a settle goal.

Do not infer the intended meaning from the candidate's successful proof. A definition that makes the theorem easy is not evidence that it is the intended definition. Resolve ambiguity from the actual task and sources; when they leave a substantive ambiguity, state the competing precise interpretations and the specific clarification needed.

## Establish a genuinely independent context

Use a fresh agent process or context for an independent semantic audit. Supply the target, relevant primary references, formal definitions, and statement surface. Initially withhold the large proof implementation, prior favorable verdicts, and persuasive explanations asserting that the candidate must be right.

Do not claim independence by switching roles inside a context that constructed or defended the formulation. If already exposed, preserve useful analysis and obtain a fresh auditor for the required independent comparison.

The definition layer may import other meaning-bearing declarations. Read those declarations. If targeted access to implementation details is necessary to resolve meaning, explain the need and record the additional exposure; do not preserve superficial blindness by leaving a definition unaudited.

## Compare the mathematics

Inspect the actual expressions, not only names or rendered notation. Check the features material to this target:

| Feature | Question |
|---|---|
| Objects and domains | Are these the intended spaces, categories, fields, structures, and ranges? |
| Quantifiers | Are their order, scope, and dependencies preserved? |
| Existence and choice | Is a witness required, chosen, unique, or uniform as intended? |
| Hypotheses | Has a restriction been added, removed, strengthened, or hidden in an instance? |
| Constants and limits | Do parameter choices, uniformity, and limiting regimes match? |
| Definitions | Are equivalence classes, representatives, numerical classes, and chosen structures distinguished? |
| Formal environment | Do resolved names, coercions, instances, and notation denote the claimed objects? |
| Vacuity | Can an unintended empty domain or impossible premise make the formal claim trivial? |
| Conclusion | Is this the required proposition, an authorized negation, or a different result? |

Use the relevant questions to resolve actual uncertainty; do not create unrelated edge-case work. Examine simple examples, counterexamples, or degenerate cases when they expose a real mismatch.

For different representations, supply the mathematical map or equivalence connecting them. Check both required directions and the hypotheses under which they hold. An informal resemblance or identical displayed formula does not establish correspondence.

If the formal version is stronger, identify the derivation of the intended target from it. If weaker, state the exact missing implication. Do not call a weaker proposition matched merely because it resembles the intended theorem.

## Make a scoped decision

Record a match only with a reasoned correspondence for the identified revisions. A mismatch needs an exact location, a mathematical explanation, and the correction required. If available evidence does not decide the comparison, leave it unresolved and identify the missing definition or source question.

Do not repair the canonical target unilaterally while auditing it. Propose the correction, then return it to the authorized statement owner. Compare the revised version afresh where meaning changed. An old semantic verdict does not apply automatically to newly edited definitions.

A matched statement may still lack a valid proof. A native-checked proof may still concern a mismatched statement. Goal completion requires both the configured exact-target proof check and current semantic agreement, with negation permitted only by a settle goal or other explicit authorization.

## Outputs

Use the protocol's comparison artifact and events. Include:

- Identities and versions of both formulations and their definitions.
- Actual intended goal and permitted outcome.
- Sources inspected and exposure relevant to independence.
- Correspondence of hypotheses, objects, quantifiers, and conclusion.
- Any example or implication establishing a mismatch.
- Reasoned matched, mismatch, or unresolved decision for this exact scope.
- Affected proof and exposition artifacts if a correction is required.

## Semantic-audit prompt

> Independently compare [INTENDED MATHEMATICAL TARGET AND SOURCE LOCATIONS] with [FORMAL OR REVISED STATEMENT AND DEFINITION VERSIONS]. The goal is [PROVE OR SETTLE], and permitted outcomes are [OUTCOMES]. Initially read only [ALLOWED STATEMENT PACKET]; withhold [PROOF IMPLEMENTATION AND PRIOR VERDICTS] unless a specific definition requires targeted additional inspection. Read the actual meaning-bearing definitions and resolve notation, coercions, and instances. Check object identity, domains, quantifier order, hypotheses, constant dependencies, limiting regimes, and conclusion. If the representations differ, establish the correspondence required to recover the intended claim. A familiar formula or successful proof does not establish semantic agreement. Return a reasoned match, exact mismatch, or unresolved definition question, tied to the two revisions. Propose corrections without silently changing the target. Record exposure and source evidence through the supplied protocol.
