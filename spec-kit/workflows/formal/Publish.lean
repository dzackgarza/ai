namespace OpenMath.Publish

/-- How far an earlier replacement of the unit commit came: its intent is recorded before the branch
moves, and the record is removed after the ledger names the new commit. -/
inductive Replacing where
  | no
  | begun
  | made
  deriving DecidableEq, Repr

/-- The recorded question to the author: about the present pair of revisions, or about this branch and an
earlier remote main. A record of any other pair counts as none. -/
inductive Question where
  | none
  | earlier
  | present
  deriving DecidableEq, Repr

inductive Remote where
  | contained
  | ahead
  | clean
  | conflicting
  deriving DecidableEq, Repr

structure State where
  held : Bool
  replacing : Replacing
  correction : Bool
  others : Bool
  question : Question
  answered : Bool
  remote : Remote
  deriving DecidableEq, Repr

inductive Move where
  | hold
  | restore
  | record
  | replace
  | follow
  | settle
  | resolve
  | forward
  | merge
  | ask
  | wait
  | push
  deriving DecidableEq, Repr

def incoming (remote : Remote) : Move :=
  match remote with
  | .contained => .push
  | .ahead => .forward
  | .clean => .merge
  | .conflicting => .ask

def next (s : State) : Move :=
  if s.held then .hold
  else
    match s.replacing, s.question with
    | .begun, _ => .restore
    | .made, _ => .record
    | .no, .none => if s.correction then (if s.others then .follow else .replace) else incoming s.remote
    | .no, .earlier => if s.answered then .settle else .wait
    | .no, .present => if s.answered then .resolve else .wait

def last (move : Move) : Bool :=
  move == .hold || move == .ask || move == .wait || move == .push

/-- The state after a move: the parts that the move fixes, and every other part as the next look finds it. -/
def after (move : Move) (s found : State) : State :=
  match move with
  | .restore => { found with held := s.held, replacing := .no }
  | .record => { found with held := s.held, replacing := .no, correction := false }
  | .replace | .follow => { found with held := s.held, replacing := .no, correction := false, question := .none }
  | .settle => { found with held := s.held, replacing := .no, correction := false, question := .none }
  | .resolve => { found with held := s.held, replacing := .no, correction := false, question := .none, remote := .contained }
  | .forward | .merge => { found with held := s.held, replacing := .no, correction := s.correction, question := .none, remote := .contained }
  | .hold | .ask | .wait | .push => s

/-- The tasks with which a guard asks for the commission of a run: those that the run states, else those of the
bound unit. At the push step the unit is landed and its binding is gone, so the row of the landed unit names them. -/
def scope (pushing : Bool) (stated bound landed : List String) : List String :=
  if !stated.isEmpty then stated
  else if !bound.isEmpty then bound
  else if pushing then landed
  else []

/-- A bound on the moves that remain before the push or a question to the author. -/
def remaining (s : State) : Nat :=
  match s.replacing, s.question with
  | .no, .none => if s.correction then 2 else if s.remote == .contained then 0 else 1
  | .no, .present => 1
  | .no, .earlier => 2
  | _, _ => 3

end OpenMath.Publish
