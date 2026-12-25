import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private theorem fold_nodup (observed : Json) (expected : List (String × String)) :
    ∀ (rest : List Json) (state : List (String × Json) × List String),
      (state.1.map Prod.fst).Nodup →
      (((rest.foldl (fun (state : List (String × Json) × List String) need =>
        let (decision, acted) := settle observed expected state.2 need
        (upsert state.1 (text (get need "key")) decision,
          if acted then state.2 ++ [text (get need "repository")] else state.2)) state).1).map
        Prod.fst).Nodup := by
  intro rest
  induction rest with
  | nil =>
    intro state distinct
    exact distinct
  | cons need rest step =>
    intro state distinct
    exact step _ (Facts.upsert_nodup distinct)

theorem W5_032a : Goals.W5_032a := by
  intro needs observed expected
  unfold assign
  exact fold_nodup observed expected needs ([], []) (by simp)

end OpenMath.Invariants
