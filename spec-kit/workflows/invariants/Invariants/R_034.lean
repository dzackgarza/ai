import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_034 : Goals.R_034 := by
  intro r f
  cases e : r.getObjVal? f <;> simp [has, absent, Wire.get, e, Except.toOption]

end OpenMath.Invariants
