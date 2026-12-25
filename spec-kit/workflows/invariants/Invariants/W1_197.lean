import Facts
import Goals
import PublishProof

namespace OpenMath.Invariants

open Publish Goals

theorem W1_197 : Goals.W1_197 := by
  intro found start
  refine Classical.byContradiction fun never => ?_
  have going : ∀ count ≤ 3, last (next (moved found start count)) = false := fun count small =>
    Bool.eq_false_iff.mpr fun ended => never ⟨count, small, ended⟩
  have fewer : ∀ count ≤ 3, remaining (moved found start (count + 1)) < remaining (moved found start count) :=
    fun count small => moves_end _ _ (going count small)
  have few := few_moves (moved found start 0)
  have one : remaining (moved found start 1) < remaining (moved found start 0) := fewer 0 (by omega)
  have two : remaining (moved found start 2) < remaining (moved found start 1) := fewer 1 (by omega)
  have three : remaining (moved found start 3) < remaining (moved found start 2) := fewer 2 (by omega)
  have four : remaining (moved found start 4) < remaining (moved found start 3) := fewer 3 (by omega)
  omega

end OpenMath.Invariants
