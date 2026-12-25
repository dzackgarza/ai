import Goals

open Lean OpenMath.Wire OpenMath.Clerk

namespace OpenMath.Invariants

theorem L8_02a : Goals.L8_02a := by
  constructor
  · intro register asked entry finding inside form named listed holding
    simp only [held, List.mem_flatMap, List.mem_filter, List.mem_map, Bool.and_eq_true]
    exact ⟨entry, ⟨inside, same_text.2 form, named⟩, finding, ⟨listed, by rw [holding]; rfl⟩, rfl⟩
  · exact fun answer passes => (aligned_shown passes).2.2.1

end OpenMath.Invariants
