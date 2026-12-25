import Decide

/-!
W5-031: a busy chat of a repository turns an acting decision into a wait; an idle one does not.
-/

open Lean OpenMath.Wire OpenMath.Decide

private def observed (chat : String) : Json :=
  Json.mkObj [("repositories", Json.mkObj [("o/r", Json.mkObj [("chats", Json.arr #[Json.mkObj [("state", chat)]])])])]

private def need : Json := Json.mkObj [("key", "K"), ("repository", "o/r"), ("kind", "work")]

private def kinds (chat : String) : List Json :=
  (assign [need] (observed chat) [("o/r", "K")]).map fun decision => get decision.2 "kind"

#guard kinds "busy" == [.str "wait"]
#guard kinds "idle" == [.str "work"]
