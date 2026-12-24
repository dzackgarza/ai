import Receiving
import Extensions.Exposition

/-!
W4-073: the plan of the opening and of the introduction has one unit, and the plan of the pilots at most two. The program
says so when the author returns the plan, thus while the author can still correct it.
-/

open Lean OpenMath OpenMath.Receiving

private def plan (receiver : String) (items : Nat) : Option String :=
  Wire.refusal (received (step receiver) 1000 "write" "candidate" "none"
    ((List.range items).map fun number => Json.mkObj [("scope_id", s!"unit-{number}")]) .null)

#guard plan "one-unit" 0 == some "This phase starts 1 unit. The plan has 0 items"
#guard plan "one-unit" 1 == none
#guard (plan "one-unit" 2).isSome
#guard [0, 1, 2].all fun items => plan "pilot-units" items == none
#guard plan "pilot-units" 3 == some "This phase starts at most 2 units. The plan has 3 items"

private partial def receivers : List Extension.Node → List (String × String)
  | [] => []
  | step :: rest => (match step with
      | .shell name shell => ((shell.env.find? (·.1 == "MR_RETURNS_TO")).map fun pair => (name, pair.2)).toList
      | .branch _ _ yes no => receivers yes ++ receivers no
      | .loop _ _ _ body | .whileLoop _ _ _ body => receivers body
      | _ => []) ++ receivers rest

#guard [("opening-plan-packet", "one-unit"), ("pilots-plan-packet", "pilot-units"),
    ("introduction-plan-packet", "one-unit")].all (receivers Extensions.Exposition.program.steps).contains
