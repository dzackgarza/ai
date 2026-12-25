import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_019 : Goals.R_019 := by
  intro chat
  have one (c : Char) : (c.isAlphanum || c == '_' || c == '.' || c == '-') = true ↔
      ('a' ≤ c ∧ c ≤ 'z') ∨ ('A' ≤ c ∧ c ≤ 'Z') ∨ ('0' ≤ c ∧ c ≤ '9') ∨ c = '_' ∨ c = '.' ∨ c = '-' := by
    simp only [Char.isAlphanum, Char.isAlpha, Char.isUpper, Char.isLower, Char.isDigit, Bool.or_eq_true,
      Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq, Char.le_def, ge_iff_le, or_assoc]
    constructor <;> rintro (h | h | h | h | h | h) <;> simp_all
  have whole : chat.all (fun c => c.isAlphanum || c == '_' || c == '.' || c == '-') = true ↔
      ∀ c ∈ chat.toList, (c.isAlphanum || c == '_' || c == '.' || c == '-') = true := by simp
  simp only [sessionName, Bool.and_eq_true, whole, one]
  simp

end OpenMath.Invariants
