import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_020 : Goals.R_020 := by
  intro observed need expected used other
  have none (kind : String) (listed : kind ∈ ["wait", "work", "new", "send", "start", "recover"]) :
      (Wire.get need "kind" == Json.str kind) = false := by
    rw [← Bool.not_eq_true, same_text]; exact other kind listed
  unfold settle; dsimp only
  have k : [Json.str "new", .str "send", .str "start", .str "recover"].contains (Wire.get need "kind") = false := by
    simp [List.contains_cons, none]
  rw [none "wait" (by simp), none "work" (by simp), k]
  simp only [Bool.false_eq_true, ite_false, Bool.not_false, ite_true]
  split
  · split
    · exact ⟨_, _, rfl⟩
    · split <;> exact ⟨_, _, rfl⟩
  · exact ⟨_, _, rfl⟩

end OpenMath.Invariants
