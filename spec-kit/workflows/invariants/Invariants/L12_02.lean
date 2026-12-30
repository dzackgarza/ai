import Goals
import Facts

/-! Invariant L12-02. -/

open Lean OpenMath.Wire OpenMath.Clerk

namespace OpenMath.Invariants

theorem L12_02 : Goals.L12_02 := by
  intro register subject newest entry phase kind found adverse here form same runs
  have known : phase ∈ Clerk.judgedAgain (get subject "phase") := by
    rcases kind with ⟨kind, known⟩ | ⟨kind, known⟩ <;> rw [kind]
    · exact known
    · exact known
  simp only [Clerk.precedingFor, List.mem_append]
  refine .inl ?_
  rw [List.mem_flatMap]
  refine ⟨phase, known, ?_⟩
  simp only [Clerk.openIn, found, adverse]
  rw [ite_eq_left (by rfl), List.mem_filter]
  refine ⟨here, ?_⟩
  simp only [Bool.and_eq_true]
  exact ⟨⟨same_text.2 form, same_text.2 same⟩, runs⟩

end OpenMath.Invariants
