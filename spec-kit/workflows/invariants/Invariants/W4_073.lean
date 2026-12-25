import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Receiving

namespace OpenMath.Invariants

theorem W4_073 : Goals.W4_073 := by
  intro limit stage decision next items subject
  constructor <;> intro ok <;>
    simp only [received, step, refusal_append] at ok <;>
    have counted := accepted ok.1.1.1.2 (List.mem_singleton.2 rfl) <;>
    simp only [decide_eq_true_eq] at counted <;> omega

end OpenMath.Invariants
