import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Investigation

namespace OpenMath.Invariants

theorem W6_060 : Goals.W6_060 := by
  intro seen settings stated holder settled
  have known : recorded (text (get seen "incident")) = true := by
    cases found : recorded (text (get seen "incident")) with
    | true => rfl
    | false =>
      refine absurd ?_ settled
      unfold observe
      split
      · exact Facts.get_mkObj (by decide) (by simp)
      · simp only [found, Bool.not_false, ite_true]
        exact Facts.get_mkObj (by decide) (by simp)
  simp only [recorded, Bool.and_eq_true, Bool.not_eq_true'] at known
  obtain ⟨rest, same⟩ := String.startsWith_string_iff.1 known.1
  refine ⟨rest, same.symm, fun next first => ?_⟩
  have after := known.2
  rw [← same] at after
  simp only [show rest.head? = some next from first, ← String.length_toList, List.drop_left, Option.any_some] at after
  exact after

end OpenMath.Invariants
