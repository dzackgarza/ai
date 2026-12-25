import Facts
import Goals
import Invariants.W5_031

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private theorem kind_waiting (need : Json) (kind detail : String) :
    get (waiting need kind detail) "kind" = .str "wait" := by
  unfold waiting
  have names : "kind" ∉ (subject need).map Prod.fst := by
    intro member
    obtain ⟨pair, inside, same⟩ := List.mem_map.1 member
    have listed := subject_identifiers inside
    rw [same] at listed
    exact absurd listed (by decide)
  refine Facts.get_mkObj ?_ (by simp)
  rw [List.map_append, List.nodup_append]
  refine ⟨Facts.subject_distinct need, by simp, fun name member other last same => ?_⟩
  subst same
  simp only [List.map_cons, List.map_nil, List.mem_cons, List.not_mem_nil, or_false] at last
  rcases last with rfl | rfl
  · exact names member
  · obtain ⟨pair, inside, same⟩ := List.mem_map.1 member
    have listed := subject_identifiers inside
    rw [same] at listed
    exact absurd listed (by decide)

private theorem settle_quota {observed : Json} {expected : List (String × String)} {used : List String} {need : Json}
    (full : truthy (get observed "limited") = true) :
    get (settle observed expected used need).1 "kind" = .str "wait" ∨
      get (settle observed expected used need).1 "kind" = .str "work" := by
  by_cases work : get need "kind" = .str "work"
  · simp only [settle, same_text.2 work]
    split
    · exact .inl (kind_waiting ..)
    · split
      · split
        · exact .inl (kind_waiting ..)
        · split <;> exact .inl (kind_waiting ..)
      · exact .inr work
  · have other : (get need "kind" != .str "work") = true := other_text.2 work
    simp only [settle, full, other, Bool.and_self]
    split
    · exact .inl (kind_waiting ..)
    · split
      · split
        · exact .inl (kind_waiting ..)
        · split <;> exact .inl (kind_waiting ..)
      · rename_i refused
        simp [Recovery.authorized_iff] at refused

theorem W5_029 : Goals.W5_029 := by
  intro needs observed expected full pair member
  obtain ⟨need, _, used, same, _⟩ := W5_031 needs observed expected pair member
  rw [same]
  exact settle_quota full

end OpenMath.Invariants
