import Facts
import Goals

namespace OpenMath.Invariants

theorem R_043 : Goals.R_043 := by
  intro arguments decide attempts confirm check
  unfold Decide.main
  split
  · exact absurd rfl (decide _)
  · exact absurd rfl (attempts _)
  · exact absurd rfl (confirm _ _)
  · exact absurd rfl (check _ _)
  · rfl

end OpenMath.Invariants
