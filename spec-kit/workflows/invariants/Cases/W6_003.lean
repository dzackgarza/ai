import Definitions.SystemicInvestigation

/-!
W6-003 and W6-061: a review starts only when the choice and the kind that the program found in the records both say
that the predicate did not settle the case. A repair starts only when neither says so, or after an accepted review.
When the two differ, the loop returns to the gate.
-/

open OpenMath

/-- The values that the conditions read: the choice, the kind in the records, and an assessment. -/
private def values (choice kind assessed : String) (key : String) : String :=
  if key == "steps.isolate-root-cause.output.choice" then choice
  else if key == "steps.evaluate-predicate.output.data.kind" then kind
  else if key == "steps.assess-causal.output.data.kind" then assessed
  else ""

private def body : List Instruction :=
  (Definitions.SystemicInvestigation.workflow.steps.filterMap fun
    | .loop "investigation-loop" _ _ steps => some steps
    | _ => none).flatten

private def guards : List Condition :=
  (Definitions.SystemicInvestigation.workflow.steps ++ body).filterMap fun
    | .loop "investigation-loop" condition _ _ => some condition
    | .branch "predicate-unsettled-review" condition _ _ => some condition
    | .branch "commission-repair" condition _ _ => some condition
    | _ => none

/-- Whether the run returns to the gate, starts a review, and starts a repair. -/
private def route (choice kind : String) (assessed : String := "") : List Bool :=
  guards.map (·.tree.eval (values choice kind assessed))

#guard route "mechanical" "f1-modal-question-permission" == [false, false, true]
#guard route "mechanical" "predicate-unsettled" == [true, false, false]
#guard route "predicate-unsettled" "predicate-unsettled" "accepted-independent-assessment" == [false, true, true]
#guard route "predicate-unsettled" "predicate-unsettled" "adverse-independent-assessment" == [true, true, false]
#guard route "predicate-unsettled" "f1-modal-question-permission" "accepted-independent-assessment"
  == [true, false, false]
#guard route "diagnosis-only" "predicate-unsettled" == [false, false, false]
#guard route "counterevidence" "predicate-unsettled" == [true, false, false]
