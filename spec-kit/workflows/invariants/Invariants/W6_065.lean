import Goals

open Lean OpenMath.Wire

namespace OpenMath.Invariants

theorem W6_065 : Goals.W6_065 := by
  intro order decision judged admitted sealed
  have stated : (Json.str "accepted-independent-assessment" == .str "accepted-independent-assessment") = true :=
    same_text.2 rfl
  simp only [Investigation.sealable, admitted, stated, ite_true] at sealed
  split at sealed
  · contradiction
  · split at sealed
    · contradiction
    · split at sealed
      · contradiction
      · rename_i recorded same
        exact ⟨by simpa using recorded, by simpa [bne] using same⟩

end OpenMath.Invariants
