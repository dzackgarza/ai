import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private theorem fold (observed : Json) (expected : List (String × String)) (key : String) :
    ∀ (rest : List Json) (state : List (String × Json) × List String),
      (∀ need ∈ rest, text (Wire.get need "key") ≠ key) →
      ((rest.foldl (fun (state : List (String × Json) × List String) need =>
        let (decision, acted) := settle observed expected state.2 need
        (upsert state.1 (text (Wire.get need "key")) decision,
          if acted then state.2 ++ [text (Wire.get need "repository")] else state.2)) state).1).lookup key = state.1.lookup key := by
  intro rest
  induction rest with
  | nil => intro state _; rfl
  | cons need rest step =>
    intro state other
    refine (step _ fun later member => other later (List.mem_cons_of_mem _ member)).trans ?_
    refine (Facts.lookup_upsert _ _ _ _).trans ?_
    simp [(other need List.mem_cons_self).symm]

theorem R_022 : Goals.R_022 := by
  intro before after need observed expected other
  unfold assign
  rw [List.foldl_append, List.foldl_cons]
  refine ⟨_, (fold _ _ _ _ _ other).trans ((Facts.lookup_upsert _ _ _ _).trans (by simp; rfl))⟩

end OpenMath.Invariants
