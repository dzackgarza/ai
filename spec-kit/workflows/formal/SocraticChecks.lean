import Socratic

namespace Policy.Socratic

/-- Stop observes a completed call, never the content of its result. -/
inductive Disposition where
  | repeatPrompt | reassess | askUser | deliver
  deriving DecidableEq

def disposition (q : Question) (receipt attempted : Bool) : Disposition :=
  match q with
  | .execute => if attempted then .reassess else .repeatPrompt
  | .owner => if receipt then .repeatPrompt else .askUser
  | .reply => if receipt then .repeatPrompt else .deliver
  | _ => .repeatPrompt

theorem delivery_iff (r : Record) (receipt attempted : Bool) :
    disposition r.question receipt attempted = .deliver ↔
      receipt = false ∧ r.surveyed ∧ r.work = [] ∧ r.possible ≠ [] ∧ r.applicable.isSome := by
  rw [← reply_iff]
  cases r.question <;> cases receipt <;> cases attempted <;> decide

theorem reassessment_iff (q : Question) (receipt attempted : Bool) :
    disposition q receipt attempted = .reassess ↔ q = .execute ∧ attempted = true := by
  cases q <;> cases receipt <;> cases attempted <;> decide

theorem escalation_iff (r : Record) (receipt attempted : Bool) :
    disposition r.question receipt attempted = .askUser ↔
      receipt = false ∧ r.surveyed ∧ r.work ≠ [] ∧ ¬ (r.returning ∧ r.needs.isNone) ∧ r.recovery = [] ∧
      r.free = false ∧ r.alternatives ≠ [] ∧
      r.direct.isSome ∧ r.delegated.isSome ∧ r.overlooked.isSome := by
  have h : disposition r.question receipt attempted = .askUser ↔
      receipt = false ∧ r.question = .owner := by
    cases r.question <;> cases receipt <;> cases attempted <;> decide
  rw [h]
  simp [Record.question, tree, Record.fact, Record.surveyed]
  grind

theorem recovery_iff (r : Record) (step : String) :
    step ∈ r.recovery ↔
      (∃ i, (step, i) ∈ r.alternatives.zipIdx 1 ∧
        (i ∈ r.direct.getD [] ∨ i ∈ r.delegated.getD [])) ∨
      step ∈ r.overlooked.getD [] := by
  simp [Record.recovery, List.mem_map, List.mem_filter]

theorem recovery_preserved (r : Record) (step : String) (found : step ∈ r.recovery)
    (survey : r.surveyed) (inputs : r.needs.isSome) :
    r.question = .execute ∧ step ∈ r.nextPass.tasks ∧ r.nextPass.original = r.original := by
  have nonempty : r.recovery ≠ [] := by intro h; simp [h] at found
  exact ⟨recovery_requires_execution r survey inputs nonempty,
    by simp [Record.nextPass, Record.tasks, Record.work, found], rfl⟩

theorem action_still_required (r : Record) (step : String) (i : Nat)
    (listed : (step, i) ∈ r.possible.zipIdx 1) (selected : i ∈ r.applicable.getD []) :
    step ∈ r.work ∧ r.question ≠ .reply := by
  have member := (work_iff r step).mpr (.inr (.inr (.inl ⟨i, listed, selected⟩)))
  exact ⟨member, no_reply_with_work r (by intro h; simp [h] at member)⟩

theorem independent_work_first (r : Record) (survey : r.surveyed) (inputs : r.needs.isSome)
    (pending : r.work ≠ []) (free : r.free = true) : r.question = .execute := by
  simp [Record.question, tree, Record.fact, pending, free, Record.surveyed] at *
  grind

/-- What the policy router decides is never an input that the user owes. A hold that names such
    an operation is ordered, also when other holds of the same action wait for the user. -/
theorem routed_need_is_ordered (r : Record) (survey : r.surveyed) (inputs : r.needs.isSome)
    (pending : r.work ≠ []) (named : r.routed ≠ []) : r.question = .execute :=
  independent_work_first r survey inputs pending (by simp [Record.free, named])

/-- When every hold names such an operation, the next instruction orders the work. -/
theorem routed_holds_are_ordered (r : Record) (survey : r.surveyed) (inputs : r.needs.isSome)
    (pending : r.obligations ≠ []) (routed : ∀ n ∈ r.needs.getD [], n.kind = .routed) :
    r.question = .execute := by
  have none : r.waiting = [] := by
    simp only [Record.waiting, Record.holds, List.map_eq_nil_iff, List.filter_eq_nil_iff]
    intro n member
    simp [routed n member, Input.held]
  obtain ⟨task, rest, shape⟩ := List.exists_cons_of_ne_nil pending
  exact independent_work_first r survey inputs (by simp [Record.work, shape])
    (by simp [Record.free, none, shape, List.range'_succ])

/-- An entry of kind 5 is never refused for the operation that it names. -/
theorem routed_entry_is_not_mixed (n : Need) (routed : n.kind = .routed) : n.mixed = false := by
  simp [Need.mixed, routed, Input.held]

theorem no_skipped_question (q : Question) (receipt attempted : Bool)
    (openQuestion : q.form.isSome) :
    disposition q receipt attempted = .repeatPrompt := by
  cases q <;> first | rfl | contradiction

/-- A reply that still reports open work after the questions found none is not delivered: what it
    reports is owed. -/
theorem dispute_is_not_delivered (r : Record) (action : String) (rest : List String) :
    (r.take (.dispute (action :: rest))).question ≠ .reply := by
  apply no_reply_with_work
  simp [Record.take, Record.work, Record.obligations]

/-- In a first pass the next instruction after such a reply is the order to do that work. -/
theorem dispute_orders_the_work (r : Record) (delivered : r.question = .reply)
    (first : r.returning = false) (inputs : r.needs = none) (action : String) (rest : List String) :
    (r.take (.dispute (action :: rest))).question = .execute := by
  have survey := ((reply_iff r).mp delivered).1
  refine (first_order_iff _ (by simpa [Record.take] using first) (by simpa [Record.take] using inputs)).mpr ⟨?_, ?_⟩
  · obtain ⟨a, b, c, d, e, _⟩ := survey
    simp [Record.surveyed, Record.take, a, b, c, d, e]
  · simp [Record.take, Record.work, Record.obligations]

theorem retry_preserves_obligations (r : Record) :
    r.retry.question = r.question ∧ r.retry.work = r.work ∧
    r.retry.misses > r.misses := by
  exact ⟨rfl, rfl, Nat.lt_succ_self _⟩

theorem replay_missed (events : List Lean.Json) (r : Record) (read : replay events = .ok r) :
    replay (events ++ [missed]) = .ok r.retry := by
  unfold replay at *
  rw [List.foldlM_append, read]
  rfl

theorem ignored_form_stays_blocked (r : Record) (openQuestion : r.question.form.isSome)
    (receipt attempted : Bool) :
    disposition r.retry.question receipt attempted = .repeatPrompt ∧
    r.retry.misses > r.misses :=
  ⟨no_skipped_question _ _ _ openQuestion, Nat.lt_succ_self _⟩

theorem retries_do_not_cycle (r : Record) (n : Nat) (positive : 0 < n) :
    Nat.iterate Record.retry n r ≠ r := by
  have count : ∀ k (s : Record), (Nat.iterate Record.retry k s).misses = s.misses + k := by
    intro k
    induction k with
    | zero => intro s; rfl
    | succ k ih =>
      intro s
      simp only [Nat.iterate, ih, Record.retry]
      omega
  intro same
  have h := count n r
  rw [same] at h
  omega

theorem replay_preserves_demand (events : List Lean.Json) (r : Record)
    (read : replay events = .ok r) (n : Nat) :
    ∃ s, replay (events ++ List.replicate n missed) = .ok s ∧
      s.question = r.question ∧ s.work = r.work ∧ s.misses = r.misses + n := by
  induction n generalizing events r with
  | zero => exact ⟨r, by simpa using read, rfl, rfl, rfl⟩
  | succ n ih =>
    obtain ⟨s, replayed, question, work, count⟩ := ih _ _ (replay_missed events r read)
    refine ⟨s, ?_, question, work, ?_⟩
    · simpa only [List.replicate_succ, List.append_assoc, List.singleton_append] using replayed
    · change s.misses = r.misses + (n + 1)
      change s.misses = r.misses + 1 + n at count
      omega

end Policy.Socratic
