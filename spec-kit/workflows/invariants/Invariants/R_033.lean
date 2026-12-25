import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_033 : Goals.R_033 := by
  intro record field
  unfold projection
  constructor
  · split <;> simp_all
  · intro value; split <;> simp_all

end OpenMath.Invariants
