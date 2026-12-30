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
      r.obligations.length ≤ (r.needs.getD []).length ∧ r.alternatives ≠ [] ∧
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
    (free : (r.needs.getD []).length < r.obligations.length) : r.question = .execute := by
  have pending : r.obligations ≠ [] := by intro h; simp [h] at free
  simp [Record.question, tree, Record.fact, Record.work, pending, free, Record.surveyed] at *
  grind

theorem no_skipped_question (q : Question) (receipt attempted : Bool)
    (openQuestion : q.form.isSome) :
    disposition q receipt attempted = .repeatPrompt := by
  cases q <;> first | rfl | contradiction

end Policy.Socratic
