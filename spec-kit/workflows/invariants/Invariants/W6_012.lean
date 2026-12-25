import Facts
import Goals
import Invariants.W6_011

open Lean OpenMath.Wire

namespace OpenMath.Invariants

theorem W6_012 : Goals.W6_012 := by
  intro promises state log read incomplete
  cases found : Concluded.judged promises state log with
  | error why => exact ⟨why, rfl⟩
  | ok done => exact absurd (W6_011 promises state log read found).1 incomplete

end OpenMath.Invariants
