---
name: research-reconstruct
description: Use when independently reproving a precise statement or reconstructing a prior argument to identify a reusable mathematical mechanism.
---

# Reconstruct an argument

Read [the review workflow](../../workflows/review.yml) for independent reproof, or [the exploration workflow](../../workflows/exploration.yml) for source-directed reconstruction. Read [the protocol](../../references/protocol.md) and [context boundaries](../../references/context.md) before dispatch or artifact creation. Follow their native state and execution mechanics.

As a stage worker, perform the assigned role and return its artifact and disposition. Let the native workflow dispatch subsequent roles. The templates below serve its authorized dispatcher; do not recursively relaunch skills to simulate stages.

## Select the mathematical purpose

Choose explicitly between two assignments:

| Assignment | Initial context | Result sought |
|---|---|---|
| Statement-only reproof | Exact statement, definitions, permitted background | An independently developed proof, counterexample, or precisely located unresolved obligation |
| Reconstruction of prior work | Specified primary source and its actual hypotheses | A faithful derivation and an exact account of what transfers to the present problem |

Do not conflate independent reproof with independent discovery. Reconstructing an existing argument requires attribution even if the reconstruction uses different notation. An alternative derivation also does not, by itself, establish novelty.

## Use reconstruction to change the argument

Commission independent reconstruction when a precise statement can be posed from permitted inputs, including while proof-visible reviewers are examining a candidate. The relevant question is whether the statement has an independently derivable argument, not whether every part of the first argument has already been cleared. The native review round can launch these investigations together and compares only their preserved results. Reuse a preserved complete derivation when its statement and background dependencies are unchanged. Repeat an unresolved reconstruction for a distinct question or new mathematical input, not merely because a local repair changed another proof. A counterexample or exact defect found in reconstruction demands resolution; inability to discover a proof is not itself a defect in a valid candidate. Any independent reconstruction expressly required by the original completion contract remains required.

Select the exact mathematical unit. A source estimate, finite-dimensional inequality, or transfer lemma may be more informative to reconstruct than the full theorem, provided it is commissioned with its own exact statement and its relation to the original target. The current subject, hypotheses, and dependency binding stay fixed during that assignment. If a task names the whole theorem, deriving only a useful lemma leaves that assignment unresolved.

State which inputs are available independently and which remain conditional. When a source estimate is under review elsewhere, either reconstruct it too or state the deduction conditional on that estimate; another worker's pending task does not make it an established import. Select background for its mathematical necessity, without embedding the candidate's chosen route or its repair in a definition, source list, or proposed attack.

Do not tell the reconstructor which auxiliary premise the reviewers suspect. A fresh derivation may avoid it, prove it, reveal a different failure, or recover the same gap independently. Preserve those distinctions when comparing the results. A reconstruction is an investigation capable of finding new mathematics, not a request to agree with the first proof.

## Preserve independence where it is required

For statement-only reproof, withhold the candidate proof, its key hints, the claimant's explanation, sibling verdicts, and research notes that disclose the route. Provide enough definitions and accepted background to pose the exact question. Do not hide a necessary hypothesis merely to make the assignment look more independent.

Use a genuinely fresh agent process or context. A context that has already read the candidate cannot become blind by being told to forget it or by adopting a new persona. If prohibited material is encountered, preserve the derivation and record the exposure; obtain another fresh context for any still-required blind examination.

Resolve source access from the explicit assignment. In a blind reconstruction, permitted background literature is usable, but searching directly for a withheld proof violates the assignment. In source reconstruction, inspect the named original argument and relevant dependencies; do not substitute a secondary summary.

## Reconstruct the mathematics

Start by fixing objects, quantifiers, domains, parameter dependencies, and the exact conclusion. Identify whether the task is proving the statement or settling it. A negative result can settle an authorized question, but cannot be called a successful proof of the original proposition.

Build the argument from the permitted inputs. Prefer established mechanisms where applicable and cite them precisely. If a premise is missing, distinguish among a missing library result, an imported theorem needing verification, an actual mathematical gap, and a false statement.

For source reconstruction, write the source's hypotheses and conclusion before attempting transfer. Identify its decisive mechanism, not just its sequence of headings. Explain the role of each auxiliary construction. Recover a simple example where that mechanism works and a contrasting example exposing the proposed transfer's difficulty when useful.

For transfer to a new setting, map the source's objects, estimates, operations, and compatibility requirements to their proposed counterparts. Locate the first implication that does not transfer. Do not replace the obstacle with an assumption package that already contains it.

For statement-only reproof, preserve your complete derivation or counterexample before opening the original proof. An unexpected argument is welcome; the target's meaning remains fixed. A proof of a modified statement must be recorded separately with the missing implication to the target.

## Compare after the independent result is preserved

Only then permit access to the original argument, if the assignment calls for comparison. Compare hypotheses, proof mechanisms, normalizations, dependencies, and actual conclusions. Explain whether disagreement concerns truth, proof completeness, scope, or notation.

If the reconstruction gives a simpler complete proof, preserve that proof as a candidate for the final argument, with its source and authorship. Compare its actual advantages and obligations with the earlier proof before adoption. Agreement is not the only useful outcome of reconstruction; a new derivation can change the mathematics that is ultimately presented.

Compare the two proofs at their decisive implications. Determine which difficult premises each truly uses, which representation makes an implication immediate, and whether their quantitative requirements match. If the new proof omits a disputed auxiliary object, verify that every consumer needs only the invariant or estimate it supplies. If it yields an equality case, sharper hypothesis, or further consequence, write that result separately with its derivation and identify how it can improve the original target.

Keep the original examination verdict intact. A complete replacement for a defective proof goes through repair and examination of its affected consumers; it does not retroactively clear the defective snapshot. Conversely, a failed reconstruction does not outweigh a valid original proof or refute the statement. Specify the precise mathematical question the attempt left open.

An independently reproduced error is still possible. Route a concrete discrepancy through [review](../research-review/SKILL.md) or [repair](../research-repair/SKILL.md). Do not average confidence or count agreeing derivations as certification.

The default goal-closing criterion remains a native-checked proof of the exact proposition, or its explicitly permitted negation for a settle goal, plus independent semantic agreement. An informal reconstruction supplies mathematics to that path; it does not replace it.

## Outputs

Use the protocol's artifacts and events. Supply:

- Exact assignment and allowed inputs, with exposure actually incurred.
- Reconstructed statement and proof or counterexample; unresolved implications when any remain.
- Sources and attribution for all imported or reconstructed mechanisms.
- For a transfer: an explicit object/assumption/step correspondence and first failed implication.
- For a blind reproof: the preserved pre-comparison result and subsequent comparison separately.
- Consequences for the intended target without crediting a different statement as its completion.

## Statement-only dispatch prompt

> Reconstruct a proof or find a counterexample to [EXACT STATEMENT] with definitions [DEFINITIONS] and hypotheses [HYPOTHESES]. Your permitted background is [BACKGROUND AND SOURCES]. Do not read [CANDIDATE PROOF, NOTES, HINTS, AND VERDICTS] before preserving your own result. You are operating in a fresh context; disclose any exposure that changes that condition. Fix quantifier order, domains, and parameter dependence. Use established mathematics where it is permitted and cite its precise source. If an extra premise is needed, explain why and identify the exact unresolved implication; a proof of a modified statement does not establish this one. Preserve your derivation before comparison. Return the argument or counterexample, dependencies, remaining gaps, and exposure record through the supplied protocol. The assignment is [PROVE OR SETTLE]; do not substitute one completion condition for the other.

## Source-reconstruction dispatch prompt

> Read [PRIMARY SOURCE AND EXACT LOCATIONS] and reconstruct the argument for [SOURCE STATEMENT]. Check its actual hypotheses and dependencies. Explain the decisive mechanism and why its auxiliary objects are needed. Our intended problem is [TARGET]. Map the source's objects and proof steps to this setting, identify what survives, and isolate the first implication requiring new mathematics. Use a fully solved toy example or a diagnostic counterexample if it clarifies that boundary. Attribute the original argument to its authors and distinguish reproduction, adaptation, and any new claim. Return the faithful reconstruction, transfer map, source references, and exact remaining obligation through the supplied protocol.

The use of reconstruction during diagnosis and repair is inferred from the [zeta campaign account, opening chapter §§7 and 9](https://assets.claude.com/d7f3ecf1d01392d887f8bc974ca187e2a121b1ed.pdf#page=11), where independent derivations ran before all surrounding work was complete. This package preserves that interaction without treating simultaneous work as evidence that its unsupplied premises hold.
