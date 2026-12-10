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

## Derive the examination from the candidate

The director must first read the proof's decisive implications. A category such as localization, uniformity, or linear algebra identifies an area; it does not yet give a reviewer a mathematical task. Write each proposed attack as four connected parts:

1. **Mathematical hinge:** the precise implication, its location, and the conclusion that consumes it.
2. **Relevant hypotheses:** the assumptions, object identities, normalization, parameter range, and order of choices on which that implication depends.
3. **Discriminating construction:** an explicit starting family, alternative derivation, source theorem, or calculation that could decide the suspected failure. Explain how to instantiate it under the relevant hypotheses.
4. **Outcome interpretation:** what a violation would invalidate, what survival would establish, and what would remain open.

For a localization claim, specify what may enter from outside the window, how to concentrate admissible examples near its boundary, and the error that must dominate that contribution. For an imported moment estimate, ask the reviewer to derive the exact required range from the cited theorem and locate any additional hypothesis; the paper's title or a familiar constant is insufficient. For a structural inequality, specify the allowed blocks and normalization before seeking an extremizer. These are patterns for designing the candidate's actual question, not a checklist to run on every proof.

Choose attacks that answer different mathematical questions. Two agents restating the same estimate are not complementary just because their role labels differ. Keep the director's confidence, preferred answer, and earlier reviewer conclusions out of the independent assignment. A proposed construction is a hypothesis to examine, not an instruction to make it fail.

In the native round, use the existing integration role to prepare these questions. Each proof-visible work item records `mathematical_hinge`, `relevant_hypotheses`, `discriminating_construction`, and `outcome_interpretation` as substantive strings in its `constraints`; the round turns their contents into the reviewer's neutral `attack`. Supply deliberately selected materials and retain the exact original subject and dependency binding. The planner's report remains outside the reviewers' visible context.

Commission a statement-only reconstruction of that same fixed statement when it can decide a distinct mathematical uncertainty, and launch it alongside the proof-visible attacks. It can independently expose a false auxiliary premise or find a replacement argument while other investigators diagnose the candidate. Its derivation must be preserved before comparison. Do not wait for unanimous clearance to ask whether the statement admits another proof; do wait for the replacement's own obligations to be established before adopting it. Reuse a preserved complete derivation when its statement and background dependencies are unchanged. A repair to the candidate proof alone does not require another independent invention. When an earlier reconstruction is unresolved, repeat it only for a new discriminating question or changed input. An explicit reconstruction requirement in the original completion contract still has to be fulfilled; omitting a redundant attempt does not waive it. If the useful question concerns only an intermediate lemma, first commission that exact lemma as its own mathematical subject; do not label a proof of that lemma as a reconstruction of the whole theorem.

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

When the defect concerns an auxiliary construction, ask what the final argument actually needs from it. A proof may use only an invariant that survives a change of coordinates, although its exposition demanded an unnecessary metric or conditioning estimate. Derive that invariant argument and check its quantitative consumers. When seeking a stronger consequence of a valid lemma, examine which components are assigned to each side of its decomposition; a limitation of one assignment need not be a limitation of the lemma.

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

> You are an independent mathematical reviewer. Your target is [EXACT PROPOSITION, DEFINITIONS, AND HYPOTHESES], and the fixed candidate is [SNAPSHOT AND DEPENDENCY VERSIONS]. Examine [EXACT INFERENCE AND LOCATION], which is used to obtain [CONSUMER CONCLUSION], under [RELEVANT HYPOTHESES AND QUANTITATIVE RANGE]. Start by investigating [EXPLICIT CONSTRUCTION, DERIVATION, OR SOURCE COMPARISON]; explain which outcomes would invalidate the inference and which would leave it unresolved. You may read [ALLOWED MATERIAL]. Do not read [WITHHELD MATERIAL] or discuss your findings with other reviewers before preserving your report. Examine the actual argument and primary sources. Try to construct a counterexample or identify the first invalid implication, but do not invent an error to satisfy the assignment. If a computation disagrees, diagnose whether the disagreement is mathematical or computational. If the assigned step survives, give the reasoning and state the scope of that conclusion. Separate any proposed repair or alternative proof from the diagnosis and identify all changes it would require. Return exact locations, evidence, exposure history, affected claims, and your mathematical verdict using the supplied protocol. Do not declare the original research goal complete on the strength of this review.

The allocation and overlapping reconstruction procedures adapt the [zeta campaign account, opening chapter §§7 and 9](https://assets.claude.com/d7f3ecf1d01392d887f8bc974ca187e2a121b1ed.pdf#page=11). The finite native routing and the four work-item fields are this package's implementation choices; the historical briefs were research memos, not these fields.
