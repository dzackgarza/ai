---
name: research-concepts
description: Use when constructing definitions from proofs and examples, testing native objects and comparison maps, or deriving their mathematical consequences.
---

# Construct mathematical concepts

## Execution and context

Read [protocol](../../references/protocol.md) and [context boundaries](../../references/context.md). Execute through the native Spec Kit engine using [concepts.yml](../../workflows/concepts.yml).

Receive the fixed target, exact established examples and proofs, relevant source definitions, known obstructions, and the feature the new concept should explain. Treat unproved examples as conjectural tests, not as facts from which to generalize.

Permit the concept proposer to inspect the selected proofs. Give independent concept probes only the candidate definition, intended examples, permitted sources, and their assigned question when the workflow calls for independent examination. Preserve probe findings before exposing competing verdicts.

Keep the original target unchanged. A new framework earns a place in its proof only through a construction and a justified transfer to that target.

## Decide what conceptual work the assignment requires

Concept search can begin from a difficult successful proof as well as from a failed route. A complete argument may expose repeated structures whose intrinsic definition is still missing. When the authorized goal includes understanding, simplification, or developing a theory, use the established argument as mathematical input and investigate the better object while retaining the proved result. When the assignment asks only for a specified theorem and its required deliverables are complete, do not invent an additional research phase or withhold completion pending a new theory.

Distinguish the role of the proposed concept:

- Explain a mechanism already present in several proofs.
- Supply a native object for a structure currently realized only in a toy model or analogy.
- Replace a technical construction by one with a simpler intrinsic characterization.
- Organize consequences and operations that presently require separate arguments.

State the exact mathematical outcome required in that role. A definition can be useful without claiming an entire new theory; a claim to unify several arguments requires reconstructing those arguments through it. Do not infer necessity of a structure merely because one existing proof uses it.

Alpöge's public remarks describe hard arguments as inputs to finding definitions, and later describe a definition as central to a new argument. They motivate this research direction; they do not disclose the definition-search algorithm or establish that the unpublished proposed objects satisfy the required properties. The procedures below are a mathematical reconstruction. See [the source cases](../../references/mathematical-methods.md).

## Extract the shared mechanism

Identify what the successful arguments repeatedly require:

- A construction or existence property.
- A universal property or representation.
- A positivity, integrality, symmetry, rigidity, or compatibility mechanism.
- An operation that preserves the decisive feature.
- A recurring lemma whose hypotheses may have a common structural explanation.
- A quantitative relation that must survive every proposed simplification.

Separate indispensable structure from artifacts of notation, a chosen proof, or an unnecessarily strong intermediate theorem. Locate the exact step each proposed feature would explain.

Compare multiple examples and counterexamples. Record which features vary while the argument survives and which changes destroy it. Do not infer necessity from one successful proof route.

Search for existing definitions under equivalent formulations and neighboring theories before proposing a new name. Use the sources workflow when the comparison requires substantial literature work.

## Infer the object from the proof operations

Read the proof at the points where the same structure does work, rather than collecting similar-looking terminology. For each occurrence, identify the input object, the operation performed, the property that makes it legal, the gain it produces, and the defect or cost that must be controlled. Look for a common explanation of those operations.

Separate features of a chosen presentation from the structure the argument consumes. A coordinate, basis, cutoff, auxiliary complex, or lift may be essential to constructing the object without belonging in its intrinsic definition. Conversely, a normalization or compatibility condition that looks like bookkeeping may be what permits two operations to compose. Test this distinction by changing the presentation and reconstructing the particular operation used by the proof.

For an analogy, identify the missing native operation precisely. Do not merely seek a noun resembling a source object. Ask what replaces its multiplication, differentiation, multiplicity, positivity, pairing, comparison map, or transport law, and prove the relation that the target argument needs. If repeated application is proposed, calculate both its accumulated gain and its accumulated cost before treating iteration as the solution. A toy operation whose benefit survives while its cost was suppressed can suggest the wrong native object.

Use the hard proof as a collection of mathematical constraints on the definition. A candidate should explain why the working examples behave as they do, admit the operations actually used, and expose rather than hide the known obstruction. If no single candidate does this, identify which apparently shared mechanism was only an analogy, or which additional datum the construction requires. Return to the specific example or proof step that separates the candidates.

The resulting loop is substantive: reconstruct examples and operations; propose an object; construct its instances; recover the required arguments; inspect what remains difficult; revise the object or its role. Independent probes examine precise claims within that loop. They do not replace the constructions and deductions.

## Propose a precise object or definition

Write the candidate in terms of independently specified data. State its ambient objects, structure maps, equations or axioms, morphisms when needed, and the relevant equivalence relation.

Choose among a direct construction, an intrinsic characterization, a universal property, or an axiomatic class according to the mathematical purpose. If several presentations are useful, prove their equivalence rather than treating a common name as sufficient.

Check:

1. **Well-definedness:** required choices, representatives, limits, and constructions exist and give the claimed object.
2. **Nonvacuity:** important examples satisfy the definition for proved reasons.
3. **Discrimination:** the definition excludes or distinguishes the known obstructed cases when the mechanism requires this.
4. **Construction cost:** producing an instance does not merely assume the original target in another form.
5. **Operational content:** the definition supports the particular inference or operation for which it was introduced.
6. **Quantitative preservation:** constants, ranges, effective content, and uniformity needed by the target survive.

Do not demand every familiar closure property automatically. Identify the operations the intended argument uses and prove stability under those. Avoid adding decorative axioms that increase the construction burden without serving a mathematical purpose.

## Prove examples and derive consequences

Construct the candidate object in the known examples. Give the maps or data explicitly enough to verify the definition. For a toy-to-native proposal, identify what supplied each structure in the toy setting and construct its native counterpart.

Recover the established conclusions through the proposed concept. Write the new argument and locate which old proof steps it replaces. Distinguish a reorganized proof from a genuinely different mechanism.

For the original target, separate two obligations:

- Construct an instance of the proposed concept from the original hypotheses.
- Prove that such an instance implies the original conclusion.

Neither obligation supplies the other. A conditional abstract theorem is useful for parallel work, but the target remains open until the construction and application are both established.

When several consequences must hold simultaneously, construct one instance carrying all their required structures. Proving that one object admits the first operation and some other object admits the second does not supply their composition. Provide the compatibility maps or common choices, and verify any equality that is meant only after evaluation, passage to a quotient, or an identification of representations. Keep these different senses of equality explicit.

Compare with existing notions using proved maps, inclusions, equivalences, or explicit separating examples. Preserve attribution when the concept is known or the construction adapts a prior one.

## Probe the definition adversarially

Select tests that distinguish conceptual improvement from hidden assumptions:

| Probe | Question to resolve |
| --- | --- |
| Basic and degenerate examples | Does the definition admit only trivial objects or exclude the cases it was meant to explain? |
| Choice and presentation changes | Is the object intrinsic in the sense actually needed? |
| Required operations | Do products, limits, extensions, quotients, base changes, or other used operations preserve the necessary structure? |
| Near counterexample | Which defining feature blocks the known failure, and is that feature constructible? |
| Unused example | Does the definition explain a case not used to design it? |
| Target equivalence trap | Is a proposed axiom just the desired conclusion or an equally hard unconstructed premise? |
| Quantitative check | Has an apparently cleaner formulation dropped uniformity, effectivity, or a necessary bound? |
| Literature comparison | Is the proposed structure already available under another name? |

Choose only probes relevant to the object and intended proof. Treat success on examples as evidence for usefulness, not as a proof of every desired property. Prove each property consumed by the target separately.

When a probe fails, identify whether to revise the definition, change its construction, abandon the proposed role, or repair the intended theorem. Preserve valid mathematics through the salvage handoff. Do not rescue a failed concept by silently excluding the hard target instances.

## Decide whether to use the new concept

Require an explicit advantage supported by written mathematics: a difficult implication becomes a proved structural theorem; several repeated arguments follow from one justified mechanism; a construction becomes intrinsic; or an obstruction is resolved.

Compare the full burden, including establishing the definition's axioms, with the old proof. Moving the difficult work into an unproved existence assertion or concealing it inside terminology is not a simplification.

If a better definition changes a shared interface, identify and reopen its dependent proofs. Preserve the old version for comparison. Route a new complete argument to the ordinary review and semantic checks; concept invention does not bypass them.

## Required mathematical artifacts

Return:

1. **Candidate definition:** precise data, axioms or universal property, choices, and intended role.
2. **Construction results:** proofs that the relevant examples and target objects satisfy it, with missing constructions explicit.
3. **Comparison maps:** justified relationships with prior definitions and toy/native formulations.
4. **Recovered arguments:** complete derivations replacing identified source steps, with unchanged target content.
5. **Probe results:** examples, counterexamples, operations tested, and exact mathematical findings.
6. **Remaining obligations:** the concrete construction or implication still needed for the original target.

Use protocol evidence types and artifact locations. Distinguish a candidate definition, a proved structural result, a numerical indication, and a conjectural consequence. Do not declare originality or completion merely because the new language is compelling.

## Prompt templates

### Extract a concept

> Study these established examples, arguments, and obstructions. Identify the shared mechanism that does real proof work. Propose a precise intrinsic definition or object capturing it. State which old steps it should replace, construct the relevant examples, and identify any axiom that merely assumes the desired conclusion.

### Probe a definition

> Examine the candidate definition independently. Test nonvacuity, degenerate cases, dependence on choices, the operations used by the intended proof, and a relevant near counterexample. Try to separate the candidate from existing notions. Return exact examples and arguments, with proposed repairs distinct from diagnoses.

### Build the native object

> Translate this successful toy structure into the target setting. For every datum, operation, and structural property, construct the native counterpart or state the first missing construction. Prove that the counterpart yields the same decisive implication with the required quantitative scope. Do not substitute analogy for this transfer.

### Assess conceptual simplification

> Write the complete argument using this concept and compare its full construction burden with the source proof. Identify exactly what has been eliminated, unified, or newly explained. Preserve the original theorem and all quantitative requirements. If the difficult step has only moved into an unproved axiom, expose that obligation and continue the mathematical work.

### Interpolate a definition from difficult proofs

> Our authorized objective includes [CONCEPTUAL EXPLANATION OR THEORY]. Study [ESTABLISHED ARGUMENTS AND CONTRASTING EXAMPLES] at the points where their decisive operations occur. For each, identify the structure used, useful gain, compatibility, and quantitative cost. Propose a native object that explains those operations without importing the desired conclusion into an axiom. Construct the relevant instances and recover the stated consequences, including their simultaneous choices. Preserve the existing proofs. Return the new definition, constructions, recovered arguments, and the example or obstruction that should govern the next revision.
