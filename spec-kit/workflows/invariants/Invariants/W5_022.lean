import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Facts

namespace OpenMath.Invariants

theorem W5_022 : Goals.W5_022 := by
  intro facts work returns runs decision lane lanes results there kind key repository unit outcome evidence full owners
  have parsed : Cycle.Action.parse "work" = some .work := by decide
  have words : truthy (get lane "work_unit") = true := by
    cases h : get lane "work_unit" with
    | str s => rw [h] at unit; cases e : s.isEmpty <;> simp_all [truthy, text, blank]
    | _ => simp [h, text, blank] at unit
  have other : ((Json.str "obstacle") == (Json.str "done")) = false := by decide
  have same : ((Json.str "obstacle") == (Json.str "obstacle")) = true := by decide
  have own : ((Json.str Cycle.supervision) == (Json.str Cycle.supervision)) = true := by decide
  unfold Cycle.settle
  simp only [there, kind, key, repository, outcome, evidence, parsed, words, Cycle.require, Cycle.covers, other,
    same, own, owners, Option.getD_some, Cycle.Action.outcomes]
  simp [full, unit, pure, Except.pure, bind, Except.bind]
  exact ⟨_, _, ⟨rfl, rfl⟩, get_mkObj (by simp) (by simp [Cycle.Outcome.name])⟩

end OpenMath.Invariants
