import Decide

/-!
W5-009: a repository whose first open task waits for one kind of agent gets a stated wait with the allocator's reason,
whether other lanes are open or not.
-/

open Lean OpenMath.Wire OpenMath.Decide

private def refusal := Json.mkObj [("agent", "frontier"), ("reason", "T001 is planned for a frontier agent")]
private def lane := Json.mkObj [("workflow", "owner-sdd")]

#guard [[], [lane]].all fun lanes => match unassigned refusal (.mkObj []) lanes with
  | some decision => (decision.compress.splitOn "T001 is planned for a frontier agent").length > 1
  | none => false
#guard (unassigned (.mkObj []) (.mkObj []) []).isNone
#guard (unassigned (.mkObj []) (.mkObj []) [lane]).isSome
