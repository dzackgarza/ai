import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Coordinate

namespace OpenMath.Invariants

theorem W6_024 : Goals.W6_024 := by
  intro state reason found
  unfold undelivered at found
  split at found
  · contradiction
  · split at found
    · rename_i complete
      exact ⟨fun _ => (Option.some.inj found).symm, fun other => absurd (same_text.1 complete) other⟩
    · rename_i running
      exact ⟨fun complete => absurd (same_text.2 complete) running, fun _ => (Option.some.inj found).symm⟩

end OpenMath.Invariants
