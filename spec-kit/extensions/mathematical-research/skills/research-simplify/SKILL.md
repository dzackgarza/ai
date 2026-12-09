---
name: research-simplify
description: Use when a proof, construction, or definition may be replaced by a simpler complete mathematical mechanism without weakening the target.
---

# Simplify the mathematics

Read [the concepts workflow](../../workflows/concepts.yml), [the exploration workflow](../../workflows/exploration.yml), [the protocol](../../references/protocol.md), and [context boundaries](../../references/context.md). Use their native transitions, ownership, and artifact mechanics. This skill guides mathematical choices; it does not supply an automatic score proving that a workflow or simplification is effective.

As a stage worker, perform the assigned role and return its artifact and disposition. Let the native workflow dispatch subsequent roles. The templates below serve its authorized dispatcher; do not recursively relaunch skills to simulate stages.

## Fix what must be preserved

Receive the exact target statements, definitions, quantitative conclusions, source proof, and consumers. Read the actual proof dependencies. Determine which complications carry mathematical content and which arise from representation or bookkeeping.

Distinguish three possible results:

1. Reorganizing or explaining an existing argument more clearly.
2. Giving a different complete proof of the same required result.
3. Finding a new mechanism or definition that supports a more systematic argument.

Do not call a renamed helper, hidden long proof, or omitted estimate a new mechanism. A shorter file that merely calls the unchanged hard theorem may be useful software organization, but does not by itself simplify that theorem's mathematical proof.

Keep the required target fixed. A stronger intermediate statement can be weakened if its actual consumers still follow. Weakening the final target, losing uniformity, or changing the mathematical objects requires a separate target decision; it is not simplification of the requested result.

## Find substantive candidates

Identify the few constructions or implications doing most of the work. Look for repeated estimates, unnecessarily strong interfaces, parameters coupled without need, auxiliary objects whose purpose can be expressed intrinsically, and known results that replace hand-built arguments.

Use mathematically distinct candidates when parallel work is useful: a different representation, dual quantity, sharper interface, existing theorem, different proof architecture, or better organizing definition. State which source steps each candidate would replace and what would expose failure.

Use primary literature to identify existing mechanisms and definitions. Preserve attribution. Independence of local rediscovery does not make an established construction original.

Choose candidates for the value of the next mathematical investigation. Do not generate a Cartesian product of every possible variation or keep renaming the same missing lemma. Reopen a failed route only with a concrete reason that addresses its recorded obstruction.

## Complete and challenge the replacement

Write the full replacement argument, including its interfaces and quantitative effects. Prove that each affected consumer still receives its required inputs. Attempt to break the proposed simplification with cases that stress its assumptions, degeneracies, limits, or constants.

For a new definition, construct examples satisfying it; identify examples excluded; recover the required results; and explain which new deductions it supports. Check that applicability or existence of the defined structure has not simply assumed the original target. Compare it with existing definitions before claiming conceptual novelty.

Preserve the valid source argument while alternatives are being developed. A failure of the new proof does not invalidate an existing independent proof. Retain a rejected candidate's exact obstruction and valid residue; do not promote its unproved assertions into shared mathematics.

## Obtain independent examination

Use the examinations required by the native workflow for the same precise candidate version. Reviewers must run in genuinely fresh processes or contexts. A self-critique by the explorer is useful but cannot serve as an independent audit. Withhold sibling verdicts until each independent result is preserved.

Give a correctness reviewer the proposed replacement, its target, and necessary sources. Give an interface reviewer the exact consumers, parameter constraints, and semantic correspondence to preserve. Mathematical roles may differ from these examples when the candidate demands a different attack.

Do not combine a favorable verdict about candidate A with a favorable verdict about candidate B to accept either. Adjudicate concrete objections and repairs through [repair](../research-repair/SKILL.md). Do not adopt by vote or by the director's enthusiasm.

For a changed proof or definition, refresh affected native proof checks and obtain semantic agreement for the required target. For exposition-only reorganization, preserve valid proof evidence and independently examine the new presentation through [exposition](../research-explain/SKILL.md).

A proposed improvement counts only after the replacement mathematics is complete and the required examinations apply to the actual adopted version. Native-checked proof of a different proposition does not complete the original goal. A checked negation is a goal-closing outcome only when settlement is permitted.

## Decide the next investigation

Continue while a different mechanism, unresolved objection, or discriminating example can change the decision. Stop spending effort on a candidate when the same unproved implication is merely restated. A judgment of diminishing mathematical yield is not a numerical certificate that no better proof exists.

Keep the source proof if a replacement fails. If a useful definition or side theorem emerges, record it separately and explain its relation to the target; do not treat it as completion of the original obligation.

## Outputs

Use the protocol's current artifacts and events. Supply:

- Fixed target and source proof/definition versions.
- Candidate classification: exposition, different proof, or new mechanism/definition.
- Full replacement argument and exact source steps displaced.
- Consumer and parameter correspondence; any new assumptions or obligations.
- Adversarial examples and independently examined findings.
- Evidence for actual improvement after the mathematics is established.
- Adoption decision for the exact version, or retained obstruction and reopening condition.

## Simplification prompt

> Simplify the argument for [EXACT TARGET] from [SOURCE PROOF AND DEFINITIONS] while preserving [HYPOTHESES, QUANTITATIVE CONTENT, AND CONSUMERS]. Identify the few mechanisms carrying the proof. Propose [ASSIGNED MATHEMATICAL LEVER] and explain which source steps it replaces. Write the complete replacement argument, inspect the relevant primary literature, and try seriously to break the candidate. Check every affected consumer and parameter dependency. Do not count hidden work, renamed helpers, omitted estimates, or a weakened target as a mathematical improvement. Preserve the original valid argument. Return the new proof, exact correspondence, attribution, self-critique, and unresolved obligations for independent examination through the supplied protocol.

## Definition-search prompt

> Study [ESTABLISHED EXAMPLES AND PROOFS] to find an intrinsic definition organizing [SHARED MATHEMATICAL MECHANISM]. Propose the definition, construct examples satisfying it, identify what it excludes, and recover [REQUIRED RESULTS]. Explain whether a hard obligation has merely moved into existence or applicability of the new structure. Compare with existing definitions in primary sources. Test the definition on [DISCRIMINATING CASES]. Preserve the original target and its consumers. Return the definition, complete constructions and deductions, source comparison, and exact failures or new obligations. A name for the desired conclusion is not a solution.

## Independent-audit prompt

> Independently assess [FIXED SIMPLIFICATION VERSION] for [ASSIGNED OBLIGATION]. Read [ALLOWED SOURCE AND CONSUMER PACKET]; withhold [OTHER AUDIT VERDICTS] until your result is preserved. Determine whether the replacement establishes the unchanged target and preserves the required interfaces. Identify any work hidden rather than removed. Give mathematical reasons for accepting the replacement, rejecting it, or requiring a specific correction. Your conclusion concerns this exact candidate, not other proposals in the search.
