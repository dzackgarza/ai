---
name: research-explain
description: Use when turning a mathematical argument or formal development into a complete readable exposition with independent review.
---

# Produce a complete mathematical exposition

Read [the exposition workflow](../../workflows/exposition.yml), [the section cycle](../../workflows/section.yml), [the distinct manuscript examinations](../../workflows/manuscript-review.yml), [the protocol](../../references/protocol.md), and [context boundaries](../../references/context.md). The YAML owns the section cycle, review stages, and delivery guards. Use the documented artifact and execution mechanics; do not create a second prose-defined transition graph.

As a stage worker, perform the assigned role and return its artifact and disposition. Let the native workflow dispatch subsequent roles. The templates below serve its authorized dispatcher; do not recursively relaunch skills to simulate stages.

## Establish mathematical authority

Receive the intended audience, required theorem statements, source proof versions, accepted definitions, dependencies, and attribution. If beginning before the underlying proof is closed, preserve that dependency; a draft cannot turn an unresolved argument into an established theorem.

Read the original mathematics. Treat outlines, summaries, and previous drafts as navigation, not evidence. Extract the dependency closure needed for the requested results. Identify common concepts, reusable tools, and private helpers so readers encounter each definition and hypothesis before its use.

Use the statement surface produced by [independent drafting, reconciliation and clause examination](../../workflows/statement-surface.yml). The formulation skill specifies that mathematical work. Preserve `subject.statement` as the original candidate and keep the separate interface document in `subject.statement_surface`. Later writers preserve that surface's hypotheses, quantifiers, constants, parameter dependencies, and conclusions. Propose a mathematical change explicitly rather than silently improving the prose into a different theorem.

Carry the clause correspondence into the manuscript: for each source hypothesis, conclusion, quantifier binding, common choice and uniformity requirement, identify the actual statement or setup passage that supplies it and its downstream consumers. Scope must remain explicit even when natural exposition redistributes clauses. The table locates the mathematics; its coverage alone does not prove semantic agreement.

## Write for understanding without deleting obligations

Organize around the objects and mechanisms that make the proof work. Explain why a construction is introduced, what each main lemma supplies, and where the decisive difficulty is resolved. Include the derivations required by the intended audience and cite imported results precisely.

Maintain provenance at the level of constructions, mechanisms, and proof ingredients. Rewriting a known argument does not transfer authorship. Distinguish the source's contribution, an adaptation, and any new argument.

Do not replace a missing proof by confident prose, an unexplained appeal to standardness, or a package of assumptions containing the hard step. Preserve all necessary compatibility, uniformity, and existence arguments. Keeping formulas while altering their surrounding hypotheses changes mathematics.

When compression repeatedly hides necessary structure, consider [simplification](../research-simplify/SKILL.md). A different proof can be better than a shorter description of the same opaque proof. Mathematical changes return to the appropriate proof and semantic examinations before adoption.

Before returning a proposal, select its least certain substantive sentence or inference. Quote it with its location, explain the exact mathematical uncertainty, inspect the source or derive the required implication, and correct any defect you find. Export this concrete investigation separately as material kind `self_check`. It is a targeted source for the fidelity examiner, not a favorable verdict or permission to leave a known gap in a deliverable. Keep it out of the cold reader's manuscript and context.

## Keep writing and integration distinct

Work in the assigned proposal scope. Only the authorized integrator produces the integrated manuscript version. The section cycle writes a proposal, integrates a versioned candidate, examines that exact candidate in separate fresh contexts, adjudicates the findings, and repeats the writing and integration when a correction is required. Integration selects the candidate to examine; it does not certify it.

A section's interface includes its statements, available prerequisites, definitions it owns, and results supplied to other sections. Synchronize complementary interfaces early. Do not merge mutually incompatible constructions merely because they use the same terminology.

For a section-planning assignment, return only mathematically useful units. Every item carries its exact assigned statements and consumer, relevant source argument, fixed `statement_surface`, required definitions, and compatible parameter choices. Choose diagnostic pilots when they resolve uncertainty about detail or interfaces; do not invent extra sections to fill a quota. Source materials must reach the actual writer and fidelity examiner, rather than existing only in a predecessor's private context.

The current `subject.manuscript` identifies the actual text to read. Mark additional intended deliverables or prerequisites with `reader_visible: true` on their material entries only when the manuscript explicitly declares them and they belong to its intended reader's context. A planner's report, an earlier proposal, a source proof being explained, a statement-surface note, and a private repair are not reader prerequisites. The native projections exclude those inherited manuscripts and notes from cold reading even when their material kind would otherwise be allowed.

After a revision, identify the changed mathematics and reader obligations. Reopen affected reviews rather than reusing favorable verdicts about earlier text. Retain valid evidence concerning unchanged content; a formatting-only correction need not restart every mathematical examination.

## Use genuinely distinct examinations

Dispatch independent reviewers in fresh agent processes or contexts. Roleplay within the writer's context is self-review, not an independent reader. Apply the native workflow's required roles and access rules:

- **Mathematical fidelity (`fidelity`):** read the actual source proof, target, fixed statement surface, manuscript, source correspondence and `self_check`. Check each proof-bearing claim against its evidence, including every clause's scope and every cited theorem's applicability. Investigate the writer's identified vulnerable sentence yourself. A proof that uses an unrelated source route is not automatically the argument being explained.
- **Fresh reader (`fresh_read`):** read the manuscript using its stated prerequisites. Withhold the source proof, statement-surface notes, writer's `self_check`, hidden repairs and sibling reports. Record every necessary definition or inference the text leaves the reader to supply. End by stating exactly what it proves and which mechanism proves it.
- **Explanatory prose (`prose`):** read the manuscript and fixed statement surface without the source proof or sibling verdicts. Examine substantive claims outside displayed statements, motivations, analogies, informal scope, and whether the mechanism is explained. If a claim needs source comparison, identify that exact obligation for fidelity examination; do not silently import a hidden explanation.
- **Statement ownership (`ownership`):** read the manuscript and fixed surface. Locate each principal definition and result, its actual proof and its consumers. Check object identity, input availability, common choices and parameter compatibility. Identify missing, duplicated, circular or incompatible responsibilities; names and labels alone do not establish the required implication.

Withhold sibling verdicts until independent reports are preserved. A fresh reader needing a hidden explanation has identified something to put into the manuscript; do not secretly explain it in chat and call the draft self-contained.

Adjudicate concrete findings and proposed repairs separately through [repair](../research-repair/SKILL.md). A correct diagnosis can have an incorrect proposed fix. A rejected objection needs an actual argument and independent confirmation of its assigned question. An expository correction returns to the writer; an unproved source implication returns to mathematical repair or exploration. After integration, inspect the current manuscript again: an earlier review of a proposal does not clear a changed integrated text. The assembled manuscript receives the same distinct examinations after cross-unit integration.

The manuscript adjudication returns `repair` with `next_action: explain` for a concrete writing correction, which repeats the native section cycle. An underlying mathematical gap returns `unresolved` with the specific `repair`, `explore`, or `sources` action. This distinction prevents repeated rewriting of an implication that still needs to be proved. A clear disposition requires current independent examination of each assigned obligation; it is not a vote among the readers.

## Decide delivery on the actual work

Deliver only when the exposition contains the necessary mathematics for its intended reader and its assigned findings have been addressed. A completed writing process, shorter document, compiled PDF, or favorable majority is not enough.

If the manuscript's mathematics changes, the goal's native-check and semantic-match obligations follow the changed target and dependencies. A readable proof of a weaker statement cannot fulfill the original goal. Refutation counts as resolution only when the goal authorizes settling the proposition rather than proving it.

## Outputs

Use the protocol to preserve:

1. Source/dependency map, reconciled statement surface, and clause-to-source-to-manuscript correspondence.
2. Proposed and integrated manuscript versions, with mathematical ownership.
3. Source attribution and exact correspondence for adapted arguments.
4. Frozen review packets, independent findings, and adjudicated repairs.
5. Delivery judgment for the actual final version.
6. Any mathematical change sent back to proof, semantic, or definition work.
7. The separate `self_check` artifact and its actual mathematical investigation, withheld from cold reading.

## Writer prompt

> Write [ASSIGNED UNIT] for [INTENDED AUDIENCE], establishing and explaining [FIXED STATEMENTS] from [EXACT STATEMENT SURFACE]. The authoritative mathematics is [SOURCE PROOF AND DEFINITION VERSIONS]; use [ALLOWED PREREQUISITES]. Read the actual argument and cite imported results precisely. Explain the purpose of each principal object and how the decisive implication works. Preserve hypotheses, quantifiers, parameter dependence, quantitative conclusions and every source clause at an explicit manuscript location. Identify and investigate the least certain substantive sentence, fix any defect, and return that self-check separately from the manuscript. Do not fill a gap with assertive prose or silently change the statement. If a better mathematical argument is needed, construct it for examination. Work only in [PROPOSAL SCOPE]; [INTEGRATOR] produces the integrated candidate. Return the complete section, exact source correspondence, separate self_check and any unresolved mathematical obligation through the supplied protocol.

## Fresh-reader prompt

> Read [FROZEN MANUSCRIPT VERSION] in order using only [STATED PREREQUISITES]. Do not read the source development, hidden repair notes, or other reviewers' conclusions. For each necessary definition, hypothesis, or inference that you must supply yourself, record the exact location and what is missing. Explain what each principal object is for and how the next step follows. Mathematical knowledge may help locate an omission; it must not silently repair the author's exposition. End with the exact theorem you believe the manuscript proves and the mechanism that proves it. Return findings tied to this snapshot. This is a fresh-context reading, not a role adopted by the author.

## Fidelity prompt

> Compare [EXACT INTEGRATED MANUSCRIPT] with [AUTHORITATIVE SOURCE PROOF] and [FIXED STATEMENT SURFACE]. Check every source-to-text clause correspondence, proof-bearing explanatory claim, citation, quantifier, uniformity requirement and consumer interface. Examine the writer's concrete self_check and reconstruct the disputed inference yourself. Read no sibling verdict. Give exact mathematical findings and separate proposed repairs from their diagnoses. Your verdict applies to this manuscript and surface together, not to an earlier proposal.
