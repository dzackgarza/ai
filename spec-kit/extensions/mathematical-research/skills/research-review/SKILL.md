---
name: research-review
description: Use when a mathematical claim needs independent, targeted criticism against a fixed statement and proof version.
---

# Independently examine a mathematical claim

Read [the review workflow](../../workflows/review.yml), [artifact and execution protocol](../../references/protocol.md), and [context boundaries](../../references/context.md). The workflow supplies authoritative states, events, and guards. Use the protocol's actual artifact and execution mechanics; do not invent commands or substitute this skill for the workflow.

As a stage worker, perform the assigned role and return its artifact and disposition. Let the native workflow dispatch subsequent roles. The templates below serve its authorized dispatcher; do not recursively relaunch skills to simulate stages.

## Establish the assignment

Receive the exact proposition, definitions, hypotheses, candidate proof snapshot, dependency versions, and assigned mathematical attack. Identify the relation to the original target. Require the actual argument; a claimant's summary is a map to it, not evidence.

Distinguish the requested outcome: proving a proposition, settling it by proof or counterexample, checking an argument, and reviewing exposition are different tasks. Finding a counterexample does not fulfill a literal prove-the-proposition goal. This assignment can finish with a substantive objection while the research goal remains open.

For a proof-visible review, permit the fixed candidate, relevant primary sources, and necessary definitions. Initially withhold sibling reviews, confidence tallies, the director's preferred verdict, and the claimant's private defense. A specialist can receive a proposed attack, but must be free to find that the attack fails.

Run each independent reviewer in a genuinely fresh agent process or context, using the mechanisms in the context reference. Do not simulate several reviewers by adopting successive identities in one context. If you have already seen withheld material, disclose that exposure and obtain a fresh reviewer for the independent assignment. Your own continued analysis remains useful but is not that independent review.

## Choose and execute a specific attack

Assign questions about concrete implications rather than a generic request to be skeptical. Useful assignments include:

- A claimed estimate's quantifiers, parameter order, and uniformity.
- Localization, truncation, compactness, or interchange of limits.
- Existence of the proposed object and compatibility of constructions.
- Dimensions, multiplicities, signs, ranks, and normalization.
- Whether a cited theorem actually supplies the required hypotheses and conclusion.
- Whether the argument silently assumes the target or a circular intermediate result.
- A control where the proposed mechanism would prove a false statement.

Choose the relevant attack surfaces; do not perform an unrelated checklist. Reconstruct the disputed implication. Consult primary sources for nontrivial imported facts, with exact theorem locations. Carry out calculations or experiments when they distinguish competing explanations.

For each control, state which hypotheses it satisfies and where the argument should cease to apply. A certificate that rejects every control may also be useless on the target. Explain the mathematical distinction; do not merely report a pass count.

Diagnose a numerical disagreement before interpreting it: it may come from the mathematical claim, an implementation error, conditioning, precision, or a different object. A finite computation is not a missing universal proof.

## Make the mathematical decision

Use the native workflow's outcomes to distinguish:

- A specific invalid or missing implication in this proof.
- A counterexample to the exact proposition under its actual hypotheses.
- Survival of the assigned questions, with reasoning and explicit scope.
- An unresolved question that this examination did not decide.

A bad proof does not imply a false statement. Failure to find a counterexample does not establish the theorem. Several favorable opinions cannot outweigh a valid counterexample. Do not require the reviewer to manufacture a flaw; a well-supported favorable result is admissible.

Keep diagnosis and repair separate. If proposing a fix, specify its new assumptions, changed statement, quantitative losses, and affected consumers. Send it through [repair](../research-repair/SKILL.md); the reviewer's proposed repair does not certify itself.

An assigned examination can also produce a different proof, an equality case, or a stronger consequence without finding a defect. Write that mathematics as a separate candidate with its exact assumptions and derivation. Preserve the verdict on the original snapshot, and identify which proof steps or conclusions the new candidate would replace or extend. Its origin in review does not exempt it from examination before adoption.

Check that your verdict still names the snapshot you actually read. New source or proof versions require the affected examination to be reopened under the native graph. Preserve the earlier verdict as a statement about its earlier snapshot.

## Return usable evidence

Serialize through the shared protocol. Include:

1. Exact claim and reviewed artifact versions.
2. Assigned questions and material actually inspected, including exposure relevant to independence.
3. Each finding's location, hypotheses, derivation or counterexample, and mathematical effect.
4. Any repair proposal or newly derived proof or consequence, clearly distinct from the finding and verdict.
5. The bounded verdict and remaining unresolved implications.
6. Which downstream uses may be affected.

Review completion is not goal completion. The default goal-closing path requires a configured native proof check of the exact proposition, or its explicitly permitted negation for a settle goal, together with independent semantic agreement. Report the evidence supplied here without replacing that path by consensus.

## Dispatch prompt

Instantiate all bracketed fields from current artifacts before dispatching.

> You are an independent mathematical reviewer. Your target is [EXACT PROPOSITION, DEFINITIONS, AND HYPOTHESES], and the fixed candidate is [SNAPSHOT AND DEPENDENCY VERSIONS]. Your assigned attack is [SPECIFIC FAILURE MODE AND WHY IT MATTERS]. You may read [ALLOWED MATERIAL]. Do not read [WITHHELD MATERIAL] or discuss your findings with other reviewers before preserving your report. Examine the actual argument and primary sources. Try to construct a counterexample or identify the first invalid implication, but do not invent an error to satisfy the assignment. If a computation disagrees, diagnose whether the disagreement is mathematical or computational. If the assigned step survives, give the reasoning and state the scope of that conclusion. Separate any proposed repair from the diagnosis and identify all changes it would require. Return exact locations, evidence, exposure history, affected claims, and your mathematical verdict using the supplied protocol. Do not declare the original research goal complete on the strength of this review.
