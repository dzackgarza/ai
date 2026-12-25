import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Receiving

namespace OpenMath.Invariants

theorem W4_105 : Goals.W4_105 := by
  intro receiver limit decision next items subject ok some
  simp only [received, refusal_append] at ok
  have designed := ok.1.1.2
  simp only [beq_self_eq_true, ite_true] at designed
  have chosen := accepted designed (List.mem_singleton.2 rfl)
  simp only [Bool.or_eq_true, List.isEmpty_iff] at chosen
  exact same_text.1 (chosen.resolve_left some)

end OpenMath.Invariants
