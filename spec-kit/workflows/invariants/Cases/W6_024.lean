import Coordinate

/-!
W6-024: a design run that is complete cannot be resumed. Its refusal names an action that is still possible.
-/

open Lean OpenMath OpenMath.Coordinate

private def ended (status : String) : Json := Json.mkObj [("status", status), ("step_results", Json.mkObj [])]

private def says (text words : String) : Bool := (text.splitOn words).length > 1

#guard (undelivered (ended "completed")).any fun reason => says reason "Start another design run" && !says reason "Resume"
#guard ["paused", "failed", "running"].all fun status =>
  (undelivered (ended status)).any fun reason => says reason "Resume the design run"
