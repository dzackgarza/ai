import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_026 : Goals.R_026 := by
  intro order need
  exact ⟨Facts.lookup_upsert _ _ _, Facts.keys_upsert _ _ _, rfl, rfl⟩

end OpenMath.Invariants
