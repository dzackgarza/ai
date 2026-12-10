---
name: research-controls
description: Use when testing a mathematical mechanism with independent controls, adversarial examples, boundary cases, or reproducible computations.
---

# Investigate mathematical controls

## Execution and context

Read [protocol](../../references/protocol.md) and [context boundaries](../../references/context.md). Use the native Spec Kit engine. Execute search-time controls under [exploration.yml](../../workflows/exploration.yml) and independent examination under [review.yml](../../workflows/review.yml), as selected by the active run.

Receive the exact implication, definitions, target version, relevant parameters, and assigned attack surface. Receive the proof only when the task calls for proof-visible diagnosis. Keep other investigators' verdicts withheld until the workflow's comparison stage.

Construct a control against a specific mathematical assertion. Do not substitute generic skepticism or a collection of unrelated examples.

## Establish the control's meaning

Write the assertion in the form actually used by the proof: specified hypotheses imply a specified conclusion. Identify whether the assertion concerns all objects, existence of an object, a selected family, a uniform bound, or one construction.

For each control, establish:

1. Its exact object and the admissible parameter range.
2. Which hypotheses it satisfies and the evidence for each.
3. Its independently known or computed behavior.
4. The particular implication or invariance it tests.
5. What each possible outcome would and would not establish.

Check the control's ground truth using a proof, authoritative source, exact computation, or a certified computation with its assumptions. If its expected behavior remains conjectural, mark it as a diagnostic problem rather than a known control.

Keep the control set and expected behavior stable while comparing branches. Correct an invalid control explicitly and rerun any conclusions that depended on it. Do not change the expected answer merely because a favored branch failed.

## Choose discriminating examples

Select controls that bear on the candidate's actual mechanism:

| Control | Mathematical purpose |
| --- | --- |
| Known positive instance | Check that the mechanism recovers an established case with the correct scope |
| Admissible negative instance | Refute a universal claim if the full premises hold and the conclusion fails |
| One-assumption variation | Locate the role of a hypothesis; distinguish necessity from accidental dependence |
| Degenerate or boundary case | Expose lost rank, multiplicity, strictness, endpoint behavior, or division by a vanishing quantity |
| Scaling or symmetry variation | Check normalization and compatibility with transformations allowed by the statement |
| Extremizing or nearly singular family | Stress uniformity, constant dependence, and an estimate's claimed sharpness |
| Finite or simplified model | Isolate a disputed algebraic, combinatorial, or operator implication |
| Independent implementation | Detect computational mistakes or unstable numerical behavior |
| Limit family | Determine whether the available bounds justify the limit used in the proof |

Use a minimal counterexample when it exposes the defect cleanly. Search structured families when a random search is unlikely to hit a boundary, algebraic constraint, or exceptional configuration.

For quantifier-sensitive claims, vary the parameter whose uniformity is asserted. Check whether constants were fixed before the adversarial example was selected. A bound obtained by retuning forbidden constants does not test the stated claim.

For a positive existence claim, failure of one proposed construction refutes that construction, not every possible witness. For a universal claim, verify all premises before treating an example as a refutation.

## Diagnose the first failing implication

When a control disagrees with the proposed argument, trace the discrepancy backward:

- Check the definition and transcription of the tested quantity.
- Check hypotheses, domains, conventions, and parameter choices.
- Compare each equality or inequality on the same concrete object.
- Identify the first step whose claimed property fails.
- Determine whether the problem is a false statement, a missing assumption, an invalid proof step, or an incorrect application of a valid theorem.

Keep the diagnosis separate from any repair. A correct objection does not validate the critic's proposed replacement argument.

When a mechanism underestimates a known example or yields a vacuous bound, identify what information it discarded. Investigate whether a different invariant, dual quantity, decomposition, or normalization retains that information. Treat this as a new mathematical question; do not reverse an inequality without proof.

## Determine whether a loss is attainable

For a weak inequality, write the complete functional and the actual admissible objects before estimating its terms. Identify every relaxation that replaces this class by a larger one, forgets a correlation, or treats coupled pieces independently. Derive the equality or near-equality conditions for the step responsible for the loss.

Then ask whether an actual object can realize those conditions. Construct a native extremizing family if one exists. If it cannot, prove the incompatibility with the retained structure and formulate the improved global bound that this suggests. An extremizer of the relaxed problem does not by itself establish a ceiling for the original problem; failing to find a native extremizer does not establish an improvement.

Inspect cross terms and shared constraints before seeking separate bounds on every component. A proposed termwise estimate can fail even while the desired bound for the coupled expression remains true. Test the full expression, then vary one structural restriction at a time to determine which relation a successful replacement must preserve. Scaling, signs, phase relations, multiplicities, and allowed masses are part of the assertion being tested.

Use an under-certifying control to locate the discriminator. Trace where its data cease to satisfy the estimate that gives a useful certificate in the target case. A useful finding names the failed quantitative input and explains its role. Merely observing that the control received a smaller certificate does not establish that the mechanism recognizes the intended mathematical distinction. Use the [control and relaxation methods](../../references/mathematical-methods.md) to identify the exact lost structure.

## Use computation at its warranted strength

Preserve the input object, algorithm, arithmetic, precision, error estimates, and reproduction instructions. Distinguish:

- An exact symbolic or finite calculation, together with the justification that it computes the stated quantity.
- A certified enclosure, together with the assumptions and error bounds making it valid.
- A numerical observation, which suggests where to investigate.
- A failed computation or unstable output, which does not decide the mathematics.

On disagreement, compare exact arithmetic or a stable alternative formulation when feasible. Vary precision and use an independently derived implementation. Check truncation, conditioning, and optimization failure before attributing a discrepancy to the theorem.

Do not infer a universal result from finitely many successful tests. If a finite verification is claimed to prove a theorem, supply the mathematical reduction to that finite verification and check its entire admissible range.

## Interpret outcomes without conflating them

| Observed outcome | Return |
| --- | --- |
| All premises verified and conclusion false | Counterexample to the exact tested assertion |
| A premise fails | Diagnostic of applicability or necessity; no refutation of the implication |
| A proof step fails but the conclusion may remain true | Defect in the candidate argument |
| A numerical discrepancy remains unexplained | Reproducible unresolved discrepancy |
| Tests agree in the examined cases | Bounded evidence about those cases, not a proof of the general assertion |
| The control exposes unused structure | A precise successor question with a derivable connection to the target |

State whether the defect reaches the target itself, only a branch lemma, or only its proposed proof. Route the specific finding through the active workflow.

## Required mathematical artifacts

Return a control dossier containing the exact assertion and version, control definitions, premises checked, independent expected behavior, computations or proofs, observed result, and the first failing implication if found.

Include executable material when computation matters. Give the scope of any counterexample and preserve mathematical evidence rather than replacing it with a pass/fail tally.

Return a proposed repair as a separate candidate with its own obligations. Do not edit the claimant's proof or promote a repaired assertion into the shared foundation.

## Prompt templates

### Build shared controls

> Design controls for this exact mechanism. Include examples that distinguish its crucial hypotheses, degeneracies, normalization, and uniformity requirements. Establish the expected behavior independently. For each control, identify the implication it tests and the inference licensed by success or failure. Preserve a common control specification for all compared branches.

### Attack an implication

> Treat this implication as suspect. Construct an admissible object that stresses the conclusion and verify every premise. If it fails, identify the first invalid step or supply a counterexample to the stated assertion. Keep other investigators' verdicts unread until your finding is preserved. Separate diagnosis from proposed repair.

### Resolve a numerical discrepancy

> Reproduce the discrepancy on the exact object and parameter range. Check definitions, arithmetic, conditioning, truncation, and implementation. Compare an independently derived calculation where possible. Return a certified contradiction, a corrected computation, or the exact unresolved issue; do not promote numerical agreement to a general proof.

### Recover structure lost by an inequality

> Write the exact constrained expression and identify the relaxation responsible for the weak bound. Derive its equality conditions and determine whether the original objects can attain them. Examine the full coupled expression if a termwise estimate fails. Vary one constraint at a time and formulate the precise global inequality that would retain the useful structure. Return the native extremizer, proved incompatibility, or unresolved construction with its evidence.
