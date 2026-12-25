import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_029 : Goals.R_029 :=
  ⟨rfl, fun _ => Facts.get_mkObj (by simp) (by simp)⟩

end OpenMath.Invariants
