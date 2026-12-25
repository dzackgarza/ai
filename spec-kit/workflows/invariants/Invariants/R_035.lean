import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_035 : Goals.R_035 := by
  intro need observed native fleet limited expected held
  unfold effectEnabled at held
  dsimp only at held
  simp only [Bool.and_eq_true] at held
  obtain ⟨⟨⟨held, _⟩, _⟩, _⟩ := held
  dsimp only
  constructor
  · intro new
    simp only [new, same_text.2 rfl, ite_true, Bool.and_eq_true, List.all_eq_true] at held
    exact held
  · intro other
    have different : (Wire.get need "kind" == .str "new") = false := by simp [← Bool.not_eq_true, same_text, other]
    simp only [different, Bool.false_eq_true, ite_false, Bool.and_eq_true, beq_iff_eq] at held
    exact ⟨held.1.1, held.1.2, List.length_eq_one_iff.1 held.2⟩

end OpenMath.Invariants
