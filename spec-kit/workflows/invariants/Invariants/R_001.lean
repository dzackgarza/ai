import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_001 : Goals.R_001 := Facts.get_merge

end OpenMath.Invariants
