import Occurrence

/-!
W6-076: a worker whose session has ended without a result and without a blocker has given up its operation, however much
of it was done. A worker who still runs keeps it within its bound.
-/

open Lean OpenMath OpenMath.Occurrence

private def seen (state : String) (writes : Nat) (result job : Json) : Json := Json.mkObj [
  ("occurrence", Json.mkObj [("operation", Json.mkObj [("kind", "initial-implementation")]),
    ("recovery", Json.mkObj [("kind", "next"), ("run", "abc123")])]),
  ("turn", Json.mkObj [("state", state), ("scoped_writes_used", writes), ("result", result),
    ("orientation_complete", false), ("owner_surface_inspected", false), ("advance_attempted", false),
    ("repeated_or_unrelated_activity", false)]),
  ("actual_job", job)]

private def verdict (state : String) (writes : Nat) (result job : Json := .null) : String :=
  Wire.text (Wire.get (initial (seen state writes result job)) "kind")

#guard [0, 1, 2].all fun writes => verdict "ended" writes == "reclaim-exhausted"
#guard verdict "running" 0 == "preserve-in-bound"
#guard verdict "ended" 1 (result := Json.mkObj [("exit", 0)]) == "preserve-declared-result"
