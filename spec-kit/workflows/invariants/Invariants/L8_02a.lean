import Goals

open Lean OpenMath.Wire OpenMath.Clerk

namespace OpenMath.Invariants

theorem L8_02a : Goals.L8_02a := by
  refine ⟨?_, ?_, ?_⟩
  · intro register asked entry finding inside form named listed holding unsettled
    simp only [held, List.mem_map]
    refine ⟨⟨get entry "request", natural (get entry "number"), text (get finding "id"), finding⟩, ?_, rfl⟩
    refine owed_until_settled register asked _ ?_ unsettled
    simp only [raised, List.mem_flatMap, List.mem_filter, List.mem_map, Bool.and_eq_true]
    exact ⟨entry, ⟨inside, same_text.2 form, named⟩, finding, ⟨listed, by rw [holding]; rfl⟩, rfl⟩
  · intro register asked found none
    simp only [settledSince, List.any_eq_false]
    intro request member
    have early := none request member
    simp [Nat.not_lt.mpr early]
  · exact fun answer passes => (aligned_shown passes).2.2.1

end OpenMath.Invariants
