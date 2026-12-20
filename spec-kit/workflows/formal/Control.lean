import Progress

namespace OpenMath

inductive Waiting : Frame → Prop where
  | rejected : Waiting (.run (.gate k x xs))
  | blocked : Waiting (.run (.gate k x xs))
  | failed : Waiting (.run (.shell k strict))

inductive Run where
  | active (s : State)
  | held (s : State)

inductive Next : Run → Run → Prop where
  | advance : Step s t → Next (.active s) (.active t)
  | suspend : Waiting f → Next (.active ⟨f :: rest, env⟩) (.held ⟨f :: rest, env⟩)
  | done : Next (.active ⟨[], env⟩) (.active ⟨[], env⟩)
  | release : Next (.held s) (.active s)

def Run.current : Run → State
  | .active s | .held s => s

theorem held_preserves (s : State) (r : Run) (h : Next (.held s) r) :
    r = .active s := by cases h; rfl

theorem never_increases {s t : Run} (h : Next s t) :
    weight t.current.stack ≤ weight s.current.stack := by
  cases h with
  | advance h => exact Nat.le_of_lt (decrease h)
  | _ => exact Nat.le_refl _

def Fair (r : Nat → Run) : Prop :=
  ∀ i, ∃ j ≥ i, ∃ s t, r j = .active s ∧ r (j+1) = .active t

theorem eventually_terminal (r : Nat → Run) (valid : ∀ i, Next (r i) (r (i+1)))
    (fair : Fair r) : ∃ i, (r i).current.stack = [] := by
  suffices ∀ n i, weight (r i).current.stack ≤ n → ∃ k, (r k).current.stack = [] from
    this _ 0 (Nat.le_refl _)
  intro n
  induction n using Nat.strongRecOn with
  | ind n ih =>
    intro i bound
    obtain ⟨j,hj,s,t,hs,ht⟩ := fair i
    have le : weight (r j).current.stack ≤ n := by
      clear hs ht
      induction hj with
      | refl => exact bound
      | step _ h => exact Nat.le_trans (never_increases (valid _)) h
    have move := valid j
    rw [hs, ht] at move
    rw [hs] at le
    cases move with
    | done => exact ⟨j, by rw [hs]; rfl⟩
    | advance h =>
      exact ih _ (Nat.lt_of_lt_of_le (decrease h) le) (j+1) (by rw [ht]; exact Nat.le_refl _)

end OpenMath
