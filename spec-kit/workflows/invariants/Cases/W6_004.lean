import Contract

/-!
W6-004: the program validates the record with which an investigation ends without a repair. The conduct of the
gate names the step that validates it, and the build refuses a course that can end without this step.
-/

open Lean OpenMath.Wire OpenMath.Contract

private def filled (evidence : List Json) : Json :=
  Json.mkObj [("conclusion", Json.mkObj [("kind", "narrative"), ("premise", "P"), ("conclusion", "C")]),
    ("owner", Json.mkObj [("kind", "workflow"), ("locator", "file:1")]), ("evidence", toJson evidence)]

private def accepts (value : Json) : Bool := (check diagnosis value).isOk

#guard accepts (filled [.str "file:1"])
#guard !accepts (filled [])
#guard !accepts (filled [.str ""])
#guard !accepts (Json.mkObj [])
