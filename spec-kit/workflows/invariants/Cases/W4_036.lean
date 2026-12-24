import Research

/-!
W4-036: each decision of an examination other than its favorable one needs an answer at completion. The decisions are
those of the file that the program reads.
-/

open Lean OpenMath.Wire OpenMath.Orchestrator OpenMath.Collect OpenMath.Research

private def stages : Json :=
  (Json.parse (include_str "../../../extensions/mathematical-research/schemas/stages.json")).toOption.getD .null

private def decisions (stage : String) : List String :=
  match get (get stages stage) "decisions" with
  | .arr items => items.toList.map str
  | _ => []

#guard positive.all fun row => (decisions row.1).contains row.2
#guard positive.all fun row => (decisions row.1).filter (unfavorable row.1) == (decisions row.1).filter (· != row.2)
#guard unfavorable "adjudicate" "repair" && unfavorable "adjudicate" "refuted" && unfavorable "sources" "needs_sources"
#guard !unfavorable "explore" "refuted_mechanism"
