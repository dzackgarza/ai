import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Coordinate

namespace OpenMath.Invariants

theorem W6_025 : Goals.W6_025 := by
  intro state found
  unfold undelivered at found
  split at found
  · rename_i done
    simp only [delivered, Bool.and_eq_true, same_text] at done
    exact ⟨done.1.1.2, done.1.2, done.2⟩
  · split at found <;> contradiction

end OpenMath.Invariants
