import Returns

/-!
W5-054a: the last record of a run is refused when it names another repository, checkout or work
unit than the lane; without a record nothing is refused.
-/

open Lean OpenMath.Returns

private def record (repository checkout unit : String) : Json :=
  Json.mkObj [("repository", repository), ("checkout", checkout), ("work_unit", unit)]

private def lane : Json := Json.mkObj [("work_unit", "U")]

#guard !reassigned .null lane "o/r" "."
#guard !reassigned (record "o/r" "." "U") lane "o/r" "."
#guard reassigned (record "o/s" "." "U") lane "o/r" "."
#guard reassigned (record "o/r" "wt" "U") lane "o/r" "."
#guard reassigned (record "o/r" "." "V") lane "o/r" "."
