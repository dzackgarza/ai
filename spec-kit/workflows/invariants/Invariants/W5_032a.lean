import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private theorem upsert_nodup {items : List (String × Json)} {key : String} {value : Json}
    (distinct : (items.map Prod.fst).Nodup) :
    ((upsert items key value).map Prod.fst).Nodup := by
  unfold upsert
  split
  · have same : (items.map fun pair => if pair.1 == key then (key, value) else pair).map Prod.fst =
        items.map Prod.fst := by
      rw [List.map_map]
      apply List.map_congr_left
      intro pair _
      by_cases equal : pair.1 = key <;> simp [equal]
    simp only [same]
    exact distinct
  · rename_i present
    have absent : key ∉ items.map Prod.fst := by simpa using present
    simp only [List.map_append, List.map_cons, List.map_nil]
    rw [List.nodup_append]
    refine ⟨distinct, by simp, ?_⟩
    intro name member other last same
    simp at last
    subst last
    subst same
    exact absent member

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
    exact step _ (upsert_nodup distinct)

theorem W5_032a : Goals.W5_032a := by
  intro needs observed expected
  unfold assign
  exact fold_nodup observed expected needs ([], []) (by simp)

end OpenMath.Invariants
