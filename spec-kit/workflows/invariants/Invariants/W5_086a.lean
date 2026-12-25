import Facts
import Goals

open Lean OpenMath.Wire

namespace OpenMath.Invariants

theorem W5_086a : Goals.W5_086a := by
  intro input accepted ok
  unfold Cycle.collect at ok
  dsimp only at ok
  by_cases distinct : ((rows (get (get input "facts") "lanes")).map fun lane => text (get lane "key")).Nodup
  · exact distinct
  · have refused : decide ((((rows (get (get input "facts") "lanes")).map fun lane =>
        (text (get lane "key"), lane)).map Prod.fst).Nodup) = false := by
      rw [List.map_map]; exact decide_eq_false distinct
    rw [refused] at ok
    simp [Cycle.require, bind, Except.bind, throw, throwThe, MonadExceptOf.throw] at ok

end OpenMath.Invariants
