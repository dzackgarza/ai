import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_012 : Goals.R_012 := by
  unfold Goals.R_012 List.Nodup
  decide

end OpenMath.Invariants
