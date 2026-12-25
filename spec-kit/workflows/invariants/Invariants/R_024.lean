import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_024 : Goals.R_024 := by
  intro observed answers need found
  unfold maintenanceNeed at found
  dsimp only at found
  split at found
  · cases found
  · rename_i target line chosen
    split at found
    · rename_i name unique
      refine ⟨target, name, ?_, unique, ?_⟩
      · split at chosen
        · obtain ⟨lane, first, same⟩ := Option.map_eq_some_iff.1 chosen
          exact .inl ⟨lane, List.mem_reverse.1 (List.mem_of_find?_eq_some first), (congrArg Prod.fst same).symm⟩
        · obtain ⟨candidate, first, same⟩ := Option.map_eq_some_iff.1 chosen
          exact .inr ⟨candidate, List.mem_of_find?_eq_some first, (congrArg Prod.fst same).symm⟩
      · rw [← Option.some.inj found]
        exact ⟨Facts.get_mkObj (by simp) (by simp), Facts.get_mkObj (by simp) (by simp),
          Facts.get_mkObj (by simp) (by simp)⟩
    · cases found

end OpenMath.Invariants
