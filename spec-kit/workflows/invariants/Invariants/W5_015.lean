import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Facts

namespace OpenMath.Invariants

private theorem same {a b : List String} (h : Cycle.sameSet a b = true) (key : String) : key ∈ a ↔ key ∈ b := by
  simp only [Cycle.sameSet, Bool.and_eq_true, List.all_eq_true, List.contains_iff_mem] at h
  exact ⟨h.1 key, h.2 key⟩

theorem W5_015 : Goals.W5_015 := by
  intro input record accepted
  obtain ⟨subjects, returns, found⟩ := collected accepted
  unfold Cycle.collect at found
  obtain ⟨_, _, found⟩ := bound found
  obtain ⟨_, _, found⟩ := bound found
  obtain ⟨_, _, found⟩ := bound found
  obtain ⟨_, _, found⟩ := bound found
  obtain ⟨_, _, found⟩ := bound found
  obtain ⟨_, distinct, found⟩ := bound found
  obtain ⟨_, commands, found⟩ := bound found
  obtain ⟨_, operations, found⟩ := bound found
  obtain ⟨recoveries, recovered, found⟩ := bound found
  obtain ⟨_, covered, found⟩ := bound found
  clear found
  have distinct := required distinct
  have commands := same (required commands)
  have operations := same (required operations)
  have covered := required covered
  rw [Bool.and_eq_true, beq_iff_eq] at covered
  obtain ⟨long, all⟩ := mapped recovered
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · simpa [List.map_map, Function.comp_def] using distinct
  · simpa using commands
  · simpa using operations
  · simpa [long] using covered.1
  · intro run
    rw [same covered.2, all]
    refine ⟨fun ⟨key, member, h⟩ => ⟨key, member, ?_⟩, fun ⟨key, member, lane, there, h⟩ => ⟨key, member, ?_⟩⟩
    · split at h
      · next lane there => cases h; exact ⟨lane, there, rfl⟩
      · cases h
    · rw [there, h]; rfl

end OpenMath.Invariants
