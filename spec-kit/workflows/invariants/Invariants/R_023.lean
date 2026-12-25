import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_023 : Goals.R_023 := by
  intro observed answers candidate
  refine ⟨List.filter_sublist, ?_⟩
  simp [admissible, List.mem_filter, and_assoc]

end OpenMath.Invariants
