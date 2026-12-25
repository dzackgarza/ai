import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Facts

namespace OpenMath.Invariants

theorem W4_029 : Goals.W4_029 := by
  intro name digest permitted ⟨first, rest, shape, begins⟩ long hex
  unfold Research.bounded Research.scopeId
  split
  · next short =>
    rw [← String.length_toList, shape, List.length_cons] at short
    rw [shape]
    simp only [Research.scopeChars, begins, Bool.true_and, Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true]
    exact ⟨by omega, fun c member => permitted c (shape ▸ List.mem_cons_of_mem _ member)⟩
  · next wide =>
    simp only [String.toList_append, String.toList_ofList, shape, List.take_succ_cons, List.cons_append, Research.scopeChars,
      begins, Bool.true_and, Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true]
    have := String.length_toList (s := digest)
    constructor
    · simp only [List.length_append, List.length_take]
      have : ("-" : String).toList.length = 1 := by decide
      omega
    · intro c member
      simp only [List.mem_append] at member
      rcases member with (member | member) | member
      · exact permitted c (shape ▸ List.mem_cons_of_mem _ (List.mem_of_mem_take member))
      · have : c = '-' := by simpa using member
        subst this; decide
      · simp [hex c member]

end OpenMath.Invariants
