import Facts
import Goals

open Lean OpenMath.Wire

namespace OpenMath.Invariants

theorem W6_085 : Goals.W6_085 := by
  constructor
  · intro spent limit
    simp [Occurrence.atLeast]
  · intro value limit h
    cases value with
    | num spent =>
      cases limit with
      | num allowed => exact ⟨spent, allowed, rfl, rfl⟩
      | _ => simp [Occurrence.atLeast] at h
    | _ => simp [Occurrence.atLeast] at h

end OpenMath.Invariants
