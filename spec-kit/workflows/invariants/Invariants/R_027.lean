import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_027 : Goals.R_027 := by
  intro repository base lanes
  have same (lane : Json) : (Wire.get lane "workflow" != .str maintenanceWorkflow) = false ↔
      Wire.get lane "workflow" = .str "disk-repair" := by
    simp [bne, same_text, maintenanceWorkflow]
  unfold unassigned
  constructor
  · split
    · rename_i agent; simp [agent]
    · rename_i agent
      split
      · rename_i found
        obtain ⟨lane, member, other⟩ := List.any_eq_true.1 found
        simp only [reduceCtorEq, false_iff, not_and]
        intro _ all
        rw [(same lane).2 (all lane member)] at other
        cases other
      · rename_i found
        simp only [true_iff]
        exact ⟨by simpa using agent, fun lane member => (same lane).1 (by simpa using fun h => found (List.any_eq_true.2 ⟨lane, member, h⟩))⟩
  · intro decision found
    split at found
    · exact .inl ⟨_, (Option.some.inj found).symm⟩
    · split at found
      · exact .inr ⟨_, (Option.some.inj found).symm⟩
      · cases found

end OpenMath.Invariants
