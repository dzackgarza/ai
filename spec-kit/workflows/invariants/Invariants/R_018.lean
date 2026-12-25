import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_018 : Goals.R_018 := by
  intro row
  simp only [bound, Orchestrator.named, Bool.and_eq_true, List.all_eq_true]
  refine and_congr ⟨fun all field listed => ?_, fun all field listed => ?_⟩ Iff.rfl
  · have held := all field listed
    generalize Wire.get (Wire.get row "ref") field = value at held ⊢
    cases value with
    | str name => exact ⟨name, rfl, held⟩
    | _ => simp [Orchestrator.located] at held
  · obtain ⟨name, same, held⟩ := all field listed
    rw [same]; exact held

end OpenMath.Invariants
