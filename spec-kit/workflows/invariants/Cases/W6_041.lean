import Definitions.HourlyGithubImplementation

/-!
W6-041: a run that bound an issue records its deferral or cleans up after the delivery. A blocked preparation, a blocked
execution and a delivery that no round could verify are all deferred.
-/

open OpenMath

/-- The values that the conditions read: the answers of the gates `prepare` and `execute`, and the check. -/
private def values (prepared executed verified : String) (key : String) : String :=
  if key == "steps.prepare.output.choice" then prepared
  else if key == "steps.execute.output.choice" then executed
  else if key == "steps.verify-publication.output.data.verified" then verified
  else ""

mutual
private def ends : Instruction → List (String × Condition)
  | .branch id condition yes no =>
    (if ["defer-blocked", "settle-delivery"].contains id then [(id, condition)] else []) ++ all yes ++ all no
  | .loop _ _ _ body => all body
  | _ => []
private def all : List Instruction → List (String × Condition)
  | [] => []
  | step :: rest => ends step ++ all rest
end

private def taken (prepared executed verified : String) : List String :=
  (all Definitions.HourlyGithubImplementation.workflow.steps).filterMap fun (id, condition) =>
    if condition.tree.eval (values prepared executed verified) then some id else none

#guard taken "prepared" "submitted" "true" == ["settle-delivery"]
#guard taken "prepared" "submitted" "false" == ["defer-blocked"]
#guard taken "prepared" "blocked" "" == ["defer-blocked"]
#guard taken "prepared" "blocked" "true" == ["defer-blocked"]
#guard taken "blocked" "" "" == ["defer-blocked"]
#guard taken "blocked" "submitted" "true" == ["defer-blocked"]
