import Facts
import Goals

open Lean OpenMath.Wire

namespace OpenMath.Invariants

theorem W4_087 : Goals.W4_087 := by
  intro row member promises state log read accepted
  simp only [List.mem_cons, List.not_mem_nil, or_false] at member
  rcases member with rfl | rfl | rfl <;>
  · have shown := Facts.concluded read accepted (List.mem_append_left _ List.mem_cons_self)
    simpa [Paths.Claim.every, Paths.Claim.chose, Paths.Claim.printed, Paths.Claim.since, Paths.Claim.holds, Concluded.shows,
      Paths.Fact.holds, Goals.answer, Goals.output, Goals.later, and_assoc] using shown

end OpenMath.Invariants
