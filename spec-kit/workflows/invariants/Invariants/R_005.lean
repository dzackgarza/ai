import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_005 : Goals.R_005 := by
  refine ⟨rfl, rfl, rfl, rfl, fun held none => ?_, fun held none => ?_, fun value real => ?_⟩
  · simp [Decide.word, truthy, none]
  · simp [Decide.word, truthy, none]
  · simp [Decide.word, real]

end OpenMath.Invariants
