import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_011 : Goals.R_011 := by
  intro checkout command
  refine ⟨_, _, ?_, Facts.argument checkout, Facts.arguments command⟩
  simp only [worker, pull, toString, String.append_assoc]
  rfl

end OpenMath.Invariants
