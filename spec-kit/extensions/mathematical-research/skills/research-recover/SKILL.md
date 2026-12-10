---
name: research-recover
description: Use when research is interrupted, blocked, saturated, or awaiting external examination and must resume without losing evidence or changing its goal.
---

# Recover work and choose a substantive continuation

Read [the protocol](../../references/protocol.md) and [context boundaries](../../references/context.md). Then read the originating native workflow: [exploration](../../workflows/exploration.yml), [review](../../workflows/review.yml), [repair](../../workflows/repair.yml), [formalization](../../workflows/formalization.yml), [exposition](../../workflows/exposition.yml), or [concepts](../../workflows/concepts.yml). Use that graph's actual recovery, saturation, or handoff stage and its documented mechanics. Do not invent status commands or create an independent scheduler.

As a stage worker, perform the assigned role and return its artifact and disposition. Let the native workflow dispatch subsequent roles. The templates below serve its authorized dispatcher; do not recursively relaunch skills to simulate stages.

## Identify what actually stopped

Distinguish:

| Condition | Recoverable evidence | Appropriate question |
|---|---|---|
| Process failure or output limit | Checkpoints, permitted execution records, tool results | What work survived for a fresh worker's recovery packet? |
| Quota, unavailable tool, or inaccessible source | Current artifacts and operational error | Which capability is unavailable, and what authorized work can continue? |
| Mathematical block | Exact missing implication or input | Which new mathematical action could resolve it? |
| Review saturation | Existing findings and attempted attacks | Would another examination add different information? |
| External examination pending | Handoff and precise expert question | What response is needed, and what can proceed independently? |

A failed process is not evidence against its mathematics. An intact partial file is not evidence that its unwritten portion was finished. A counterexample to a route, inability to prove a lemma, and unavailable compute are different conditions.

## Recover the actual state

Inspect the current native execution state, target revision, active ownership, transcript availability, and surviving mathematical artifacts through supported tools. Locate the last complete derivation, unresolved finding, and unfinished obligation. Inspect possible interrupted writes before using them as evidence.

Inspect the native run before requesting another assignment, so a still-running job is not duplicated. Resuming native workflow state is distinct from resuming an agent session. This package dispatches a fresh worker invocation without session resume. Supply that worker a curated recovery packet containing the surviving mathematical artifacts and authorized execution evidence. Do not claim transcript continuity or unrestricted access to the predecessor's context.

Preserve authoritative work and other actors' changes. Do not erase working trees, replace canonical artifacts with an old checkpoint, or alter a completion marker to conceal a failure. Reconcile changed inputs by their mathematical scope and the protocol's version rules.

Keep unaffected evidence. A defect in one proof does not withdraw an independent valid proof. A formatting change need not reopen every theorem. A changed definition, target, or relevant dependency reopens affected obligations; an old review remains about its original snapshot.

Do not replay an already recorded mathematical action merely because the coordinator lost its short summary. Read the actual artifact. Conversely, a confident summary without its supporting argument does not establish that the argument exists.

## Resume the correct role

Give the resumed researcher the exact remaining obligation, relevant definitions and sources, valid predecessor results, and corrected failures. Do not use a broad request to continue when the surviving artifacts identify the precise next mathematical act.

Continue writing the recovered argument in the assigned artifact as the missing work is completed. Return the mathematical verdict first, with the location of the complete derivation and the first remaining obligation. Do not replace the recovered proof by a short reconstruction of what the previous worker was believed to have shown.

Preserve role-specific blindness. A reviewer restarted with claimant commentary or sibling verdicts is no longer the same independent examination. If independence is required, use a genuinely fresh process or context and its allowed packet. A single context cannot supply several independent reviewers by role switching.

Use the originating workflow for operational retries and bounds. Exhausting a configured retry budget does not establish or refute a proposition. Do not keep retrying the same failing mechanism without a materially different operational remedy or mathematical input.

## Assess saturation mathematically

Inspect the exact open claim, current proof, objections, candidate counterexamples, source comparisons, and available constructions. Determine whether another action could supply different information: a new mechanism, sharper lemma, independent reconstruction, relevant control, source verification, semantic comparison, or expert analysis.

Do not infer saturation from a fixed number of passes, elapsed time, favorable votes, or lack of fresh wording. Repetition of the same checks can justify changing the kind of examination; it cannot certify the theorem.

When a different internal action is available, give it a specific mathematical question and route it through the native graph. When only external expertise can address the remaining issue, prepare a concrete handoff. Keep the original target open until its actual completion criterion is met.

## Prepare and use an external handoff

Provide the exact proposition, required definitions, complete available argument, primary-source dependencies, relevant calculations, and the precise unresolved question. Identify the exact artifact revision and distinguish an unexamined candidate from a checked result. Do not substitute a transcript dump for a mathematical argument.

Preparing the handoff does not itself authorize contacting other people or publishing material; use only communication already authorized in the task. Complete the mathematical packet before any necessary final permission request. External examination pending is not a successful resolution state.

When a response arrives, inspect its mathematical content. Route a defect to review/repair, a new source to source comparison, a semantic concern to semantic audit, and a new mechanism to exploration. An expert's confidence or dismissal is not a replacement for the relevant reasoning.

## Preserve the completion standard

Neither recovery, suspension, process exit, nor handoff completes the mathematical goal. By default, closure requires the configured native proof check of the exact proposition, or its explicitly permitted negation for a settle goal, plus independent semantic agreement. A literal prove goal is not satisfied by disproving the proposition or proving a neighboring theorem.

If the user cancels the task, record cancellation accurately and stop the requested work. Do not relabel cancellation as mathematical completion. Otherwise resume useful authorized work through the next native stage.

## Outputs

Use the shared protocol. Return:

1. Observed process state and cause of interruption or block.
2. Surviving target, artifact versions, complete derivations, and unresolved obligations.
3. Evidence that remains usable and evidence needing reassessment.
4. Actual continuation: resumed native workflow state with a fresh worker, a different investigation, or a prepared expert handoff.
5. Context/exposure information required by that continuation.
6. The exact next mathematical question, without changing the goal's completion criterion.

## Recovery prompt

> Recover [INTERRUPTED ASSIGNMENT] for [EXACT TARGET AND REVISION]. Inspect the permitted [EXECUTION RECORD AND ARTIFACT LOCATIONS] using the supplied protocol. Identify the last complete mathematical argument, the unfinished obligation, interrupted writes, and any changed dependencies. Preserve valid work and other actors' changes. Continue the native workflow through a fresh worker invocation supplied with a precise recovery packet; do not claim agent-session resumption. Do not duplicate a still-running job or treat an operational failure as a mathematical verdict. Preserve the role's information boundaries. Continue with [REMAINING OBLIGATION, TO BE RESOLVED FROM ARTIFACTS] and return actual evidence, not a reconstructed success claim.

## Saturation and handoff prompt

> Inspect [CURRENT CLAIMS, ARTIFACTS, FINDINGS, AND SOURCES] for [EXACT TARGET]. Identify a next action that could resolve a specific mathematical uncertainty. Consider a new mechanism, missing lemma, counterexample, independent derivation, source comparison, semantic audit, or expert examination. Do not repeat a general review just to accumulate agreement, and do not declare saturation from a fixed count. If an internal action can add information, specify its exact question and context. If external expertise is needed, assemble the complete mathematical handoff and state the precise unresolved question. Keep the goal open until its configured proof-checking and semantic conditions are met; handoff and suspension are not completion.
