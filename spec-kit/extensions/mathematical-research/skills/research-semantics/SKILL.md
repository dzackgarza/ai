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

## Examine common witnesses and the scope of a transfer

Pay particular attention to conclusions whose individual clauses look correct but are required to hold for the same construction. Mark the outer existential choices and trace every later reference to them: parameter sequence, bare coupling or mass, limiting law, subsequence, normalization, representative, or full-measure set. Check that the formal statement binds those choices once at the required scope.

The logical issue is concrete. The assertions that there exists an x with P(x) and that there exists an x with Q(x) do not supply an x satisfying both: on {0,1}, take P(x) to mean x = 0 and Q(x) to mean x = 1. Thus agreement of separate branch conclusions cannot replace identification of their witnesses. When a proof transports a selected object between settings, require the comparison that transports that very object, or an alternative construction that proves the required simultaneous statement.

Inspect the distinctions relevant to the actual source:

| Similar-looking assertions | Mathematical comparison required |
| --- | --- |
| Every finite order admits parameters; one construction works for all orders | Check the quantifier order and the single parameter scheme, including fixed early terms and eventual tail control |
| Every sequence has a convergent subsequence; every chosen sequence has the claimed limit | Preserve subsequential versus full convergence and any uniqueness input |
| Weak convergence of laws; convergence of moments or cumulants | Identify the additional integrability or domination hypotheses needed for the latter conclusion |
| A volume-first limit; an arbitrary joint volume/cutoff limit | Check the order and whether a common realization is actually part of the theorem |
| Bounds for an abstract admissible coefficient class; estimates for a constructed physical operator | Check the class membership and the exact operator identification required for the application |
| Equality before evaluation; equality only after substitution or quotienting | State the evaluation or identification map and use only the equality the consumer needs |
| Invariance on separated tests; invariance on a larger test space | Locate the extension argument and its continuity, support, or contact-term hypotheses |
| A formalized earlier theorem; a revised quantitative or regularity statement | Compare the actual conclusions and identify every added rate, stronger solution class, or enlarged domain |

These are source-grounded examples of meaning changes, not a compulsory checklist for unrelated subjects. The QED3 and YM4 outlines make several of them explicit; their mathematical uses are developed in [the worked methods](../../references/mathematical-methods.md).

For a statement packaged as an abstract structure, inspect whether the intended theorem requires construction of that structure or only a conditional consequence from it. A useful definition may legitimately contain strong properties. The defect occurs when a conclusion requiring their construction is replaced by a theorem that assumes them. Conversely, a redundant or trivial helper definition does not by itself invalidate a proof of the exact intended target; judge the exported proposition and its meaning, not the impressiveness of intermediate names.

## Keep semantic scope separate from verification scope

Compare the formal theorem, its instantiation, and the manuscript claim individually when their scopes differ. A checked certificate-to-solution theorem may correctly express its conditional target while leaving satisfaction of the certificate conditions open. A theorem about a weak solution may be a correct component of an argument for a smooth solution while leaving regularity to another theorem. Identify each required implication rather than issuing one undifferentiated approval for the project.

If a manuscript replaces the formal proof by another argument without changing the final statement, the statement comparison can remain applicable to that unchanged surface. Correctness of the replacement argument is a separate review obligation. If the manuscript strengthens the statement, the old semantic match covers only the old claim. Preserve it at that scope and obtain the additional correspondence and proof required for the active goal.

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

### Compare a construction with its conditional interface

> Compare [INTENDED CONSTRUCTION] with [ABSTRACT OR FORMAL INTERFACE]. Locate the chosen witnesses, all common parameters, the permitted coefficient or object class, and the actual conclusion. Determine which hypotheses are constructed and which are only assumed in each statement. Compare limit order, quantitative scope, test spaces, and the sense of equality used by downstream consumers. Supply the exact missing application or extension implication when the interface is weaker. Preserve valid conditional content without treating it as construction of its premises.
