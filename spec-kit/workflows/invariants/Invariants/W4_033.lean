import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Receiving

namespace OpenMath.Invariants

private theorem written_of_stated {value : Json} {key : String} (ok : stated value key = true) :
    Goals.written value key := by
  unfold stated at ok
  split at ok
  · rename_i words found
    exact ⟨words, found, by simpa using ok⟩
  · contradiction

theorem W4_033 : Goals.W4_033 := by
  intro limit stage decision next items subject ok
  simp only [received, step, refusal_append] at ok
  have held := ok.1.1.1.2
  simp only [examinations, refusal, Option.map_eq_none_iff, List.find?_eq_none, List.mem_cons, List.not_mem_nil,
    or_false, forall_eq_or_imp, forall_eq, Bool.not_eq_true', Bool.not_eq_false, List.all_eq_true, Bool.or_eq_true,
    Bool.and_eq_true, List.any_eq_true, reviews, reconstructs, same_text] at held
  obtain ⟨_, kinds, _, asked, _, some⟩ := held
  refine ⟨kinds, some, fun item member review question listed => ?_⟩
  have known : ∃ pair ∈ questions, pair.1 = question := by
    simp only [List.mem_cons, List.not_mem_nil, or_false] at listed
    rcases listed with rfl | rfl | rfl | rfl <;> simp [questions]
  obtain ⟨pair, among, rfl⟩ := known
  rcases asked item member with other | each
  · rw [same_text.2 review] at other
    contradiction
  · exact written_of_stated (each pair among)

end OpenMath.Invariants
