import Facts
import Goals

open Lean OpenMath.Wire

namespace OpenMath.Invariants

theorem W6_039 : Goals.W6_039 := by
  intro promises state log read accepted
  have shown := Facts.concluded read accepted (List.mem_append_left _ List.mem_cons_self)
  simpa [Paths.Claim.every, Paths.Claim.chose, Paths.Claim.printed, Paths.Claim.since, Paths.Claim.holds, Concluded.shows,
    Paths.Fact.holds, Goals.answer, Goals.output, Goals.later, and_assoc] using shown

end OpenMath.Invariants
