import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_021 : Goals.R_021 := by
  intro observed need expected used kind unbound
  have refused : (let chats := rows (Wire.get (Wire.get (Wire.get observed "repositories") (text (Wire.get need "repository"))) "chats")
     chats.isEmpty || !chats.all bound) = true := by
    rcases unbound with none | ⟨chat, member, free⟩
    · simp [none]
    · simp only [Bool.or_eq_true, Bool.not_eq_true']
      exact .inr (Bool.eq_false_iff.2 fun all => by simpa [free] using List.all_eq_true.1 all chat member)
  dsimp only at refused
  unfold settle; dsimp only
  rw [kind, refused]
  have k1 : (Json.str "new" == Json.str "wait") = false := by simp [← Bool.not_eq_true, same_text]
  have k2 : (Json.str "new" == Json.str "work") = false := by simp [← Bool.not_eq_true, same_text]
  have k3 : (Json.str "new" == Json.str "new") = true := same_text.2 rfl
  simp only [k1, k2, k3, List.contains_cons, Bool.true_or, Bool.not_true, Bool.false_eq_true, ite_false, ite_true]
  split
  · split
    · exact .inl ⟨_, _, rfl⟩
    · split <;> exact .inl ⟨_, _, rfl⟩
  · exact .inr ⟨_, rfl⟩

end OpenMath.Invariants
