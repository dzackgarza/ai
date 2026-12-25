import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Facts

namespace OpenMath.Invariants

theorem R_010 : Goals.R_010 := by
  have skips : ∀ (before after : List Char), '/' ∉ before → (before ++ after).dropWhile (· != '/') = after.dropWhile (· != '/') := by
    intro before after absent
    induction before with
    | nil => rfl
    | cons c rest step =>
      simp only [List.mem_cons, not_or] at absent
      simp [Ne.symm absent.1, step absent.2]
  constructor
  · intro owner name absent
    unfold Decide.project
    rw [String.toList_append, String.toList_append, List.append_assoc, skips _ _ absent]
    simp
  · intro repository absent
    unfold Decide.project
    have := skips repository.toList [] absent
    simp only [List.append_nil] at this
    rw [this]; rfl

end OpenMath.Invariants
