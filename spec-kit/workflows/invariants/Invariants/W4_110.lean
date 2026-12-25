import Facts
import Goals

open Lean OpenMath.Wire

namespace OpenMath.Invariants

theorem W4_110 : Goals.W4_110 := by
  intro name
  simp only [Research.scopeId]
  cases name.toList with
  | nil => simp [Research.scopeChars]
  | cons first rest =>
    simp only [Research.scopeChars, Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true, Bool.or_eq_true, beq_iff_eq, List.length_cons, List.head?_cons, Option.mem_some_iff, forall_eq', List.mem_cons, forall_eq_or_imp, or_assoc]
    constructor
    · intro ok
      obtain ⟨⟨alphanum, length⟩, allowed⟩ := ok
      exact ⟨by omega, by omega, alphanum, Or.inl alphanum, allowed⟩
    · intro ok
      obtain ⟨positive, bounded, alphanum, head, allowed⟩ := ok
      have length : rest.length ≤ 159 := by omega
      exact ⟨⟨alphanum, length⟩, allowed⟩

end OpenMath.Invariants
