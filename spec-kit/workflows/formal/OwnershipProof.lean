import Ownership

namespace OpenMath.Ownership

/-- No two entries of the table are for the same work. -/
def Exclusive (held : List Entry) : Prop := held.Pairwise fun a b => clash a b = false

/-- The changes that a program can make to the table. -/
inductive Change (current : List Entry) : List Entry → Prop
  | take (rule : Rule) (mine : Entry) (read next : List Entry) (taken : take rule mine read = .ok next) :
      Change current (publish current read next)
  | release (run : String) (read : List Entry) : Change current (publish current read (release run read))

/-- The tables that any number of runs in any clones can produce, in any order, each from what it read. -/
inductive Reached : List Entry → Prop
  | empty : Reached []
  | change {current next : List Entry} (before : Reached current) (change : Change current next) : Reached next

theorem take_exclusive {rule : Rule} {mine : Entry} {held next : List Entry} (before : Exclusive held)
    (taken : take rule mine held = .ok next) : Exclusive next := by
  unfold take at taken
  split at taken
  · cases taken
  · cases taken
    refine List.pairwise_cons.mpr ⟨?_, before.filter _⟩
    intro found inside
    have kept := (List.mem_filter.mp inside).2
    cases same : clash mine found <;> simp_all

/-- Whatever the clones do, and in whatever order their pushes arrive, two runs never own the same work. -/
theorem one_owner {held : List Entry} (reached : Reached held) : Exclusive held := by
  induction reached with
  | empty => exact List.Pairwise.nil
  | change _ change before =>
    cases change with
    | take rule mine read next taken =>
      unfold publish
      split
      · rename_i same
        exact take_exclusive (same ▸ before) taken
      · exact before
    | release run read =>
      unfold publish
      split
      · rename_i same
        exact List.Pairwise.filter _ (same ▸ before)
      · exact before

/-- A run whose attempt succeeds is in the table. -/
theorem taken_owned {rule : Rule} {mine : Entry} {held next : List Entry} (taken : take rule mine held = .ok next) :
    mine ∈ next := by
  unfold take at taken
  split at taken
  · cases taken
  · cases taken
    simp

/-- A run loses its entry to another run only when it ended, or when it gave no sign of life. -/
theorem lost_for_a_reason {rule : Rule} {mine found : Entry} {held next : List Entry}
    (taken : take rule mine held = .ok next) (inside : found ∈ held) (gone : found ∉ next) (other : found.run ≠ mine.run) :
    found.run ∈ rule.ended ∨ found.at_ + rule.patience < rule.now := by
  unfold take at taken
  split at taken
  · cases taken
  · rename_i free
    cases taken
    have yields : rule.yields mine found = true := by
      cases kept : rule.yields mine found
      · cases same : clash mine found
        · exact absurd (List.mem_cons_of_mem _ (List.mem_filter.mpr ⟨inside, by simp [same, kept]⟩)) gone
        · have standing : found ∈ against rule mine held := List.mem_filter.mpr ⟨inside, by simp [same, kept]⟩
          rw [free] at standing
          cases standing
      · rfl
    simpa [Rule.yields, other] using yields

/-- A refusal names a run that holds the same work now, so the refused session has a run to go on with. -/
theorem refused_names_owner {rule : Rule} {mine found : Entry} {held : List Entry}
    (refused : take rule mine held = .error found) :
    found ∈ held ∧ clash mine found = true ∧ rule.now ≤ found.at_ + rule.patience := by
  unfold take at refused
  split at refused
  · rename_i head rest standing
    cases refused
    have inside : found ∈ against rule mine held := by rw [standing]; simp
    have ⟨member, facts⟩ := List.mem_filter.mp inside
    simp only [Rule.yields, Bool.and_eq_true, Bool.not_eq_true', Bool.or_eq_false_iff, decide_eq_false_iff_not] at facts
    exact ⟨member, facts.1, by omega⟩
  · cases refused

/-- A lost run does not hold its work for ever: once every clashing entry lapsed, the next attempt succeeds. -/
theorem lapsed_yields {rule : Rule} {mine : Entry} {held : List Entry}
    (lapsed : ∀ found ∈ held, clash mine found = true → found.at_ + rule.patience < rule.now) :
    ∃ next, take rule mine held = .ok next := by
  have free : against rule mine held = [] := by
    apply List.filter_eq_nil_iff.mpr
    intro found inside
    cases same : clash mine found
    · simp
    · simp [Rule.yields, lapsed found inside same]
  exact ⟨_, by simp only [take, free]; rfl⟩

end OpenMath.Ownership
