import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Receiving

namespace OpenMath.Invariants

theorem W4_032 : Goals.W4_032 := by
  intro receiver limit next items subject ok
  simp only [received, refusal_append] at ok
  have named := ok.1.2
  simp only [beq_self_eq_true, same_text.2 rfl, Bool.and_self, ite_true] at named
  have other := accepted named (List.mem_singleton.2 rfl)
  constructor
  · rintro rfl
    exact absurd other (by decide)
  · intro word member same
    subst same
    simp only [List.mem_cons, List.not_mem_nil, or_false] at member
    rcases member with rfl | rfl | rfl | rfl <;> exact absurd other (by decide)

end OpenMath.Invariants
