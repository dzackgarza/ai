---
name: research-explain
description: Use when turning a mathematical argument or formal development into a complete readable exposition with independent review.
---

# Produce a complete mathematical exposition

Read [the exposition workflow](../../workflows/exposition.yml), [the protocol](../../references/protocol.md), and [context boundaries](../../references/context.md). The YAML owns the section cycle, review stages, and delivery guards. Use the documented artifact and execution mechanics; do not create a second prose-defined transition graph.

As a stage worker, perform the assigned role and return its artifact and disposition. Let the native workflow dispatch subsequent roles. The templates below serve its authorized dispatcher; do not recursively relaunch skills to simulate stages.

## Establish mathematical authority

Receive the intended audience, required theorem statements, source proof versions, accepted definitions, dependencies, and attribution. If beginning before the underlying proof is closed, preserve that dependency; a draft cannot turn an unresolved argument into an established theorem.

Read the original mathematics. Treat outlines, summaries, and previous drafts as navigation, not evidence. Extract the dependency closure needed for the requested results. Identify common concepts, reusable tools, and private helpers so readers encounter each definition and hypothesis before its use.

Create or use the reconciled statement surface required by the native workflow. Resolve different formulations mathematically. Later writers must preserve that surface's hypotheses, quantifiers, constants, parameter dependencies, and conclusions. Propose a statement change explicitly rather than silently improving the prose into a different theorem.

## Write for understanding without deleting obligations

Organize around the objects and mechanisms that make the proof work. Explain why a construction is introduced, what each main lemma supplies, and where the decisive difficulty is resolved. Include the derivations required by the intended audience and cite imported results precisely.

Maintain provenance at the level of constructions, mechanisms, and proof ingredients. Rewriting a known argument does not transfer authorship. Distinguish the source's contribution, an adaptation, and any new argument.

Do not replace a missing proof by confident prose, an unexplained appeal to standardness, or a package of assumptions containing the hard step. Preserve all necessary compatibility, uniformity, and existence arguments. Keeping formulas while altering their surrounding hypotheses changes mathematics.

When compression repeatedly hides necessary structure, consider [simplification](../research-simplify/SKILL.md). A different proof can be better than a shorter description of the same opaque proof. Mathematical changes return to the appropriate proof and semantic examinations before adoption.

## Keep writing and integration distinct

Work in the assigned proposal scope. Only the authorized integrator changes the canonical manuscript. Freeze the actual proposal packet for review according to the protocol; reviewers must identify the version they read.

A section's interface includes its statements, available prerequisites, definitions it owns, and results supplied to other sections. Synchronize complementary interfaces early. Do not merge mutually incompatible constructions merely because they use the same terminology.

After a revision, identify the changed mathematics and reader obligations. Reopen affected reviews rather than reusing favorable verdicts about earlier text. Retain valid evidence concerning unchanged content; a formatting-only correction need not restart every mathematical examination.

## Use genuinely distinct examinations

Dispatch independent reviewers in fresh agent processes or contexts. Roleplay within the writer's context is self-review, not an independent reader. Apply the native workflow's required roles and access rules:

- **Mathematical fidelity:** compare the manuscript with authoritative statements, proofs, and sources.
- **Fresh reader:** read only the manuscript and its stated prerequisites; record every necessary definition or inference the text leaves the reader to supply.
- **Explanatory prose:** inspect claims in prose, scope, motivation, and whether the mechanism is understandable.
- **Statement ownership:** verify that necessary definitions and results have one clear location and usable interfaces.

Withhold sibling verdicts until independent reports are preserved. A fresh reader needing a hidden explanation has identified something to put into the manuscript; do not secretly explain it in chat and call the draft self-contained.

Adjudicate concrete findings and proposed repairs separately through [repair](../research-repair/SKILL.md). A correct diagnosis can have an incorrect proposed fix. The delivery examination must concern the final integrated version required by the native workflow.

## Decide delivery on the actual work

Deliver only when the exposition contains the necessary mathematics for its intended reader and its assigned findings have been addressed. A completed writing process, shorter document, compiled PDF, or favorable majority is not enough.

If the manuscript's mathematics changes, the goal's native-check and semantic-match obligations follow the changed target and dependencies. A readable proof of a weaker statement cannot fulfill the original goal. Refutation counts as resolution only when the goal authorizes settling the proposition rather than proving it.

## Outputs

Use the protocol to preserve:

1. Source/dependency map and reconciled theorem statements.
2. Proposed and integrated manuscript versions, with mathematical ownership.
3. Source attribution and exact correspondence for adapted arguments.
4. Frozen review packets, independent findings, and adjudicated repairs.
5. Delivery judgment for the actual final version.
6. Any mathematical change sent back to proof, semantic, or definition work.

## Writer prompt

> Write [ASSIGNED UNIT] for [INTENDED AUDIENCE], establishing and explaining [FIXED STATEMENTS]. The authoritative mathematics is [SOURCE PROOF AND DEFINITION VERSIONS]; use [ALLOWED PREREQUISITES]. Read the actual argument and cite imported results precisely. Explain the purpose of each principal object and how the decisive implication works. Preserve hypotheses, quantifiers, parameter dependence, and quantitative conclusions. Do not fill a gap with assertive prose or silently change the statement. If a better mathematical argument is needed, propose it explicitly for examination. Work only in [PROPOSAL SCOPE]; [INTEGRATOR] owns the canonical manuscript. Return the complete section, source correspondence, and any exact unresolved mathematical obligation through the supplied protocol.

## Fresh-reader prompt

> Read [FROZEN MANUSCRIPT VERSION] in order using only [STATED PREREQUISITES]. Do not read the source development, hidden repair notes, or other reviewers' conclusions. For each necessary definition, hypothesis, or inference that you must supply yourself, record the exact location and what is missing. Explain what each principal object is for and how the next step follows. Mathematical knowledge may help locate an omission; it must not silently repair the author's exposition. End with the exact theorem you believe the manuscript proves and the mechanism that proves it. Return findings tied to this snapshot. This is a fresh-context reading, not a role adopted by the author.
