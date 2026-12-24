import Coordinate

/-!
W6-025: a design run gives a usable workflow only if its last evaluation was `complete`.
-/

open Lean OpenMath.Coordinate

private def state (status installed evaluated : String) : Json :=
  Json.mkObj [("workflow_id", "workflow-design"), ("status", .str status), ("step_results", Json.mkObj [
    ("installed", Json.mkObj [("status", .str installed)]),
    ("evaluate", Json.mkObj [("status", "completed"), ("output", Json.mkObj [("choice", .str evaluated)])])])]

#guard delivered (state "completed" "completed" "complete")
#guard !delivered (state "completed" "completed" "revise")
#guard !delivered (state "completed" "completed" "not_done")
#guard !delivered (state "completed" "failed" "complete")
#guard !delivered (state "failed" "completed" "complete")
