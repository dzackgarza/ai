import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_014 : Goals.R_014 := by
  intro need kind detail
  have names : ∀ name ∈ (subject need).map Prod.fst, name ∈ identifiers := by
    intro name member
    obtain ⟨pair, inside, rfl⟩ := List.mem_map.mp member
    exact subject_identifiers inside
  have distinct : ((subject need ++ [("kind", Json.str "wait"),
      ("wait", Json.mkObj [("kind", kind), ("evidence", detail)])]).map Prod.fst).Nodup := by
    rw [List.map_append, List.nodup_append]
    refine ⟨Facts.subject_distinct need, by simp, ?_⟩
    intro name member other last same
    have listed := names name member
    simp at last
    rcases last with rfl | rfl <;> subst same <;> simp [identifiers] at listed
  have wait : Wire.get (waiting need kind detail) "wait" = Json.mkObj [("kind", kind), ("evidence", detail)] :=
    Facts.get_mkObj distinct (by simp)
  refine ⟨fun field listed => ?_, Facts.get_mkObj distinct (by simp), ?_, ?_, Facts.get_mkObj_absent ?_⟩
  · have other : field ≠ "kind" ∧ field ≠ "wait" := by
      constructor <;> rintro rfl <;> simp [identifiers] at listed
    cases found : need.getObjVal? field with
    | ok value =>
      refine (Facts.get_mkObj distinct (value := value) (List.mem_append_left _
        (List.mem_filterMap.mpr ⟨field, listed, by simp [found, Except.toOption]⟩))).trans ?_
      simp [Wire.get, found, Except.toOption]
    | error message =>
      refine (Facts.get_mkObj_absent ?_).trans ?_
      · simp [subject, found, Except.toOption, other]
      · simp [Wire.get, found, Except.toOption]
  · rw [wait]; exact Facts.get_mkObj (by simp) (by simp)
  · rw [wait]; exact Facts.get_mkObj (by simp) (by simp)
  · intro member
    rw [List.map_append, List.mem_append] at member
    rcases member with member | member
    · have := names _ member; simp [identifiers] at this
    · simp at member

end OpenMath.Invariants
