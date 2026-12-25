import Facts
import Goals

namespace OpenMath.Invariants

open UnitLife Goals

private def once (count : Nat) (s : UnitLife.State) : Bool :=
  (match UnitLife.decide .land s with
    | .ok step => match UnitLife.decide .land (written (step.writes.take count) s) with
      | .ok again => again.next == step.next && (count == 0 || !again.writes.contains .commit)
      | .error _ => false
    | .error _ => true)
  && (match UnitLife.decide .release s with
    | .ok step => match UnitLife.decide .land (written (step.writes.take (count + 1)) s) with
      | .ok again => again.next == { step.next with gate := .past } && !again.writes.contains .commit
      | .error _ => false
    | .error _ => true)

private theorem once_within (s : UnitLife.State) : ((List.range 6).all fun count => once count s) = true :=
  everywhere (holds := fun s => (List.range 6).all fun count => once count s) (by decide +kernel) s

private theorem once_always (count : Nat) (s : UnitLife.State) : once count s = true := by
  have within := List.all_eq_true.mp (once_within s)
  by_cases small : count < 6
  · exact within count (List.mem_range.mpr small)
  · have last := within 5 (by simp)
    have few := all_short s
    have large : (count == 0) = false := by simp; omega
    unfold once at last ⊢
    unfold short at few
    simp only [Bool.and_eq_true] at last few ⊢
    constructor
    · cases landing : land s with
      | error _ => simp [UnitLife.decide, landing]
      | ok step =>
        have length : step.writes.length ≤ 5 := by simpa [landing] using few.1
        have first := last.1
        simp only [UnitLife.decide, landing] at first ⊢
        rw [List.take_of_length_le (by omega)] at first ⊢
        simpa [large] using first
    · cases releasing : release s with
      | error _ => simp [UnitLife.decide, releasing]
      | ok step =>
        have length : step.writes.length ≤ 5 := by simpa [releasing] using few.2
        have second := last.2
        simp only [UnitLife.decide, releasing] at second ⊢
        rw [List.take_of_length_le (by omega)] at second ⊢
        exact second

theorem W1_193 : Goals.W1_193 := by
  intro s step count
  have found := once_always count s
  unfold once at found
  simp only [Bool.and_eq_true] at found
  constructor
  · intro landing
    have first := found.1
    simp only [landing] at first
    split at first
    · rename_i again decided
      simp only [Bool.and_eq_true, beq_iff_eq, Bool.or_eq_true, Bool.not_eq_true'] at first
      refine ⟨again, decided, first.1, fun some => ?_⟩
      rcases first.2 with none | absent
      · omega
      · simpa using absent
    · simp at first
  · intro releasing
    have second := found.2
    simp only [releasing] at second
    split at second
    · rename_i again decided
      simp only [Bool.and_eq_true, beq_iff_eq, Bool.not_eq_true'] at second
      exact ⟨again, decided, second.1, by simpa using second.2⟩
    · simp at second

end OpenMath.Invariants
