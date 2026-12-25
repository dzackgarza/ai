import Facts
import Goals

open Lean OpenMath.Wire

namespace OpenMath.Invariants

theorem W7_063 : Goals.W7_063 := by
  intro trivial paths
  simp only [Stage.ownPaths, Stage.definitions, Bool.or_eq_true, Bool.and_eq_true,
    List.all_eq_true, Bool.not_eq_true', List.isEmpty_eq_false_iff]
  exact Iff.rfl

end OpenMath.Invariants
