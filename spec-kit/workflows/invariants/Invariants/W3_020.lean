import RegisterDesk
import Goals

open OpenMath.Clerk

namespace OpenMath.Invariants

theorem W3_020 : Goals.W3_020 := by
  intro filer form allowed
  by_cases reviewer : filer = "agent-reviewer"
  · simp only [reviewDesk, reviewer, beq_self_eq_true, ite_true] at allowed
    cases form <;> simp_all [files]
  · simp only [reviewDesk, beq_eq_false_iff_ne.2 reviewer, Bool.false_eq_true, ite_false] at allowed
    cases form <;> simp_all [files]

end OpenMath.Invariants
