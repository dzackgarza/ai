import Definitions.Review

/-!
W7-014: the engine reads `reject` and `abort`, in any case, as a rejection of the gate. An author's option has neither
name, unless `abort` is declared as an outcome that is no success.
-/

open Lean OpenMath

private def accepted (option : String) (outcome : String → Laws.Outcome) : Bool :=
  let judge : Instruction := .gate "c" {
    verdict := "judge_result", first := "done", alternatives := [option], brief := .text "go"
    conduct := { outcomes := [.route "done", outcome option] } }
  let review := Definitions.Review.workflow
  let workflow : Workflow := {review with inputs := review.inputs ++ [.optional "judge_result"], steps := [judge]}
  workflow.validate.isOk

#guard accepted "later" .route
#guard ["reject", "Reject", "abort", "Abort", "Done"].all (!accepted · .route)
#guard accepted "abort" .setback
#guard !accepted "Abort" .setback
