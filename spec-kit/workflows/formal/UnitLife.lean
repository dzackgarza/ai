namespace OpenMath.UnitLife

inductive Gate where
  | execute
  | commit
  | past
  deriving DecidableEq, Repr

inductive Plan where
  | listed
  | revised
  | blocked
  | replaced
  | split
  deriving DecidableEq, Repr

inductive Landing where
  | absent
  | own
  | spoiled
  | foreign
  deriving DecidableEq, Repr

inductive Prepared where
  | nothing
  | faulty
  | ready
  deriving DecidableEq, Repr

inductive Rest where
  | ready
  | waiting
  | done
  | stray
  deriving DecidableEq, Repr

structure Held where
  plan : Plan
  landing : Landing
  deriving DecidableEq, Repr

structure State where
  gate : Gate
  held : Option Held
  prepared : Prepared
  rest : Rest
  unreported : Bool
  released : Bool
  landed : Bool
  deriving DecidableEq, Repr

inductive Act where
  | bind
  | stage
  | restore
  | draft
  | land
  | release
  | undo
  | provide
  | proceed
  deriving DecidableEq, Repr

inductive Actor where
  | worker
  | reviewer
  | otherRun
  deriving DecidableEq, Repr

def Act.actor : Act → Actor
  | .draft => .reviewer
  | .provide => .otherRun
  | _ => .worker

inductive Effect where
  | bind
  | stage
  | restore
  | draft
  | commit
  | finish
  | repeated
  | pass
  | release
  | undo
  | provide
  | proceed
  deriving DecidableEq, Repr

inductive Write where
  | commit
  | ledger
  | event
  | binding
  | unbind
  | clear
  deriving DecidableEq, Repr

structure Step where
  effect : Effect
  writes : List Write
  next : State
  deriving DecidableEq, Repr

structure Refusal where
  next : Act
  deriving DecidableEq, Repr

abbrev Decision := Except Refusal Step

def Write.apply (s : State) : Write → State
  | .commit => { s with held := s.held.map fun held => { held with landing := .own } }
  | .ledger => { s with landed := true, unreported := true }
  | .event => { s with released := true }
  | .binding => { s with held := some ⟨.listed, .absent⟩ }
  | .unbind => { s with held := none }
  | .clear => { s with prepared := .nothing }

def written (writes : List Write) (s : State) : State := writes.foldl Write.apply s

def closing : List Write := [.ledger, .unbind, .clear]

def releasing : List Write := [.event, .unbind, .clear]

def withdrawn (s : State) : Act := if s.prepared == .nothing then .release else .restore

def advice (s : State) : Act :=
  if s.gate == .past then .proceed
  else
    match s.held with
    | some held =>
      match held.landing with
      | .own => .land
      | .spoiled => .undo
      | .foreign => if s.released && s.prepared == .nothing then .land else withdrawn s
      | .absent =>
        if s.released then (if s.prepared == .nothing then .land else .restore)
        else
          match held.plan with
          | .replaced => withdrawn s
          | .split => .bind
          | .blocked => .provide
          | .listed | .revised => if s.prepared == .ready then .land else .stage
    | none =>
      if s.unreported || s.released then .land
      else
        match s.rest with
        | .ready => .bind
        | .waiting => .provide
        | .done => .land
        | .stray => .draft

def refuse (s : State) : Decision := .error ⟨advice s⟩

def passing (effect : Effect) (writes : List Write) (s : State) : Decision :=
  .ok ⟨effect, writes, { written writes s with gate := .past }⟩

def staying (effect : Effect) (writes : List Write) (next : State) : Decision := .ok ⟨effect, writes, next⟩

def land (s : State) : Decision :=
  if s.gate == .past then refuse s
  else
    match s.held with
    | some held =>
      if held.landing == .own then passing .finish closing s
      else if held.landing == .spoiled then refuse s
      else if s.released then
        if s.prepared == .nothing then passing .pass [.unbind, .clear] s else refuse s
      else if held.landing == .absent && (held.plan == .listed || held.plan == .revised) && s.prepared == .ready then
        passing .commit (.commit :: closing) s
      else refuse s
    | none =>
      if s.unreported then passing .repeated [.clear] s
      else if s.released then passing .pass [.unbind, .clear] s
      else if s.rest == .done then passing .pass [] s
      else refuse s

def bind (s : State) : Decision :=
  if s.gate == .past then refuse s
  else
    match s.held with
    | some held =>
      if held.plan == .split && held.landing == .absent && !s.released then
        staying .bind [.binding] (written [.binding] s)
      else refuse s
    | none =>
      if s.rest == .ready && !s.unreported then staying .bind [.binding] { written [.binding] s with released := false }
      else refuse s

def stage (s : State) : Decision :=
  if s.gate == .past then refuse s
  else
    match s.held with
    | some held =>
      if held.landing == .absent && !s.released && (held.plan == .listed || held.plan == .revised) then
        staying .stage [] { s with prepared := .ready }
      else refuse s
    | none => refuse s

def release (s : State) : Decision :=
  if s.gate == .past || s.prepared != .nothing || s.released then refuse s
  else
    match s.held with
    | some held =>
      if held.landing == .foreign || (held.landing == .absent && held.plan != .listed) then
        staying .release releasing (written releasing s)
      else refuse s
    | none => if s.landed && !s.unreported then staying .release releasing (written releasing s)
              else refuse s

def decide (act : Act) (s : State) : Decision :=
  match act with
  | .bind => bind s
  | .stage => stage s
  | .land => land s
  | .release => release s
  | .restore =>
    if s.gate != .past && s.prepared != .nothing then staying .restore [] { s with prepared := .nothing } else refuse s
  | .draft =>
    if s.gate != .past && s.held.isNone && (s.rest == .stray || s.rest == .done) then
      staying .draft [] { s with rest := .ready }
    else refuse s
  | .undo =>
    match s.held with
    | some held =>
      if s.gate != .past && held.landing == .spoiled then
        staying .undo [] { s with held := some { held with landing := .absent }, prepared := .faulty }
      else refuse s
    | none => refuse s
  | .provide =>
    if s.gate == .past then refuse s
    else
      match s.held with
      | some held =>
        if held.plan == .blocked then staying .provide [] { s with held := some { held with plan := .listed } }
        else refuse s
      | none => if s.rest == .waiting then staying .provide [] { s with rest := .ready } else refuse s
  | .proceed =>
    if s.gate == .past then
      staying .proceed [] { s with gate := .execute, released := false, unreported := false }
    else refuse s

def permitted (act : Act) (s : State) : Bool :=
  match decide act s with
  | .ok _ => true
  | .error _ => false

end OpenMath.UnitLife
