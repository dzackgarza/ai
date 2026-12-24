namespace OpenMath.Continuation

structure Work where
  name : Nat
  tasks : List Nat
  paths : Nat
  budget : Nat
  deriving DecidableEq, Repr

structure Binding where
  unit : Work
  inserted : Bool
  deriving DecidableEq, Repr

structure Digest where
  governing : Nat
  debt : Nat
  owned : Nat
  deriving DecidableEq, Repr

inductive Gate where
  | execute
  | commit
  | push
  | review
  | awaitPlan
  | awaitDecomposition
  | done
  | failed
  deriving DecidableEq, Repr

inductive Act where
  | bind
  | draft
  | discard
  | stage
  | unstage
  | advance
  | release
  | resume
  | amend
  | planDefect
  | revise
  | tooLarge
  | correct
  | rebudget
  | insertAhead
  | decompose
  | flaw
  | changeDebt
  | changeOwned
  | amendPlan
  | approve
  | accept
  | returnChange
  | returnNoChange
  | owe
  | find
  | refusePush
  | overrun
  | tick
  | otherLands
  deriving DecidableEq, Repr

inductive Actor where
  | agent
  | planner
  | reviewer
  | outside
  deriving DecidableEq, Repr

def Act.actor : Act → Actor
  | .bind | .draft | .discard | .stage | .unstage | .advance | .release | .resume | .amend | .planDefect | .revise
  | .tooLarge => .agent
  | .correct | .rebudget | .insertAhead | .decompose | .flaw | .changeDebt | .changeOwned | .amendPlan
  | .approve => .planner
  | .accept | .returnChange | .returnNoChange | .owe | .find => .reviewer
  | .refusePush | .overrun | .tick | .otherLands => .outside

def acts : List Act :=
  [.bind, .draft, .discard, .stage, .unstage, .advance, .release, .resume, .amend, .planDefect, .revise, .tooLarge,
   .correct, .rebudget, .insertAhead, .decompose, .flaw, .changeDebt, .changeOwned, .amendPlan, .approve,
   .accept, .returnChange, .returnNoChange, .owe, .find, .refusePush, .overrun, .tick, .otherLands]

structure State where
  done : List Work
  todo : List Work
  assigned : List Nat
  bound : Option Binding
  landed : List Nat
  draft : Option Work
  staged : Bool
  correction : Bool
  refusedPush : Bool
  defect : Bool
  revision : Bool
  returned : Option Bool
  findings : Nat
  rounds : Nat
  spent : Nat
  carried : Option (List Nat × Nat)
  oversized : Bool
  files : Digest
  accepted : Option Digest
  approved : Option Digest
  fresh : Nat
  gate : Gate
  deriving DecidableEq, Repr

deriving instance DecidableEq for Except

abbrev Ruling := Except (Option Act) State

def State.checked (s : State) (task : Nat) : Bool := (s.done.flatMap (·.tasks)).contains task

def State.unfinished (s : State) : List Nat := s.todo.flatMap (·.tasks)

def State.settled (s : State) : Bool := !s.assigned.any s.unfinished.contains

def State.front (s : State) : Option Work :=
  match s.draft with
  | some unit => some unit
  | none => s.todo.head?

def State.next (s : State) : Gate :=
  if s.assigned.isEmpty then (if s.todo.isEmpty then .review else .execute)
  else if s.settled then .review else .execute

def samePlace (a b : Work) : Bool := a.name == b.name && a.tasks == b.tasks && a.paths == b.paths

def publish (s : State) : State :=
  if s.defect then { s with gate := .push, refusedPush := true }
  else { s with gate := s.next, refusedPush := false, correction := false,
                findings := if s.next == .review then 0 else s.findings }

def land (s : State) (unit : Work) (inserted : Bool) : State :=
  { s with done := s.done ++ [unit], todo := if inserted then s.todo else s.todo.tail, draft := none, bound := none,
           staged := false, landed := s.landed ++ unit.tasks, revision := false, spent := 0, carried := none,
           oversized := false, returned := if inserted then none else s.returned,
           fresh := if inserted then s.fresh + 1 else s.fresh }

def returnedUnit (s : State) : Work := ⟨s.fresh, [s.fresh], 0, 1⟩

def amendHead (s : State) (change : Work → Work) : Option State :=
  match s.todo with
  | [] => none
  | unit :: rest => some { s with todo := change unit :: rest, revision := true }

def decomposed (s : State) : State :=
  match s.todo with
  | [] => s
  | unit :: rest =>
    { s with todo := ⟨s.fresh, [s.fresh], unit.paths, unit.budget⟩ :: ⟨s.fresh + 1, [s.fresh + 1], unit.paths, unit.budget⟩
               :: rest,
             assigned := if s.assigned.any unit.tasks.contains
               then s.assigned.filter (fun task => !unit.tasks.contains task) ++ [s.fresh, s.fresh + 1]
               else s.assigned,
             fresh := s.fresh + 2, revision := true }

def consumed (s : State) : State :=
  { decomposed s with bound := none, staged := false, oversized := false, spent := 0, gate := .execute }

def foreignHead (s : State) : Option Work :=
  match s.todo with
  | [] => none
  | unit :: _ =>
    if !s.assigned.isEmpty && !unit.tasks.all s.assigned.contains
        && s.bound.all (fun held => held.unit.name != unit.name) then some unit else none

def outside (act : Act) (s : State) : Option State :=
  match act with
  | .draft =>
    if s.returned == some true && s.draft.isNone then some { s with draft := some (returnedUnit s) } else none
  | .discard => if s.draft.isSome then some { s with draft := none } else none
  | .unstage => if s.staged then some { s with staged := false } else none
  | .amend => if s.gate == .push then some { s with correction := true } else none
  | .correct => amendHead s fun unit => { unit with paths := unit.paths + 1 }
  | .rebudget => amendHead s fun unit => { unit with budget := unit.budget + 4 }
  | .insertAhead =>
    some { s with todo := ⟨s.fresh, [s.fresh], 0, 1⟩ :: s.todo, fresh := s.fresh + 1, revision := true }
  | .decompose =>
    if s.gate == .awaitDecomposition then
      if s.oversized then some (consumed s) else none
    else if s.todo.isEmpty then none else some (decomposed s)
  | .flaw => if s.gate == .awaitDecomposition && !s.oversized then some { s with gate := .execute } else none
  | .changeDebt => some { s with files := { s.files with debt := s.files.debt + 1 } }
  | .changeOwned => some { s with files := { s.files with owned := s.files.owned + 1 } }
  | .amendPlan => some { s with files := { s.files with governing := s.files.governing + 1 }, revision := true }
  | .approve => some { s with approved := some s.files }
  | .find => if s.gate == .review then some { s with findings := s.findings + 1 } else none
  | .refusePush => some { s with defect := true }
  | .overrun => if s.bound.isSome then some { s with oversized := true } else none
  | .tick => if s.bound.isSome then some { s with spent := s.spent + 1 } else none
  | .otherLands =>
    match foreignHead s with
    | some unit => some { s with done := s.done ++ [unit], todo := s.todo.tail }
    | none => none
  | _ => none

def overBudget (s : State) : Bool :=
  match s.bound with
  | some held => held.unit.budget < s.spent
  | none => false

namespace Today

def loopBound : Nat := 10

def current (s : State) : Bool :=
  match s.accepted with
  | none => true
  | some digest => digest == s.files

def viaDraft (s : State) : Bool :=
  match s.bound with
  | some held => held.inserted && !held.unit.tasks.any fun task => s.checked task || s.unfinished.contains task
  | none => false

def scope (s : State) : List Nat :=
  match s.bound with
  | some held => held.unit.tasks
  | none => s.assigned

def order (s : State) : Except (Option Act) Unit :=
  if s.gate == .awaitDecomposition then .ok ()
  else if (scope s).isEmpty then .ok ()
  else if viaDraft s && s.draft.map (·.tasks) != some (scope s) then .error none
  else
    let finishing := s.gate == .review && (scope s).all s.checked
    let listed := if viaDraft s then s.front else s.todo.head?
    let pending := (if viaDraft s then (s.draft.map (·.tasks)).getD [] else []) ++ s.unfinished
    if !finishing && listed.map (·.tasks) != some (scope s) then
      .error (if (scope s).isPrefixOf pending then some .bind else none)
    else if s.gate != .awaitPlan && !current s then .error none
    else .ok ()

def bind (s : State) : Ruling :=
  if s.bound.isSome then .error (some .advance)
  else
    match s.front with
    | none => .error none
    | some first =>
      let back := !s.assigned.isEmpty && s.draft.isSome && s.settled
      if back || s.assigned.isEmpty || (s.draft.isNone && first.tasks.all s.assigned.contains) then
        .ok { s with bound := some ⟨first, s.draft.isSome⟩, spent := 0, carried := none, revision := false }
      else .error none

def stage (s : State) : Ruling :=
  if s.gate != .execute && s.gate != .commit then .error none
  else
    match s.bound with
    | none => .error none
    | some held => if held.inserted != s.draft.isSome then .error none else .ok { s with staged := true }

def commit (s : State) : Ruling :=
  match s.bound with
  | none => .error (some .bind)
  | some held =>
    if !s.staged then .error (some .stage)
    else if held.inserted != s.draft.isSome then .error none
    else
      match s.front with
      | some unit => if samePlace held.unit unit then .ok (land s unit held.inserted) else .error none
      | none => .error none

def advance (s : State) : Ruling :=
  if s.gate != .execute then .error none
  else
    match order s with
    | .error next => .error next
    | .ok _ =>
      if !s.assigned.isEmpty && s.bound.isNone then .error none
      else
        match commit s with
        | .ok landed => .ok (publish landed)
        | .error _ => .ok { s with gate := .commit }

def resume (s : State) : Ruling :=
  if s.gate == .commit then
    match order s with
    | .error next => .error next
    | .ok _ =>
      match commit s with
      | .ok landed => .ok (publish landed)
      | .error next => .error next
  else if s.gate == .push then
    match order s with
    | .error next => .error next
    | .ok _ => .ok (publish (if s.correction then { s with defect := false } else s))
  else .error none

def release (s : State) : Ruling :=
  if s.gate != .execute then .error none
  else
    match order s with
    | .error next => .error next
    | .ok _ =>
      if !s.revision then .error none
      else if s.draft.isSome then .error (some .discard)
      else
        match s.bound with
        | none => if s.landed.isEmpty then .error (some .bind) else .ok (publish s)
        | some held =>
          if s.staged then .error (some .unstage)
          else if (s.done ++ s.todo).any fun unit => unit.name == held.unit.name && unit.tasks == held.unit.tasks then
            .error none
          else .ok (publish { s with bound := none, spent := 0, oversized := false })

def tooLarge (s : State) : Ruling :=
  if s.gate != .execute then .error none
  else
    match order s with
    | .error next => .error next
    | .ok _ =>
      match s.bound with
      | none => .error (some .bind)
      | some held =>
        if s.draft.isSome || s.todo.head?.map (·.tasks) != some held.unit.tasks then .error none
        else .ok { s with gate := .awaitDecomposition }

def planDefect (s : State) : Ruling :=
  if s.gate != .execute || s.accepted.isNone then .error none
  else
    match order s with
    | .error next => .error next
    | .ok _ => .ok { s with gate := .awaitPlan }

def revise (s : State) : Ruling :=
  if s.gate == .awaitPlan && s.approved.isSome then
    .ok { s with accepted := s.approved, approved := none, gate := .execute }
  else .error none

def reviewed (s : State) : Bool :=
  s.gate == .review && (match order s with | .ok _ => true | .error _ => false)

def returned (s : State) (change : Bool) : Option State :=
  if reviewed s && 0 < s.findings then
    if loopBound ≤ s.rounds + 1 then some { s with gate := .failed, rounds := s.rounds + 1 }
    else some { s with gate := .execute, returned := some change, findings := 0, rounds := s.rounds + 1 }
  else none

def advice (s : State) : Option Act := if overBudget s then some .tooLarge else none

def guarded : List (Act × (State → Ruling)) :=
  [(.bind, bind), (.stage, stage), (.advance, advance), (.release, release), (.resume, resume),
   (.tooLarge, tooLarge), (.planDefect, planDefect), (.revise, revise)]

def apply (act : Act) (s : State) : Option State :=
  match guarded.lookup act with
  | some decision =>
    match decision s with
    | .ok next => some next
    | .error _ => none
  | none =>
    match act with
    | .accept => if reviewed s && s.findings == 0 then some { s with gate := .done } else none
    | .returnChange => returned s true
    | .returnNoChange => returned s false
    | .owe => none
    | other => outside other s

def named (s : State) : List Act :=
  guarded.filterMap fun (_, decision) =>
    match decision s with
    | .error (some next) => some next
    | _ => none

def sent (s : State) : List Act :=
  (match s.gate with
    | .review => [.accept, .returnChange, .returnNoChange]
    | .awaitPlan => [.approve]
    | .awaitDecomposition => [.decompose, .flaw]
    | _ => [])
  ++ (named s).filter fun act => act.actor != .agent

def moves (s : State) : List State :=
  acts.filterMap fun act => if act.actor == .agent || (sent s).contains act then apply act s else none

end Today

def run (apply : Act → State → Option State) : List Act → State → Option State
  | [], s => some s
  | act :: rest, s =>
    match apply act s with
    | some next => run apply rest next
    | none => none

def start (todo : List Work) (assigned : List Nat) (planned : Bool) : State :=
  { done := [], todo := todo, assigned := assigned, bound := none, landed := [], draft := none, staged := false,
    correction := false, refusedPush := false, defect := false, revision := false, returned := none, findings := 0,
    rounds := 0, spent := 0, carried := none, oversized := false, files := ⟨0, 0, 0⟩,
    accepted := if planned then some ⟨0, 0, 0⟩ else none, approved := none,
    fresh := (todo.flatMap fun unit => unit.name :: unit.tasks).foldl max 0 + 1, gate := .execute }

def Reachable (apply : Act → State → Option State) (s : State) : Prop :=
  ∃ todo assigned planned history, run apply history (start todo assigned planned) = some s

inductive Path (moves : State → List State) : State → State → Prop where
  | here (s : State) : Path moves s s
  | step {s t u : State} : t ∈ moves s → Path moves t u → Path moves s u

def advanced (s t : State) : Bool := t.gate == .done || s.done.length < t.done.length

def Progresses (moves : State → List State) (s : State) : Prop := ∃ t, Path moves s t ∧ advanced s t = true

def Continues (apply : Act → State → Option State) (moves : State → List State) : Prop :=
  ∀ s, Reachable apply s → s.gate ≠ .done → Progresses moves s

def closed (moves : State → List State) (origin : State) (pool : List State) : Bool :=
  pool.all fun member => !advanced origin member && (moves member).all pool.contains

theorem closed_holds {moves : State → List State} {origin : State} {pool : List State}
    (shut : closed moves origin pool = true) {s t : State} (path : Path moves s t) (inside : s ∈ pool) : t ∈ pool := by
  induction path with
  | here => exact inside
  | step move _ rest =>
    apply rest
    have member := (List.all_eq_true.mp shut) _ inside
    simp only [Bool.and_eq_true] at member
    have found := (List.all_eq_true.mp member.2) _ move
    simpa using found

theorem dead_end {moves : State → List State} {s : State} {pool : List State}
    (shut : closed moves s pool = true) (inside : s ∈ pool) : ¬ Progresses moves s := by
  intro ⟨t, path, ahead⟩
  have member := (List.all_eq_true.mp shut) _ (closed_holds shut path inside)
  simp only [Bool.and_eq_true, Bool.not_eq_true'] at member
  rw [member.1] at ahead
  exact Bool.false_ne_true ahead

def explore (moves : State → List State) : Nat → List State → List State
  | 0, pool => pool
  | fuel + 1, pool =>
    explore moves fuel ((pool.flatMap moves).foldl (fun found next => if found.contains next then found else found ++ [next]) pool)

def first : Work := ⟨1, [1], 0, 2⟩

def second : Work := ⟨2, [2], 0, 2⟩

def exact : State := start [first, second] [1] false

def reached (history : List Act) (origin : State) : State := (run Today.apply history origin).getD origin

def correctedWhileBound : State := reached [.bind, .correct] exact

def refusedAfterLanding : State := reached [.bind, .stage, .refusePush, .advance, .amend] exact

def returnedWithoutChange : State := reached [.bind, .stage, .advance, .find, .returnNoChange] exact

def revisedAfterReview : State := reached [.bind, .stage, .advance, .find, .returnNoChange, .amendPlan] exact

def revisedFeatureWide : State :=
  reached [.bind, .stage, .advance, .find, .returnNoChange, .amendPlan] (start [first] [] false)

def debtChanged : State := reached [.bind, .changeDebt] (start [first, second] [1] true)

def ownedFileChanged : State := reached [.bind, .changeOwned] (start [first, second] [1] true)

theorem reachable_of_run {history : List Act} {todo : List Work} {assigned : List Nat} {planned : Bool}
    (ran : (run Today.apply history (start todo assigned planned)).isSome = true) :
    Reachable Today.apply (reached history (start todo assigned planned)) := by
  refine ⟨todo, assigned, planned, history, ?_⟩
  unfold reached
  match found : run Today.apply history (start todo assigned planned) with
  | some s => rfl
  | none => rw [found] at ran; exact absurd ran (by decide)

theorem corrected_record_binding_refused :
    Today.bind correctedWhileBound = .error (some .advance)
    ∧ Today.release correctedWhileBound = .error none
    ∧ Today.commit { correctedWhileBound with staged := true } = .error none := by decide

theorem corrected_record_dead_end :
    Reachable Today.apply correctedWhileBound ∧ ¬ Progresses Today.moves correctedWhileBound :=
  ⟨reachable_of_run (by decide),
   dead_end (pool := explore Today.moves 4 [correctedWhileBound]) (by decide) (by decide)⟩

theorem push_correction_refused :
    Today.resume refusedAfterLanding = .error none ∧ Today.bind refusedAfterLanding = .error none := by decide

theorem push_correction_dead_end :
    Reachable Today.apply refusedAfterLanding ∧ ¬ Progresses Today.moves refusedAfterLanding :=
  ⟨reachable_of_run (by decide), dead_end (pool := explore Today.moves 2 [refusedAfterLanding]) (by decide) (by decide)⟩

theorem returned_assignment_refused :
    Today.bind returnedWithoutChange = .error none ∧ Today.advance returnedWithoutChange = .error none := by decide

theorem returned_assignment_dead_end :
    Reachable Today.apply returnedWithoutChange ∧ ¬ Progresses Today.moves returnedWithoutChange :=
  ⟨reachable_of_run (by decide),
   dead_end (pool := explore Today.moves 2 [returnedWithoutChange]) (by decide) (by decide)⟩

theorem revision_after_review_accepted_feature_wide :
    (Today.apply .release revisedFeatureWide).map (·.gate) = some .review := by decide

theorem revision_after_review_dead_end :
    Today.release revisedAfterReview = .error none
    ∧ Reachable Today.apply revisedAfterReview ∧ ¬ Progresses Today.moves revisedAfterReview :=
  ⟨by decide, reachable_of_run (by decide),
   dead_end (pool := explore Today.moves 2 [revisedAfterReview]) (by decide) (by decide)⟩

theorem debt_change_dead_end :
    debtChanged.accepted.map (·.governing) = some debtChanged.files.governing
    ∧ Today.advance debtChanged = .error none ∧ Today.planDefect debtChanged = .error none
    ∧ Reachable Today.apply debtChanged ∧ ¬ Progresses Today.moves debtChanged :=
  ⟨by decide, by decide, by decide, reachable_of_run (by decide),
   dead_end (pool := explore Today.moves 3 [debtChanged]) (by decide) (by decide)⟩

theorem owned_file_change_dead_end :
    ownedFileChanged.accepted.map (·.governing) = some ownedFileChanged.files.governing
    ∧ Reachable Today.apply ownedFileChanged ∧ ¬ Progresses Today.moves ownedFileChanged :=
  ⟨by decide, reachable_of_run (by decide),
   dead_end (pool := explore Today.moves 3 [ownedFileChanged]) (by decide) (by decide)⟩

def insertedAheadOfBinding : State := reached [.bind, .insertAhead] exact

def replacedWhileBound : State := reached [.bind, .decompose] exact

def featureReturnedWithoutChange : State :=
  reached [.bind, .stage, .advance, .find, .returnNoChange] (start [first] [] false)

def governingChanged : State := reached [.bind, .amendPlan] (start [first, second] [1] true)

def budgetRaisedWhileBound : State := reached [.bind, .tick, .tick, .tick, .rebudget] exact

theorem unit_ahead_of_binding_dead_end :
    Today.advance { insertedAheadOfBinding with staged := true } = .error none
    ∧ Today.release insertedAheadOfBinding = .error none
    ∧ Reachable Today.apply insertedAheadOfBinding ∧ ¬ Progresses Today.moves insertedAheadOfBinding :=
  ⟨by decide, by decide, reachable_of_run (by decide),
   dead_end (pool := explore Today.moves 4 [insertedAheadOfBinding]) (by decide) (by decide)⟩

theorem replaced_unit_release_dead_end :
    Today.release replacedWhileBound = .error none
    ∧ Reachable Today.apply replacedWhileBound ∧ ¬ Progresses Today.moves replacedWhileBound :=
  ⟨by decide, reachable_of_run (by decide),
   dead_end (pool := explore Today.moves 4 [replacedWhileBound]) (by decide) (by decide)⟩

theorem feature_wide_return_dead_end :
    Today.bind featureReturnedWithoutChange = .error none
    ∧ Reachable Today.apply featureReturnedWithoutChange ∧ ¬ Progresses Today.moves featureReturnedWithoutChange :=
  ⟨by decide, reachable_of_run (by decide),
   dead_end (pool := explore Today.moves 4 [featureReturnedWithoutChange]) (by decide) (by decide)⟩

theorem governing_change_dead_end :
    Today.planDefect governingChanged = .error none
    ∧ Reachable Today.apply governingChanged ∧ ¬ Progresses Today.moves governingChanged :=
  ⟨by decide, reachable_of_run (by decide),
   dead_end (pool := explore Today.moves 4 [governingChanged]) (by decide) (by decide)⟩

theorem stale_budget_advice :
    Reachable Today.apply budgetRaisedWhileBound ∧ Today.advice budgetRaisedWhileBound = some .tooLarge
    ∧ budgetRaisedWhileBound.todo.head?.map (fun unit => decide (budgetRaisedWhileBound.spent ≤ unit.budget)) = some true :=
  ⟨reachable_of_run (by decide), by decide, by decide⟩

theorem today_does_not_continue : ¬ Continues Today.apply Today.moves := fun continues =>
  corrected_record_dead_end.2 (continues _ corrected_record_dead_end.1 (by decide))

end OpenMath.Continuation
