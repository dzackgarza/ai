import Receiving

/-!
W4-105: a concept design that is not a candidate commissions no definition.
-/

open Lean OpenMath.Wire OpenMath.Receiving

private def item : Json := Json.mkObj [("scope_id", "first"), ("task", "Construct the definition")]

private def result (decision : String) (items : List Json) : Option String :=
  refusal (received none 4 "concept" (.str decision) (.str "none") items (Json.mkObj []))

#guard result "candidate" [item] == none
#guard result "reject" [] == none
#guard result "revise" [] == none
#guard result "reject" [item]
  == some "Only a design with the decision candidate commissions definitions. Return no items with another decision"
#guard (result "revise" [item]).isSome
