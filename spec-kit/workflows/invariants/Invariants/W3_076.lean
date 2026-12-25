import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Facts

namespace OpenMath.Invariants

theorem W3_076 : Goals.W3_076 := by
  intro used limit
  have grants : Research.grants (Research.granted used limit) = Research.available used limit := by
    unfold Research.grants Research.granted
    rw [get_mkObj (key := "available") (value := .bool (Research.available used limit)) (by simp) (by simp)]
    cases Research.available used limit <;> decide
  refine ⟨by rw [grants]; simp [Research.available], get_mkObj (by simp) (by simp [Research.remaining]; rfl), ?_⟩
  rw [grants]
  simp only [Research.available, decide_eq_false_iff_not]
  omega

end OpenMath.Invariants
