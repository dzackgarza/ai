import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Receiving

namespace OpenMath.Invariants

private theorem distinct_of_scopes {items : List Json} (ok : repeated (items.map (get · "scope_id")) = false) :
    Goals.distinct items := by
  induction items with
  | nil => exact .nil
  | cons first rest step =>
    simp only [List.map_cons, repeated, Bool.or_eq_false_iff] at ok
    refine .cons (fun other member id mine theirs => ?_) (step ok.2)
    have found : (rest.map (get · "scope_id")).contains (get first "scope_id") = true := by
      rw [List.contains_iff_exists_mem_beq]
      exact ⟨_, List.mem_map_of_mem member, by rw [mine, theirs]; exact same_text.2 rfl⟩
    rw [found] at ok
    exact absurd ok.1 (by decide)

theorem W4_028 : Goals.W4_028 := by
  intro limit stage decision next items subject ok
  simp only [received, step, refusal_append] at ok
  exact ⟨by simpa using accepted ok.1.1.1.2 List.mem_cons_self,
    distinct_of_scopes (by simpa using accepted ok.1.1.1.1 (List.mem_singleton.2 rfl))⟩

end OpenMath.Invariants
