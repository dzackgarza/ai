import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Facts

namespace OpenMath.Invariants

theorem R_002 : Goals.R_002 := by
  intro value
  unfold Decide.literal
  dsimp only
  generalize chosen : (if (value.contains '\'' && !value.contains '"') = true then '"' else '\'') = mark
  have either : mark = '\'' ∨ mark = '"' := by split at chosen <;> simp [← chosen]
  refine ⟨mark, by rcases either with rfl | rfl <;> simp, (value.toList.map fun c =>
    if c == '\\' then "\\\\" else if c == mark then "\\" ++ String.singleton c
    else if c == '\n' then "\\n" else if c == '\r' then "\\r" else if c == '\t' then "\\t"
    else String.singleton c).flatMap String.toList, ?_, ?_⟩
  · simp [String.toList_join]
  · clear chosen
    induction value.toList with
    | nil => rfl
    | cons c rest step =>
      simp only [List.map_cons, List.flatMap_cons]
      generalize (List.map _ rest).flatMap String.toList = tail at step ⊢
      by_cases a : c = '\\'
      · subst a; simp [Goals.python, step]
      · by_cases b : c = mark
        · subst b
          rcases either with rfl | rfl <;> simp [Goals.python, step]
        · by_cases n : c = '\n'
          · subst n; simp [Goals.python, step, b]
          · by_cases r : c = '\r'
            · subst r; simp [Goals.python, step, b]
            · by_cases t : c = '\t'
              · subst t; simp [Goals.python, step, b]
              · simp [a, b, n, r, t, Goals.python, step]

end OpenMath.Invariants
