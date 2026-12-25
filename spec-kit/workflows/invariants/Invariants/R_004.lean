import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_004 : Goals.R_004 := by
  refine ⟨fun _ => rfl, fun value other => ?_⟩
  cases value with
  | str held => exact absurd rfl (other held)
  | _ => rfl

end OpenMath.Invariants
