namespace OpenMath.Turn

/-- `begun`: the engine started the run or a step and its end is not recorded. `stopped`: paused without a gate. -/
inductive Status where
  | begun | stopped | asked | failed | completed | aborted
  deriving DecidableEq, Repr

structure State where
  status : Status
  /-- A blocker is recorded for the waiting gate or the failed step. -/
  blocked : Bool
  /-- A cycle keeps its blockers on its lanes, and an old run can lack the place for one. -/
  blockable : Bool
  /-- The graph of this run is no longer installed. -/
  retired : Bool
  /-- `Successor.path` admits a successor run. -/
  spent : Bool
  deriving DecidableEq, Repr

inductive Act where
  | advance | resume | block | unblock | succeed
  deriving DecidableEq, Repr

inductive Refusal where
  | retired | blocked | notBlocked | noBlocker | gateWaits | noGate | noStage | canContinue
  deriving DecidableEq, Repr

def waits (s : State) : Bool := s.status == .asked || s.status == .failed

def halted (s : State) : Bool := s.status == .completed || s.status == .aborted

/-- Whether a run may be told this now. `speckit-flow` reads the state and asks here; `next` prints `offers`. -/
def decide (act : Act) (s : State) : Except Refusal Unit :=
  if act == .succeed then
    if s.status != .completed && (s.retired || s.status == .aborted || s.spent) then .ok () else .error .canContinue
  else if s.retired then .error .retired
  else if halted s then .error .noStage
  else match act with
    | .advance => if s.status != .asked then .error .noGate else if s.blocked then .error .blocked else .ok ()
    | .resume => if s.status == .asked then .error .gateWaits else if waits s && s.blocked then .error .blocked else .ok ()
    | .block =>
      if !waits s then .error .noStage else if !s.blockable then .error .noBlocker
      else if s.blocked then .error .blocked else .ok ()
    | .unblock => if !waits s then .error .noStage else if s.blocked then .ok () else .error .notBlocked
    | .succeed => .error .canContinue

def permits (act : Act) (s : State) : Bool := match decide act s with | .ok _ => true | .error _ => false

/-- The acts that `next` names, the preferred one first. A successor is named only where this run has no better way on. -/
def offers (s : State) : List Act :=
  let ended := s.retired || s.status == .aborted || (s.spent && (s.status == .failed || (waits s && s.blocked)))
  let ordered : List Act := (if ended then [.succeed] else []) ++ [.advance, .resume, .unblock, .block]
  ordered.filter (permits · s)

def unblocked (s : State) : State := { s with blocked := false }

end OpenMath.Turn
