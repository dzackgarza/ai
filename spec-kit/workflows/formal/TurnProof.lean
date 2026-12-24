import Turn

namespace OpenMath.Turn

def flags : List Bool := [false, true]

def states : List State :=
  [Status.begun, .stopped, .asked, .failed, .completed, .aborted].flatMap fun status => flags.flatMap fun blocked =>
    flags.flatMap fun blockable => flags.flatMap fun retired => flags.map fun spent =>
      { status, blocked, blockable, retired, spent }

theorem every_state (s : State) : s ∈ states := by
  obtain ⟨status, blocked, blockable, retired, spent⟩ := s
  cases status <;> cases blocked <;> cases blockable <;> cases retired <;> cases spent <;> decide +kernel

theorem everywhere {claim : State → Bool} (checked : states.all claim = true) (s : State) : claim s = true :=
  List.all_eq_true.mp checked s (every_state s)

def carries (s : State) : Bool := permits .advance s || permits .resume s || permits .succeed s

/-- `next` names an act for each run that is not completed. -/
theorem never_stuck (s : State) : (s.status == .completed || !(offers s).isEmpty) = true :=
  everywhere (claim := fun s => s.status == .completed || !(offers s).isEmpty) (by decide +kernel) s

/-- The program permits each act that `next` names. -/
theorem offers_permitted (s : State) : (offers s).all (permits · s) = true :=
  everywhere (claim := fun s => (offers s).all (permits · s)) (by decide +kernel) s

/-- The act that `next` names first carries the unit on, or it resolves a blocker and then the unit goes on. -/
theorem first_offer_carries (s : State) :
    (s.status == .completed || match offers s with
      | .advance :: _ | .resume :: _ | .succeed :: _ => true
      | .unblock :: _ => carries (unblocked s)
      | _ => false) = true :=
  everywhere (claim := fun s => s.status == .completed || match offers s with
      | .advance :: _ | .resume :: _ | .succeed :: _ => true
      | .unblock :: _ => carries (unblocked s)
      | _ => false) (by decide +kernel) s

/-- No result and no resume passes a blocked gate or a blocked failed step. -/
theorem blocker_holds (s : State) : (!(waits s && s.blocked) || !(permits .advance s || permits .resume s)) = true :=
  everywhere (claim := fun s => !(waits s && s.blocked) || !(permits .advance s || permits .resume s)) (by decide +kernel) s

/-- A run at a gate takes a result, never a bare resume. -/
theorem gate_needs_result (s : State) : (s.status != .asked || !permits .resume s) = true :=
  everywhere (claim := fun s => s.status != .asked || !permits .resume s) (by decide +kernel) s

/-- A completed run takes no act at all. -/
theorem completed_is_final (s : State) :
    (s.status != .completed || [Act.advance, .resume, .block, .unblock, .succeed].all (!permits · s)) = true :=
  everywhere (claim := fun s =>
    s.status != .completed || [Act.advance, .resume, .block, .unblock, .succeed].all (!permits · s)) (by decide +kernel) s

end OpenMath.Turn
