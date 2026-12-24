import Proof
import ResearchReview

/-!
W3-005: the proof assignment accepts each task id that the task list and the allocator accept.
-/

open Lean OpenMath.Wire OpenMath.Contract OpenMath.Proof

private def accepted (ids : String) : Bool := (check taskIds (.str ids)).toOption.isSome

#guard ["T1", "T12", "T12a", "T1,T2a,T3"].all accepted
#guard ["", "T", "t1", "T12A", "T12ab", "T1 ", "T1,", "T1,T1"].all (!accepted ·)
