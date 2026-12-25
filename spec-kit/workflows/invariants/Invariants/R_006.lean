import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_006 : Goals.R_006 := by
  intro c
  simp only [plain, Char.isAlphanum, Char.isAlpha, Char.isUpper, Char.isLower, Char.isDigit, Bool.or_eq_true,
    Bool.and_eq_true, decide_eq_true_eq, String.contains_char_eq, Char.le_def]
  simp only [ge_iff_le, or_assoc]
  constructor
  · rintro (h | h | h | h) <;> simp_all
  · rintro (h | h | h | h) <;> simp_all

end OpenMath.Invariants
