---
name: research-repair
description: Use when a mathematical objection or proposed repair needs adjudication, a complete correction, and independent re-examination.
---

# Adjudicate and repair a mathematical argument

Read [the repair workflow](../../workflows/repair.yml), [the review workflow](../../workflows/review.yml), [the protocol](../../references/protocol.md), and [context boundaries](../../references/context.md). Use the native graph for transitions and the protocol for snapshots, actors, and execution. Do not invent a parallel approval system.

As a stage worker, perform the assigned role and return its artifact and disposition. Let the native workflow dispatch subsequent roles. The templates below serve its authorized dispatcher; do not recursively relaunch skills to simulate stages.

## Fix the issue and its scope

Receive the exact claim, its proof version, the objection, supporting calculations or sources, and any proposed repair. Read the underlying mathematical artifacts. Identify the original target and its completion condition before changing anything.

Separate these questions:

1. Is the objection valid against the stated proof version?
2. If valid, does it invalidate a proof step, a dependency, or the proposition itself?
3. Does the proposed repair fix that defect?
4. Does the repair preserve the required hypotheses, conclusion, quantitative strength, and downstream uses?

Disagreement between reviewers is resolved by mathematics. Reproduce the disputed implication or counterexample; do not adjudicate by seniority, confidence, eloquence, or majority.

## Assign distinct responsibilities

An adjudicator may read the original proof and all relevant findings. Earlier reviewer blindness can end after their independent reports are preserved. The adjudicator must not pretend to be a new blind reviewer of material already seen.

Give a repair worker the validated defect, original argument, necessary sources, and exact statement to preserve. Permit a different construction or proof route. Do not force defense of the director's suggested fix.

Obtain the required confirmation from a genuinely fresh reviewer process or context. The author of a repair can self-critique it, but cannot simulate independent confirmation in the same context. Pass the revised artifact and affected obligations, withholding earlier verdicts where the independent assignment requires it.

## Produce a complete mathematical correction

For an unsupported objection, show the precise reason it does not apply. Rejecting one objection does not certify the rest of the proof.

For a proof defect, locate the first failed implication and determine its consumers. A false intermediate statement may require a new lemma, a different estimate, or replacement of the construction. Supply the revised derivation itself, not a request that someone later fill the gap.

Treat missing uniformity, changed quantifier order, and altered dependence of constants as mathematical changes. If a local correction cannot recover the target, return the exact unresolved obligation to exploration and continue work toward that target. A weaker theorem is a separate claim unless its implication to the required target is proved.

If the objection supplies a counterexample, verify every hypothesis and the failed conclusion. A counterexample to one mechanism does not refute the target proposition. Refuting the target resolves an explicitly authorized settle goal; it does not satisfy a literal prove-the-target task.

Preserve valid independent proofs and results when one proof path fails. Use the protocol's dependency distinctions: changing a proof while retaining a previously established statement does not automatically invalidate every consumer. Changing a definition or statement requires reassessment of the consumers that use its changed meaning.

## Re-examine and integrate

Create a new candidate version for a mathematical correction. Specify which earlier findings it addresses, which assumptions or definitions changed, and which uses require rechecking. Old verdicts remain about old snapshots.

Confirm the repair's actual reasoning, then check affected downstream implications. For formal artifacts, run the configured native proof-checking path for the revised target and dependencies; obtain semantic agreement for any changed formulation. A build result for an earlier version is insufficient.

Integrate only the examined version through the authorized canonical-artifact role. Do not edit the record to make the prior failed attempt appear successful. The research goal closes only through its configured exact-proposition check and semantic-match criterion, including a negation only when that outcome is permitted.

## Outputs

Serialize according to the shared protocol:

- Finding identity, proof snapshot, and exact disputed implication.
- Reasoned decision on the diagnosis, separate from the decision on the proposed repair.
- Complete corrected argument or a verified counterexample with exact scope.
- Changes to statements, definitions, parameter choices, and dependencies.
- Affected consumers and the reassessment each requires.
- Independent confirmation and native-check/semantic evidence where required.
- Any remaining target obligation; do not mark it completed by a side result.

## Adjudication prompt

> Examine [FINDING] against [CLAIM AND FIXED PROOF VERSION]. Read [SOURCE ARTIFACTS AND RELEVANT REPORTS]. Decide whether the diagnosis is correct by reconstructing the disputed reasoning. Then separately examine [PROPOSED REPAIR, OR NONE]. Determine whether it fixes the defect without changing the required statement, hypotheses, quantifier order, normalization, constant dependence, or downstream use. Produce the mathematical correction when possible. If a different theorem is required, state that dependency explicitly. Distinguish a defective proof, a failed mechanism, and a false target. Return reasoned decisions and exact artifacts through the supplied protocol; do not vote on the reviewers.

## Repair prompt

> Repair [VALIDATED DEFECT] in [PROOF SNAPSHOT] while establishing [EXACT REQUIRED PROPOSITION]. Use [AVAILABLE DEFINITIONS AND SOURCES]. The proposed mechanism is revisable; the target's meaning is not. Write the complete replacement argument and identify every changed mathematical dependency and affected consumer. Do not replace the task by a weaker statement or hide the defect behind a new assumption. If the local route fails, produce the precise obstruction and identify the mathematical obligation needed by the next route. Submit the revised candidate for independent examination; self-review is not independent confirmation.

## Confirmation prompt

> Independently examine [REVISED SNAPSHOT] for [AFFECTED OBLIGATIONS]. Your context is [ALLOWED PACKET]; initially withhold [EARLIER VERDICTS AND CLAIMANT COMMENTARY]. Check that the corrected argument establishes the exact target and that its consumers still receive what they require. Do not accept the repair because an adjudicator recommended it. Return an actual derivation, a concrete remaining defect, or a precisely bounded conclusion, tied to the version you inspected.
