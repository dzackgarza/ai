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
