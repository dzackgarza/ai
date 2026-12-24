import Cycle

/-!
W5-033: a plan that starts a task in `dzackgarza/ai` and also holds the monitor decision has one
acting decision for that repository; two starts in one repository are two.
-/

open Lean OpenMath.Wire OpenMath.Cycle

private def decision (kind : String) : Json :=
  Json.mkObj [("repository", "dzackgarza/ai"), ("kind", kind)]

private def keys (decisions : List (String × Json)) : List String := (acting decisions).map Prod.fst

#guard keys [("repository:dzackgarza/ai", decision "start"), ("monitor", decision "work")]
  == ["repository:dzackgarza/ai"]
#guard keys [("a", decision "start"), ("b", decision "recover")] == ["a", "b"]
#guard keys [("a", decision "wait"), ("b", decision "new")] == ["b"]
#guard keys [("monitor", decision "work")] == []
