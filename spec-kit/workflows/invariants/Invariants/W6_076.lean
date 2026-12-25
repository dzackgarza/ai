import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Occurrence

namespace OpenMath.Invariants

theorem W6_076 : Goals.W6_076 := by
  intro seen known result blocker ended
  have placed : (get seen "occurrence" == .null) = false := by
    cases found : get seen "occurrence" == .null with
    | false => rfl
    | true =>
      rw [same_null.1 found] at known
      exact absurd known.symm Json.noConfusion
  have named : (get (get (get seen "occurrence") "operation") "kind" != .str "initial-implementation") = false := by
    simp [bne, same_text.2 known]
  have still : (Json.null != .null) = false := rfl
  simp only [initial, placed, named, result, blocker, still, same_text.2 ended, Bool.or_self, Bool.false_eq_true,
    ite_false, ite_true]
  exact Facts.get_mkObj (by simp) (by simp)

end OpenMath.Invariants
