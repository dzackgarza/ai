import Continuation

namespace OpenMath.Continuation.Rules

abbrev Verdict := Except Act State

def reviewRounds : Nat := 3

def current (s : State) : Bool :=
  match s.accepted with
  | none => true
  | some digest => digest.governing == s.files.governing

def endorsed (s : State) : Bool :=
  match s.approved with
  | some digest => digest.governing == s.files.governing
  | none => false

def faithful (s : State) (held : Binding) : Bool := held.inserted == s.draft.isSome && s.front == some held.unit

def carriedHours (s : State) (unit : Work) : Nat :=
  match s.carried with
  | some (tasks, hours) => if tasks == unit.tasks then hours else 0
  | none => 0

def advice (s : State) : Act :=
  if !current s then (if endorsed s then .revise else .approve)
  else
    match s.gate with
    | .done => .accept
    | .failed => .accept
    | .awaitPlan => if endorsed s then .revise else .approve
    | .awaitDecomposition => if s.oversized then .decompose else .flaw
    | .review =>
      if !s.settled then .returnNoChange
      else if s.findings == 0 then .accept
      else if reviewRounds ≤ s.rounds then .owe
      else .returnNoChange
    | .push => if s.defect && !s.correction then .amend else .resume
    | .commit =>
      match s.bound with
      | none => .resume
      | some held => if !faithful s held then .release else if !s.staged then .stage else .resume
    | .execute =>
      match s.bound with
      | some held =>
        if !faithful s held then .release
        else if s.oversized then .tooLarge
        else if !s.staged then .stage
        else .advance
      | none =>
        if s.draft.isSome then (if s.settled then .bind else .discard)
        else if s.settled then
          (if s.returned == some true || s.staged then .draft
           else if s.assigned.isEmpty && !s.todo.isEmpty then .bind
           else .advance)
        else
          match s.todo.head? with
          | some unit => if unit.tasks.all s.assigned.contains then .bind else .otherLands
          | none => .otherLands

def bound (s : State) (unit : Work) (inserted : Bool) : State :=
  { s with bound := some ⟨unit, inserted⟩, spent := carriedHours s unit, carried := none, revision := false }

def bind (s : State) : Verdict :=
  if s.bound.isSome then .error (advice s)
  else
    match s.draft with
    | some unit => if s.settled then .ok (bound s unit true) else .error (advice s)
    | none =>
      match s.todo.head? with
      | some unit =>
        if s.assigned.isEmpty || unit.tasks.all s.assigned.contains then .ok (bound s unit false)
        else .error (advice s)
      | none => .error (advice s)

def draft (s : State) : Verdict :=
  if s.bound.isNone && s.draft.isNone && s.settled && (s.returned == some true || s.staged) then
    .ok { s with draft := some (returnedUnit s) }
  else .error (advice s)

def discard (s : State) : Verdict :=
  if s.draft.isSome && !s.bound.any (·.inserted) then .ok { s with draft := none } else .error (advice s)

def stage (s : State) : Verdict :=
  if s.gate != .execute && s.gate != .commit then .error (advice s)
  else
    match s.bound with
    | some held => if faithful s held then .ok { s with staged := true } else .error (advice s)
    | none => .error (advice s)

def advance (s : State) : Verdict :=
  if s.gate != .execute || !current s then .error (advice s)
  else
    match s.bound with
    | some held =>
      if faithful s held && s.staged then .ok (publish (land s held.unit held.inserted)) else .error (advice s)
    | none =>
      if s.settled && !s.staged && s.draft.isNone && s.returned != some true
          && (!s.assigned.isEmpty || s.todo.isEmpty) then
        .ok (publish { s with returned := none })
      else .error (advice s)

def resume (s : State) : Verdict :=
  if !current s then .error (advice s)
  else if s.gate == .commit then
    match s.bound with
    | some held =>
      if faithful s held && s.staged then .ok (publish (land s held.unit held.inserted)) else .error (advice s)
    | none => .ok (publish s)
  else if s.gate == .push then .ok (publish (if s.correction then { s with defect := false } else s))
  else .error (advice s)

def released (s : State) (held : Binding) : State :=
  { s with bound := none, staged := false, carried := some (held.unit.tasks, s.spent), spent := 0, oversized := false }

def release (s : State) : Verdict :=
  if (s.gate != .execute && s.gate != .commit) || !current s then .error (advice s)
  else
    match s.bound with
    | some held => if faithful s held then .error (advice s) else .ok (publish (released s held))
    | none =>
      if s.gate == .execute && s.revision && !s.landed.isEmpty && s.draft.isNone then .ok (publish s)
      else .error (advice s)

def tooLarge (s : State) : Verdict :=
  if s.gate != .execute || !current s then .error (advice s)
  else
    match s.bound with
    | some held => if faithful s held then .ok { s with gate := .awaitDecomposition } else .error (advice s)
    | none => .error (advice s)

def planDefect (s : State) : Verdict :=
  if s.gate == .execute && s.accepted.isSome then .ok { s with gate := .awaitPlan } else .error (advice s)

def revised (s : State) : State :=
  { s with accepted := s.approved, approved := none, gate := if s.gate == .awaitPlan then .execute else s.gate }

def revise (s : State) : Verdict := if endorsed s then .ok (revised s) else .error (advice s)

def accept (s : State) : Verdict :=
  if s.gate == .review && current s && s.settled && s.findings == 0 then .ok { s with gate := .done }
  else .error (advice s)

def givenBack (change : Bool) (s : State) : State :=
  { s with gate := .execute, returned := some change, findings := 0, rounds := s.rounds + 1 }

def owed (s : State) : State := { s with findings := 0, files := { s.files with debt := s.files.debt + 1 } }

def giveBack (change : Bool) (s : State) : Verdict :=
  if s.gate == .review && current s && ((0 < s.findings && s.rounds < reviewRounds) || !s.settled) then
    .ok (givenBack change s)
  else .error (advice s)

def owe (s : State) : Verdict :=
  if s.gate == .review && current s && 0 < s.findings && reviewRounds ≤ s.rounds then
    .ok (owed s)
  else .error (advice s)

def raw (act : Act) (s : State) : Option State :=
  match act with
  | .bind => (bind s).toOption
  | .draft => (draft s).toOption
  | .discard => (discard s).toOption
  | .stage => (stage s).toOption
  | .advance => (advance s).toOption
  | .release => (release s).toOption
  | .resume => (resume s).toOption
  | .tooLarge => (tooLarge s).toOption
  | .planDefect => (planDefect s).toOption
  | .revise => (revise s).toOption
  | .accept => (accept s).toOption
  | .returnChange => (giveBack true s).toOption
  | .returnNoChange => (giveBack false s).toOption
  | .owe => (owe s).toOption
  | other => outside other s

def apply (act : Act) (s : State) : Option State := (raw act s).filter fun next => next.gate != .failed

def moves (s : State) : List State :=
  acts.filterMap fun act => if act.actor == .agent || act == advice s then apply act s else none

def phase (s : State) : Nat :=
  match s.gate with
  | .done => 0
  | .failed => 0
  | .awaitPlan => if endorsed s then 90 else 91
  | .awaitDecomposition => if s.oversized then 3 else 80
  | .review =>
    if s.settled && s.findings == 0 then 1
    else if s.settled && reviewRounds ≤ s.rounds then 2
    else 70
  | .push => if s.defect then (if s.correction then 1 else 2) else 60
  | .commit =>
    match s.bound with
    | none => 40
    | some held => if !faithful s held then 40 else if !s.staged then 42 else 41
  | .execute =>
    match s.bound with
    | some held => if !faithful s held then 20 else if s.oversized then 9 else if !s.staged then 8 else 7
    | none =>
      if s.draft.isSome then (if s.settled then 11 else 15)
      else if s.settled && (s.returned == some true || s.staged) then 14
      else 12

def weight (accepted approved broken large : Bool) : Nat :=
  (if accepted then 0 else if approved then 10000 else 20000) + (if broken then 1000 else 0) + (if large then 100 else 0)

def strata (s : State) : Nat := weight (current s) (endorsed s) s.defect s.oversized

def rank (s : State) : Nat := strata s + phase s

theorem publish_done (x : State) : (publish x).done = x.done := by
  unfold publish
  split <;> rfl

theorem publish_strata (x : State) : strata (publish x) = strata x := by
  unfold publish
  split <;> rfl

theorem next_gate (x : State) : (x.next = .review ∧ x.settled = true) ∨ x.next = .execute := by
  unfold State.next
  by_cases wide : x.assigned.isEmpty = true
  · have settled : x.settled = true := by
      have empty : x.assigned = [] := List.isEmpty_iff.mp wide
      simp [State.settled, empty]
    by_cases none_ : x.todo.isEmpty = true <;> simp [wide, none_, settled]
  · by_cases settled : x.settled = true <;> simp [wide, settled]

theorem publish_alive (x : State) : ((publish x).gate != .failed) = true := by
  unfold publish
  split
  · rfl
  · rcases next_gate x with ⟨review, _⟩ | execute
    · simp [review]
    · simp [execute]

theorem phase_execute (s : State) (gate : s.gate = .execute) :
    phase s ≤ (if s.bound.isNone then 15 else 20) := by
  unfold phase
  rw [gate]
  cases held : s.bound with
  | none => simp only [Option.isNone_none, ite_true]; (repeat' split) <;> omega
  | some found => simp only [Option.isNone_some, Bool.false_eq_true, ite_false]; (repeat' split) <;> omega

theorem publish_bound (x : State) : (publish x).bound = x.bound := by
  unfold publish
  split <;> rfl

theorem publish_settled (x : State) : (publish x).settled = x.settled := by
  unfold publish
  split <;> rfl

theorem publish_phase (x : State) :
    phase (publish x) ≤ (if x.defect then 2 else if x.next = .review then 1 else if x.bound.isNone then 15 else 20) := by
  by_cases broken : x.defect = true
  · have gate : (publish x).gate = .push := by simp [publish, broken]
    have still : (publish x).defect = true := by simp [publish, broken]
    unfold phase
    rw [gate]
    simp only [still, broken, ite_true]
    split <;> omega
  · have sound : x.defect = false := by simpa using broken
    rcases next_gate x with ⟨review, settled⟩ | execute
    · have gate : (publish x).gate = .review := by simp [publish, sound, review]
      have clear : (publish x).findings = 0 := by simp [publish, sound, review]
      have kept : (publish x).settled = true := by rw [publish_settled, settled]
      unfold phase
      rw [gate]
      simp [clear, kept, sound, review]
    · have gate : (publish x).gate = .execute := by simp [publish, sound, execute]
      have bounded := phase_execute (publish x) gate
      rw [publish_bound] at bounded
      simpa [sound, execute] using bounded

theorem phase_bounded (s : State) : phase s < 100 := by
  unfold phase
  (repeat' split) <;> omega

theorem weight_broken (accepted approved large : Bool) :
    weight accepted approved true large = weight accepted approved false large + 1000 := by
  cases accepted <;> cases approved <;> cases large <;> rfl

theorem weight_large (accepted approved broken : Bool) :
    weight accepted approved broken true = weight accepted approved broken false + 100 := by
  cases accepted <;> cases approved <;> cases broken <;> rfl

theorem weight_small (accepted approved broken large : Bool) :
    weight accepted approved broken false ≤ weight accepted approved broken large := by
  cases accepted <;> cases approved <;> cases broken <;> cases large <;> decide

theorem weight_accepted (approved other broken large : Bool) :
    weight true approved broken large + 10000 ≤ weight false other broken large := by
  cases approved <;> cases other <;> cases broken <;> cases large <;> decide

theorem weight_true (approved other broken large : Bool) :
    weight true approved broken large = weight true other broken large := by
  cases approved <;> cases other <;> cases broken <;> cases large <;> rfl

theorem weight_approved (broken large : Bool) :
    weight false true broken large + 10000 = weight false false broken large := by
  cases broken <;> cases large <;> rfl

theorem lower (s t : State) (flags : strata t ≤ strata s) (step : phase t < phase s) : rank t < rank s := by
  unfold rank
  omega

theorem drop (s t : State) (flags : strata t + 100 ≤ strata s) : rank t < rank s := by
  have bounded := phase_bounded t
  unfold rank
  omega

theorem published (s x : State) (flags : strata x ≤ strata s)
    (limit : (if x.bound.isNone then 15 else 20) < phase s) : rank (publish x) < rank s := by
  have bounded := publish_phase x
  unfold rank
  rw [publish_strata]
  by_cases free : x.bound.isNone = true
  · simp only [free, ↓reduceIte] at bounded limit
    (repeat' split at bounded) <;> omega
  · have held : x.bound.isNone = false := Bool.eq_false_iff.mpr free
    simp only [held, Bool.false_eq_true, ↓reduceIte] at bounded limit
    (repeat' split at bounded) <;> omega

theorem published_review (s x : State) (flags : strata x ≤ strata s) (review : x.next = .review)
    (limit : 2 < phase s) : rank (publish x) < rank s := by
  have bounded := publish_phase x
  unfold rank
  rw [publish_strata]
  simp only [review, ↓reduceIte] at bounded
  split at bounded <;> omega

theorem published_drop (s x : State) (flags : strata x + 100 ≤ strata s) : rank (publish x) < rank s := by
  apply drop
  rw [publish_strata]
  exact flags

theorem revised_current (s : State) (approved : endorsed s = true) : current (revised s) = true := by
  unfold endorsed at approved
  unfold current revised
  cases found : s.approved <;> simp_all

theorem revised_alive (s : State) (alive : s.gate ≠ .failed) : ((revised s).gate != .failed) = true := by
  unfold revised
  by_cases waiting : s.gate = .awaitPlan <;> simp [waiting, alive]

theorem settled_of_empty (s : State) (empty : s.todo = []) : s.settled = true := by
  simp [State.settled, State.unfinished, empty]

theorem assigned_of_unsettled (s : State) (open_ : s.settled = false) : s.assigned.isEmpty = false := by
  cases found : s.assigned with
  | nil => simp [State.settled, found] at open_
  | cons _ _ => rfl

theorem phase_held (s : State) (held : Binding) (gate : s.gate = .execute) (binding : s.bound = some held)
    (kept : faithful s held = true) : phase s ≤ 9 := by
  unfold phase
  rw [gate]
  simp only [binding, kept]
  (repeat' split) <;> simp at * <;> omega

theorem phase_commit_held (s : State) (held : Binding) (gate : s.gate = .commit) (binding : s.bound = some held)
    (kept : faithful s held = true) : phase s = if !s.staged then 42 else 41 := by
  unfold phase
  rw [gate]
  simp [binding, kept]

theorem phase_execute_held (s : State) (held : Binding) (gate : s.gate = .execute) (binding : s.bound = some held)
    (kept : faithful s held = true) (small : s.oversized = false) : phase s = if !s.staged then 8 else 7 := by
  unfold phase
  rw [gate]
  simp [binding, kept, small]

theorem phase_free (s : State) (gate : s.gate = .execute) (binding : s.bound = none) :
    phase s = if s.draft.isSome then (if s.settled then 11 else 15)
      else if s.settled && (s.returned == some true || s.staged) then 14 else 12 := by
  unfold phase
  rw [gate]
  simp only [binding]

theorem bound_faithful (s : State) (unit : Work) (inserted : Bool) (place : s.front = some unit)
    (written : inserted = s.draft.isSome) : faithful (bound s unit inserted) ⟨unit, inserted⟩ = true := by
  subst written
  show (s.draft.isSome == s.draft.isSome && s.front == some unit) = true
  simp [place]

theorem bound_lower (s : State) (unit : Work) (inserted : Bool) (gate : s.gate = .execute)
    (place : s.front = some unit) (written : inserted = s.draft.isSome) (limit : 9 < phase s) :
    rank (bound s unit inserted) < rank s := by
  apply lower
  · exact Nat.le_refl _
  · exact Nat.lt_of_le_of_lt (phase_held (bound s unit inserted) ⟨unit, inserted⟩ gate rfl
      (bound_faithful s unit inserted place written)) limit

theorem released_strata (s : State) (held : Binding) : strata (released s held) ≤ strata s :=
  weight_small (current s) (endorsed s) s.defect s.oversized

theorem directed (s : State) (unfinished : s.gate ≠ .done) (alive : s.gate ≠ .failed) :
    ∃ t, apply (advice s) s = some t ∧ s.done.length ≤ t.done.length ∧ (advanced s t = true ∨ rank t < rank s) := by
  by_cases cur : current s = true
  · cases g : s.gate with
    | done => exact absurd g unfinished
    | failed => exact absurd g alive
    | awaitPlan =>
      by_cases e : endorsed s = true
      · refine ⟨revised s, ?_, Nat.le_refl _, .inr ?_⟩
        · simp [advice, apply, raw, revise, Except.toOption, cur, g, e, revised_alive s alive]
        · have gate : (revised s).gate = .execute := by simp [revised, g]
          have bounded := phase_execute (revised s) gate
          have before : phase s = 90 := by simp [phase, g, e]
          apply lower
          · show weight (current (revised s)) _ s.defect s.oversized ≤ weight (current s) _ s.defect s.oversized
            rw [revised_current s e, cur]
            exact Nat.le_of_eq (weight_true _ _ _ _)
          · rw [before]
            split at bounded <;> omega
      · have not : endorsed s = false := by simpa using e
        refine ⟨{ s with approved := some s.files }, ?_, Nat.le_refl _, .inr ?_⟩
        · simp [advice, apply, raw, outside, cur, g, not]
        · have before : phase s = 91 := by simp [phase, g, not]
          have after : phase { s with approved := some s.files } = 90 := by simp [phase, g, endorsed]
          apply lower
          · show weight (current s) _ s.defect s.oversized ≤ weight (current s) _ s.defect s.oversized
            rw [cur]
            exact Nat.le_of_eq (weight_true _ _ _ _)
          · rw [before, after]
            decide
    | awaitDecomposition =>
      by_cases big : s.oversized = true
      · refine ⟨consumed s, ?_, ?_, .inr ?_⟩
        · have gate : ((consumed s).gate != .failed) = true := rfl
          simp [advice, apply, raw, outside, cur, g, big, gate]
        · unfold consumed decomposed
          split <;> simp
        · apply drop
          have same : current (consumed s) = current s := by
            unfold consumed decomposed
            split <;> rfl
          have kept : endorsed (consumed s) = endorsed s := by
            unfold consumed decomposed
            split <;> rfl
          have flaw : (consumed s).defect = s.defect := by
            unfold consumed decomposed
            split <;> rfl
          show weight (current (consumed s)) (endorsed (consumed s)) (consumed s).defect false + 100
            ≤ weight (current s) (endorsed s) s.defect s.oversized
          rw [same, kept, flaw, big, weight_large]
          exact Nat.le_refl _
      · have small : s.oversized = false := by simpa using big
        refine ⟨{ s with gate := .execute }, ?_, Nat.le_refl _, .inr ?_⟩
        · simp [advice, apply, raw, outside, cur, g, small]
        · have bounded := phase_execute { s with gate := .execute } rfl
          have before : phase s = 80 := by simp [phase, g, small]
          apply lower
          · exact Nat.le_refl _
          · rw [before]
            split at bounded <;> omega
    | review =>
      have back : rank (givenBack false s) < rank s ∨ phase s ≠ 70 := by
        by_cases high : phase s = 70
        · left
          have bounded := phase_execute (givenBack false s) rfl
          apply lower
          · exact Nat.le_refl _
          · rw [high]
            split at bounded <;> omega
        · exact .inr high
      by_cases settled : s.settled = true
      · by_cases clean : s.findings = 0
        · refine ⟨{ s with gate := .done }, ?_, Nat.le_refl _, .inl ?_⟩
          · simp [advice, apply, raw, accept, Except.toOption, cur, g, settled, clean]
          · simp [advanced]
        · have some_ : 0 < s.findings := Nat.pos_of_ne_zero clean
          by_cases last : reviewRounds ≤ s.rounds
          · refine ⟨owed s, ?_, Nat.le_refl _, .inr ?_⟩
            · have gate : ((owed s).gate != .failed) = true := by
                show (s.gate != .failed) = true
                simp [g]
              simp [advice, apply, raw, owe, Except.toOption, cur, g, settled, clean, last, some_, gate]
            · have before : phase s = 2 := by simp [phase, g, settled, clean, last]
              have kept : (owed s).settled = true := settled
              have gate : (owed s).gate = .review := g
              have none_ : (owed s).findings = 0 := rfl
              have after : phase (owed s) = 1 := by
                unfold phase
                rw [gate]
                simp [kept, none_]
              apply lower
              · exact Nat.le_refl _
              · rw [before, after]
                decide
          · refine ⟨givenBack false s, ?_, Nat.le_refl _, .inr ?_⟩
            · have early : s.rounds < reviewRounds := Nat.lt_of_not_le last
              have gate : ((givenBack false s).gate != .failed) = true := rfl
              simp [advice, apply, raw, giveBack, Except.toOption, cur, g, settled, clean, last, some_, early, gate]
            · have before : phase s = 70 := by simp [phase, g, settled, clean, last]
              exact back.resolve_right (fun other => other before)
      · have open_ : s.settled = false := by simpa using settled
        refine ⟨givenBack false s, ?_, Nat.le_refl _, .inr ?_⟩
        · have gate : ((givenBack false s).gate != .failed) = true := rfl
          simp [advice, apply, raw, giveBack, Except.toOption, cur, g, open_, gate]
        · have before : phase s = 70 := by simp [phase, g, open_]
          exact back.resolve_right (fun other => other before)
    | push =>
      by_cases broken : s.defect = true
      · by_cases fixed : s.correction = true
        · refine ⟨publish { s with defect := false }, ?_, ?_, .inr ?_⟩
          · simp [advice, apply, raw, resume, Except.toOption, cur, g, broken, fixed, publish_alive]
          · rw [publish_done]
            exact Nat.le_refl _
          · apply published_drop
            show weight (current s) (endorsed s) false s.oversized + 100
              ≤ weight (current s) (endorsed s) s.defect s.oversized
            rw [broken, weight_broken]
            omega
        · have open_ : s.correction = false := by simpa using fixed
          refine ⟨{ s with correction := true }, ?_, Nat.le_refl _, .inr ?_⟩
          · simp [advice, apply, raw, outside, cur, g, broken, open_]
          · have before : phase s = 2 := by simp [phase, g, broken, open_]
            have after : phase { s with correction := true } = 1 := by simp [phase, g, broken]
            apply lower
            · exact Nat.le_refl _
            · rw [before, after]
              decide
      · have sound : s.defect = false := by simpa using broken
        have same : (if s.correction then { s with defect := false } else s) = s := by
          split
          · cases s
            simp_all
          · rfl
        refine ⟨publish (if s.correction then { s with defect := false } else s), ?_, ?_, .inr ?_⟩
        · simp [advice, apply, raw, resume, Except.toOption, cur, g, sound, publish_alive]
        · rw [same, publish_done]
          exact Nat.le_refl _
        · rw [same]
          have before : phase s = 60 := by simp [phase, g, sound]
          apply published
          · exact Nat.le_refl _
          · rw [before]
            split <;> decide
    | commit =>
      cases hb : s.bound with
      | none =>
        refine ⟨publish s, ?_, ?_, .inr ?_⟩
        · simp [advice, apply, raw, resume, Except.toOption, cur, g, hb, publish_alive]
        · rw [publish_done]
          exact Nat.le_refl _
        · have before : phase s = 40 := by simp [phase, g, hb]
          apply published
          · exact Nat.le_refl _
          · rw [before]
            split <;> decide
      | some held =>
        by_cases true_ : faithful s held = true
        · by_cases ready : s.staged = true
          · refine ⟨publish (land s held.unit held.inserted), ?_, ?_, .inl ?_⟩
            · simp [advice, apply, raw, resume, Except.toOption, cur, g, hb, true_, ready, publish_alive]
            · rw [publish_done]
              simp [land]
            · simp [advanced, publish_done, land]
          · have bare : s.staged = false := by simpa using ready
            refine ⟨{ s with staged := true }, ?_, Nat.le_refl _, .inr ?_⟩
            · simp [advice, apply, raw, stage, Except.toOption, cur, g, hb, true_, bare]
            · have kept : faithful { s with staged := true } held = true := true_
              have before : phase s = 42 := by simp [phase, g, hb, true_, bare]
              have after := phase_commit_held { s with staged := true } held g hb kept
              apply lower
              · exact Nat.le_refl _
              · rw [before, after]
                simp
        · have stale : faithful s held = false := by simpa using true_
          refine ⟨publish (released s held), ?_, ?_, .inr ?_⟩
          · simp [advice, apply, raw, release, Except.toOption, cur, g, hb, stale, publish_alive]
          · rw [publish_done]
            exact Nat.le_refl _
          · have before : phase s = 40 := by simp [phase, g, hb, stale]
            apply published
            · exact released_strata s held
            · rw [before]
              split <;> decide
    | execute =>
      cases hb : s.bound with
      | some held =>
        by_cases true_ : faithful s held = true
        · by_cases big : s.oversized = true
          · refine ⟨{ s with gate := .awaitDecomposition }, ?_, Nat.le_refl _, .inr ?_⟩
            · simp [advice, apply, raw, tooLarge, Except.toOption, cur, g, hb, true_, big]
            · have before : phase s = 9 := by simp [phase, g, hb, true_, big]
              have after : phase { s with gate := .awaitDecomposition } = 3 := by simp [phase, big]
              apply lower
              · exact Nat.le_refl _
              · rw [before, after]
                decide
          · have small : s.oversized = false := by simpa using big
            by_cases ready : s.staged = true
            · refine ⟨publish (land s held.unit held.inserted), ?_, ?_, .inl ?_⟩
              · simp [advice, apply, raw, advance, Except.toOption, cur, g, hb, true_, small, ready, publish_alive]
              · rw [publish_done]
                simp [land]
              · simp [advanced, publish_done, land]
            · have bare : s.staged = false := by simpa using ready
              refine ⟨{ s with staged := true }, ?_, Nat.le_refl _, .inr ?_⟩
              · simp [advice, apply, raw, stage, Except.toOption, cur, g, hb, true_, small, bare]
              · have kept : faithful { s with staged := true } held = true := true_
                have before : phase s = 8 := by simp [phase, g, hb, true_, small, bare]
                have after := phase_execute_held { s with staged := true } held g hb kept small
                apply lower
                · exact Nat.le_refl _
                · rw [before, after]
                  simp
        · have stale : faithful s held = false := by simpa using true_
          refine ⟨publish (released s held), ?_, ?_, .inr ?_⟩
          · simp [advice, apply, raw, release, Except.toOption, cur, g, hb, stale, publish_alive]
          · rw [publish_done]
            exact Nat.le_refl _
          · have before : phase s = 20 := by simp [phase, g, hb, stale]
            apply published
            · exact released_strata s held
            · rw [before]
              simp [released]
      | none =>
        have before := phase_free s g hb
        cases hd : s.draft with
        | some unit =>
          by_cases settled : s.settled = true
          · refine ⟨bound s unit true, ?_, Nat.le_refl _, .inr ?_⟩
            · have gate : ((bound s unit true).gate != .failed) = true := by
                show (s.gate != .failed) = true
                simp [g]
              simp [advice, apply, raw, bind, Except.toOption, cur, g, hb, hd, settled, gate]
            · apply bound_lower s unit true g (by simp [State.front, hd]) (by simp [hd])
              rw [before]
              simp [hd, settled]
          · have open_ : s.settled = false := by simpa using settled
            refine ⟨{ s with draft := none }, ?_, Nat.le_refl _, .inr ?_⟩
            · simp [advice, apply, raw, discard, Except.toOption, cur, g, hb, hd, open_]
            · have same : State.settled { s with draft := none } = false := open_
              have after := phase_free { s with draft := none } g hb
              apply lower
              · exact Nat.le_refl _
              · rw [before, after]
                simp [hd, open_, same]
        | none =>
          by_cases settled : s.settled = true
          · by_cases owing : (s.returned == some true || s.staged) = true
            · refine ⟨{ s with draft := some (returnedUnit s) }, ?_, Nat.le_refl _, .inr ?_⟩
              · simp [advice, apply, raw, draft, Except.toOption, cur, g, hb, hd, settled, owing]
              · have same : State.settled { s with draft := some (returnedUnit s) } = true := settled
                have after := phase_free { s with draft := some (returnedUnit s) } g hb
                apply lower
                · exact Nat.le_refl _
                · rw [before, after]
                  simp [hd, settled, same, owing]
            · have clear : (s.returned == some true || s.staged) = false := by simpa using owing
              by_cases wide : (s.assigned.isEmpty && !s.todo.isEmpty) = true
              · cases ht : s.todo with
                | nil => simp [ht] at wide
                | cons unit rest =>
                  have feature : s.assigned.isEmpty = true := by
                    simp only [Bool.and_eq_true] at wide
                    exact wide.1
                  refine ⟨bound s unit false, ?_, Nat.le_refl _, .inr ?_⟩
                  · have gate : ((bound s unit false).gate != .failed) = true := by
                      show (s.gate != .failed) = true
                      simp [g]
                    simp [advice, apply, raw, bind, Except.toOption, cur, g, hb, hd, settled, clear, ht, feature, gate]
                  · apply bound_lower s unit false g (by simp [State.front, hd, ht]) (by simp [hd])
                    rw [before]
                    simp [hd, settled, clear]
              · have narrow : (s.assigned.isEmpty && !s.todo.isEmpty) = false := Bool.eq_false_iff.mpr wide
                refine ⟨publish { s with returned := none }, ?_, ?_, .inr ?_⟩
                · simp only [Bool.or_eq_false_iff] at clear
                  have quiet : s.staged = false := clear.2
                  have plain : (s.returned != some true) = true := by simpa using clear.1
                  have room : (!s.assigned.isEmpty || s.todo.isEmpty) = true := by
                    cases feature : s.assigned.isEmpty <;> cases bare : s.todo.isEmpty <;>
                      first | rfl | (rw [feature, bare] at narrow; exact absurd narrow (by decide))
                  simp [advice, apply, raw, advance, Except.toOption, cur, g, hb, hd, settled, quiet, plain, room,
                    narrow, clear, publish_alive]
                · rw [publish_done]
                  exact Nat.le_refl _
                · apply published_review
                  · exact Nat.le_refl _
                  · show State.next { s with returned := none } = .review
                    have kept : State.settled { s with returned := none } = true := settled
                    unfold State.next
                    simp only [kept]
                    by_cases wideRun : s.assigned.isEmpty = true
                    · have none_ : s.todo.isEmpty = true := by
                        cases bare : s.todo.isEmpty
                        · rw [wideRun, bare] at narrow
                          exact absurd narrow (by decide)
                        · rfl
                      simp [wideRun, none_]
                    · simp [wideRun]
                  · rw [before]
                    simp [hd, settled, clear]
          · have open_ : s.settled = false := by simpa using settled
            cases ht : s.todo with
            | nil => exact absurd (settled_of_empty s ht) settled
            | cons unit rest =>
              by_cases mine : unit.tasks.all s.assigned.contains = true
              · refine ⟨bound s unit false, ?_, Nat.le_refl _, .inr ?_⟩
                · have gate : ((bound s unit false).gate != .failed) = true := by
                    show (s.gate != .failed) = true
                    simp [g]
                  simp [advice, apply, raw, bind, Except.toOption, cur, g, hb, hd, open_, ht, mine, gate]
                · apply bound_lower s unit false g (by simp [State.front, hd, ht]) (by simp [hd])
                  rw [before]
                  simp [hd, open_]
              · have foreign : unit.tasks.all s.assigned.contains = false := by simpa using mine
                have some_ := assigned_of_unsettled s open_
                refine ⟨{ s with done := s.done ++ [unit], todo := s.todo.tail }, ?_, ?_, .inl ?_⟩
                · simp [advice, apply, raw, outside, foreignHead, cur, g, hb, hd, open_, ht, foreign, some_]
                · simp
                · simp [advanced]
  · have stale : current s = false := by simpa using cur
    by_cases e : endorsed s = true
    · refine ⟨revised s, ?_, Nat.le_refl _, .inr ?_⟩
      · simp [advice, apply, raw, revise, Except.toOption, stale, e, revised_alive s alive]
      · apply drop
        show weight (current (revised s)) _ s.defect s.oversized + 100 ≤ weight (current s) _ s.defect s.oversized
        rw [revised_current s e, stale]
        have gap := weight_accepted (endorsed (revised s)) (endorsed s) s.defect s.oversized
        omega
    · have not : endorsed s = false := by simpa using e
      refine ⟨{ s with approved := some s.files }, ?_, Nat.le_refl _, .inr ?_⟩
      · simp [advice, apply, raw, outside, stale, not, alive]
      · apply drop
        have ok : endorsed { s with approved := some s.files } = true := by simp [endorsed]
        show weight (current s) (endorsed { s with approved := some s.files }) s.defect s.oversized + 100
          ≤ weight (current s) (endorsed s) s.defect s.oversized
        rw [ok, stale, not]
        have gap := weight_approved s.defect s.oversized
        omega

theorem listed (act : Act) : act ∈ acts := by
  cases act <;> decide

theorem advised_move {s t : State} (step : apply (advice s) s = some t) : t ∈ moves s := by
  unfold moves
  exact List.mem_filterMap.mpr ⟨advice s, listed _, by simp [step]⟩

theorem applied_alive {act : Act} {s t : State} (step : apply act s = some t) : t.gate ≠ .failed := by
  unfold apply at step
  have kept := (Option.filter_eq_some_iff.mp step).2
  simpa using kept

theorem progresses_within (limit : Nat) : ∀ s : State, rank s ≤ limit → s.gate ≠ .done → s.gate ≠ .failed →
    Progresses moves s := by
  induction limit with
  | zero =>
    intro s small unfinished alive
    obtain ⟨t, step, _, ahead⟩ := directed s unfinished alive
    rcases ahead with ahead | smaller
    · exact ⟨t, .step (advised_move step) (.here t), ahead⟩
    · omega
  | succ limit further =>
    intro s small unfinished alive
    obtain ⟨t, step, grown, ahead⟩ := directed s unfinished alive
    rcases ahead with ahead | smaller
    · exact ⟨t, .step (advised_move step) (.here t), ahead⟩
    · by_cases over : t.gate = .done
      · exact ⟨t, .step (advised_move step) (.here t), by simp [advanced, over]⟩
      · obtain ⟨u, path, later⟩ := further t (by omega) over (applied_alive step)
        refine ⟨u, .step (advised_move step) path, ?_⟩
        simp only [advanced, Bool.or_eq_true, beq_iff_eq, decide_eq_true_eq] at later ⊢
        rcases later with finished | more
        · exact .inl finished
        · exact .inr (by omega)

theorem progresses (s : State) (unfinished : s.gate ≠ .done) (alive : s.gate ≠ .failed) : Progresses moves s :=
  progresses_within (rank s) s (Nat.le_refl _) unfinished alive

theorem run_alive : ∀ (history : List Act) (origin s : State), origin.gate ≠ .failed →
    run apply history origin = some s → s.gate ≠ .failed := by
  intro history
  induction history with
  | nil =>
    intro origin s alive ran
    simp only [run, Option.some.injEq] at ran
    rw [← ran]
    exact alive
  | cons act rest further =>
    intro origin s alive ran
    unfold run at ran
    split at ran
    · rename_i next step
      exact further next s (applied_alive step) ran
    · exact absurd ran (by simp)

theorem reachable_alive {s : State} (reach : Reachable apply s) : s.gate ≠ .failed := by
  obtain ⟨todo, assigned, planned, history, ran⟩ := reach
  exact run_alive history _ s (by simp [start]) ran

theorem continues : Continues apply moves := fun s reach unfinished =>
  progresses s unfinished (reachable_alive reach)

theorem advice_permitted (s : State) (unfinished : s.gate ≠ .done) (alive : s.gate ≠ .failed) :
    (apply (advice s) s).isSome = true := by
  obtain ⟨t, step, _⟩ := directed s unfinished alive
  simp [step]

inductive Decision (s : State) where
  | accept (next : State)
  | finished (over : s.gate = .done ∨ s.gate = .failed)
  | refuse (next : Act) (permitted : (apply next s).isSome = true)

def decision (guard : State → Verdict) (s : State) : Decision s :=
  match guard s with
  | .ok next => .accept next
  | .error _ =>
    if over : s.gate = .done ∨ s.gate = .failed then .finished over
    else .refuse (advice s) (advice_permitted s (fun done => over (.inl done)) (fun failed => over (.inr failed)))

def decideBind : (s : State) → Decision s := decision bind

def decideDraft : (s : State) → Decision s := decision draft

def decideStage : (s : State) → Decision s := decision stage

def decideAdvance : (s : State) → Decision s := decision advance

def decideResume : (s : State) → Decision s := decision resume

def decideRelease : (s : State) → Decision s := decision release

def decideTooLarge : (s : State) → Decision s := decision tooLarge

def decideRevise : (s : State) → Decision s := decision revise

def decideAccept : (s : State) → Decision s := decision accept

def decideReturn (change : Bool) : (s : State) → Decision s := decision (giveBack change)

def decideOwe : (s : State) → Decision s := decision owe

theorem release_needs_change (s : State) (held : Binding) (binding : s.bound = some held)
    (same : faithful s held = true) : release s = .error (advice s) := by
  unfold release
  split
  · rfl
  · simp [binding, same]

theorem unchanged_binding_is_implemented (s : State) (held : Binding) (gate : s.gate = .execute)
    (binding : s.bound = some held) (same : faithful s held = true) (plan : current s = true) :
    advice s = .tooLarge ∨ advice s = .stage ∨ advice s = .advance := by
  unfold advice
  simp only [plan, gate, binding, same]
  by_cases big : s.oversized = true <;> by_cases ready : s.staged = true <;> simp [big, ready]

theorem released_hours_carry (s : State) (held : Binding) (unit : Work) (same : unit.tasks = held.unit.tasks) :
    (bound (released s held) unit false).spent = s.spent := by
  simp [bound, released, carriedHours, same]

theorem landing_needs_faithful_binding (s t : State) (held : Binding) (binding : s.bound = some held)
    (accepted : advance s = .ok t) : faithful s held = true ∧ s.staged = true ∧ current s = true := by
  unfold advance at accepted
  split at accepted
  · exact absurd accepted (by simp)
  · rename_i guard
    simp only [binding] at accepted
    split at accepted
    · rename_i both
      simp only [Bool.and_eq_true] at both
      simp only [Bool.or_eq_true, bne_iff_ne, ne_eq, Bool.not_eq_true', not_or, Decidable.not_not,
        Bool.not_eq_false] at guard
      exact ⟨both.1, both.2, guard.2⟩
    · exact absurd accepted (by simp)

theorem acceptance_needs_clean_review (s t : State) (accepted : accept s = .ok t) :
    s.gate = .review ∧ current s = true ∧ s.settled = true ∧ s.findings = 0 := by
  unfold accept at accepted
  split at accepted
  · rename_i all
    have parts : ((s.gate = .review ∧ current s = true) ∧ s.settled = true) ∧ s.findings = 0 := by simpa using all
    exact ⟨parts.1.1.1, parts.1.1.2, parts.1.2, parts.2⟩
  · exact absurd accepted (by simp)

theorem no_fourth_round (s t : State) (change : Bool) (settled : s.settled = true)
    (given : giveBack change s = .ok t) : s.rounds < reviewRounds := by
  unfold giveBack at given
  split at given
  · rename_i all
    simp [settled] at all
    exact all.2.2
  · exact absurd given (by simp)

theorem debt_does_not_stale_the_plan (s : State) :
    current { s with files := { s.files with debt := s.files.debt + 1 } } = current s
    ∧ current { s with files := { s.files with owned := s.files.owned + 1 } } = current s := ⟨rfl, rfl⟩

theorem corrected_record_continues : (release correctedWhileBound).toOption.isSome = true
    ∧ Progresses moves correctedWhileBound := ⟨by decide, progresses _ (by decide) (by decide)⟩

theorem push_correction_continues : (resume refusedAfterLanding).toOption.isSome = true
    ∧ Progresses moves refusedAfterLanding := ⟨by decide, progresses _ (by decide) (by decide)⟩

theorem returned_assignment_continues : (advance returnedWithoutChange).toOption.map (·.gate) = some .review
    ∧ Progresses moves returnedWithoutChange := ⟨by decide, progresses _ (by decide) (by decide)⟩

theorem revision_after_review_continues : Progresses moves revisedAfterReview :=
  progresses _ (by decide) (by decide)

theorem debt_change_continues : current debtChanged = true ∧ Progresses moves debtChanged
    ∧ Progresses moves ownedFileChanged := ⟨by decide, progresses _ (by decide) (by decide), progresses _ (by decide) (by decide)⟩

theorem further_dead_ends_continue : Progresses moves insertedAheadOfBinding ∧ Progresses moves replacedWhileBound
    ∧ Progresses moves featureReturnedWithoutChange ∧ Progresses moves governingChanged :=
  ⟨progresses _ (by decide) (by decide), progresses _ (by decide) (by decide), progresses _ (by decide) (by decide),
   progresses _ (by decide) (by decide)⟩

end OpenMath.Continuation.Rules
