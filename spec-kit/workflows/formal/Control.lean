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

end OpenMath

namespace OpenMath.TLA

abbrev Action := Run → Run → Prop
abbrev Trace := Nat → Run

def Advance : Action
  | .active s, .active t => Step s t
  | _, _ => False

def Release : Action
  | .held s, .active t => s = t
  | _, _ => False

def Enabled (a : Action) (s : Run) := ∃ t, a s t ∧ t ≠ s
def Taken (a : Action) (r : Trace) (i : Nat) := a (r i) (r (i+1)) ∧ r (i+1) ≠ r i
def Infinitely (p : Nat → Prop) := ∀ i, ∃ j ≥ i, p j
def Continuously (p : Nat → Prop) := ∃ i, ∀ j ≥ i, p j
def SF (a : Action) (r : Trace) := Infinitely (Enabled a ∘ r) → Infinitely (Taken a r)
def WF (a : Action) (r : Trace) := Continuously (Enabled a ∘ r) → Infinitely (Taken a r)
def StutteringNext (r : Trace) := ∀ i, Next (r i) (r (i+1)) ∨ r i = r (i+1)

theorem advance_enabled (s : State) (openRun : s.stack ≠ []) : Enabled Advance (.active s) := by
  obtain ⟨t, step, ne⟩ := nonstuttering s openRun
  exact ⟨.active t, step, fun h => ne (Run.active.inj h)⟩

theorem release_enabled (s : State) : Enabled Release (.held s) :=
  ⟨.active s, rfl, by simp⟩

theorem no_silent_deadlock (s : Run) (unfinished : s.current.stack ≠ []) : Enabled Next s := by
  cases s with
  | active s =>
    obtain ⟨t, step, ne⟩ := nonstuttering s unfinished
    exact ⟨.active t, .advance step, fun h => ne (Run.active.inj h)⟩
  | held s => exact ⟨.active s, .release, by simp⟩

theorem live (r : Trace) (valid : StutteringNext r) (advance : SF Advance r)
    (release : WF Release r) : ∃ i, (r i).current.stack = [] := by
  apply Classical.byContradiction
  intro never
  have enabled : Infinitely (Enabled Advance ∘ r) := by
    intro i
    apply Classical.byContradiction
    intro none
    have held : ∀ j ≥ i, ∃ s, r j = .held s := by
      intro j hj
      cases hjr : r j with
      | held s => exact ⟨_, rfl⟩
      | active s =>
        apply False.elim
        apply none
        refine ⟨j, hj, ?_⟩
        change Enabled Advance (r j)
        rw [hjr]
        exact advance_enabled s (fun done => never ⟨j, by rw [hjr]; exact done⟩)
    have always : Continuously (Enabled Release ∘ r) := by
      refine ⟨i, fun j hj => ?_⟩
      obtain ⟨s, hs⟩ := held j hj
      simpa [Function.comp, hs] using release_enabled s
    obtain ⟨j, hj, take, _⟩ := release always i
    obtain ⟨s, hs⟩ := held j hj
    obtain ⟨t, ht⟩ := held (j+1) (by omega)
    simp [hs, ht, Release] at take
  have fewer : ∀ i, ∀ j ≥ i, weight (r j).current.stack ≤ weight (r i).current.stack := by
    intro i j hij
    induction hij with
    | refl => exact Nat.le_refl _
    | @step j _ ih =>
      rcases valid j with h|h
      · exact Nat.le_trans (never_increases h) ih
      · rwa [← h]
  suffices ∀ n i, weight (r i).current.stack ≤ n → False from this _ 0 (Nat.le_refl _)
  intro n
  induction n using Nat.strongRecOn with
  | ind n ih =>
    intro i hi
    obtain ⟨j, hj, take, _⟩ := advance enabled i
    have lost : weight (r (j+1)).current.stack < weight (r j).current.stack := by
      cases hs : r j <;> cases ht : r (j+1) <;> simp [Advance, hs, ht] at take
      exact decrease take
    exact ih _ (Nat.lt_of_lt_of_le lost (Nat.le_trans (fewer i j hj) hi)) (j+1) (Nat.le_refl _)

theorem permanent_wait (f : Frame) (rest : List Frame) (env : Env) (h : Waiting f) :
    ∃ r : Trace, StutteringNext r ∧ WF Release r ∧ (∀ i, r i ≠ r (i+1)) ∧
      (∀ i, (r i).current.stack ≠ []) := by
  let s : State := ⟨f :: rest, env⟩
  let r : Trace := fun i => if i % 2 = 0 then .active s else .held s
  have even (i : Nat) (hi : i % 2 = 0) : r i = .active s ∧ r (i+1) = .held s := by
    simp [r, hi, show (i+1)%2 ≠ 0 by omega]
  have odd (i : Nat) (hi : i % 2 ≠ 0) : r i = .held s ∧ r (i+1) = .active s := by
    simp [r, hi, show (i+1)%2 = 0 by omega]
  refine ⟨r, ?_, ?_, ?_, ?_⟩
  · intro i
    left
    by_cases hi : i % 2 = 0
    · rw [(even i hi).1, (even i hi).2]
      exact .suspend h
    · rw [(odd i hi).1, (odd i hi).2]
      exact .release
  · intro _ i
    let j := 2*i+1
    obtain ⟨h₁,h₂⟩ := odd j (by dsimp [j]; omega)
    exact ⟨j, by dsimp [j]; omega, by rw [h₁,h₂]; rfl, by simp [h₁,h₂]⟩
  · intro i
    by_cases hi : i % 2 = 0
    · simp [(even i hi).1, (even i hi).2]
    · simp [(odd i hi).1, (odd i hi).2]
  · intro i
    dsimp [r]
    split <;> simp [Run.current, s]

end OpenMath.TLA
