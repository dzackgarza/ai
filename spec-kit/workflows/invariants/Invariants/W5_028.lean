import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect

namespace OpenMath.Invariants

private theorem full_iff (value : Json) :
    full value = true ↔ ∃ used : JsonNumber, value = .num used ∧
      100 * (10 ^ used.exponent : Nat) ≤ used.mantissa := by
  unfold full
  split
  · simp
  · rename_i other
    simp only [Bool.false_eq_true, false_iff, not_exists, not_and]
    exact fun used same => absurd same (other used)

theorem W5_028 : Goals.W5_028 := by
  intro fleet allocations meter agents
  have shown : get (observe fleet allocations meter agents) "limited" =
      .bool ((rows (get meter "rows")).isEmpty || (rows (get meter "rows")).any fun row => full (get row "pct_used")) := by
    unfold observe
    exact Facts.get_mkObj (by simp) (by simp)
  rw [shown]
  simp only [Json.bool.injEq, Bool.or_eq_true, List.isEmpty_iff, List.any_eq_true, full_iff]

end OpenMath.Invariants
