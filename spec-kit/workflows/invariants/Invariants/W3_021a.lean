import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Clerk

namespace OpenMath.Invariants

theorem W3_021a : Goals.W3_021a := by
  intro answers index joint found passes answer inside own mine
  unfold jointPolicies at found
  rw [Facts.get_mkObj (value := Json.arr _) (by simp) List.mem_cons_self] at found
  simp only [rows, List.getElem?_map, List.getElem?_zipIdx, Option.map_map, Option.map_eq_some_iff,
    Function.comp] at found
  obtain ⟨first, _, rfl⟩ := found
  rw [Facts.get_mkObj (value := Json.str _) (by simp) (List.mem_cons_of_mem _ List.mem_cons_self)] at passes
  by_cases none_failed : (((answers.map fun answer => rows (get answer "policies")).filterMap (·[0 + index]?)).filter
      fun entry => get entry "result" != .str "pass").isEmpty = true
  · simp only [List.isEmpty_iff, List.filter_eq_nil_iff, List.mem_filterMap, List.mem_map] at none_failed
    have passed := none_failed own ⟨_, ⟨answer, inside, rfl⟩, by simpa using mine⟩
    rw [other_text] at passed
    exact Classical.not_not.1 passed
  · exact absurd (Json.str.inj ((congrArg Json.str (ite_eq_right_of_eq_false _ _ (eq_false none_failed))).symm.trans passes))
      (by decide)

end OpenMath.Invariants
