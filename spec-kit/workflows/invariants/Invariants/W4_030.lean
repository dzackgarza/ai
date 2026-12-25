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

theorem W4_030 : Goals.W4_030 := by
  intro limit stage decision next items subject ok
  simp only [received, step, refusal_append] at ok
  have held := ok.1.1.1.2
  have few := accepted held (check := (_, _)) List.mem_cons_self
  have go := accepted held (check := (_, _)) (List.mem_cons_of_mem _ List.mem_cons_self)
  have task := accepted held (check := (_, _)) (List.mem_cons_of_mem _ (List.mem_cons_of_mem _ List.mem_cons_self))
  have about := accepted held (check := (_, _))
    (List.mem_cons_of_mem _ (List.mem_cons_of_mem _ (List.mem_cons_of_mem _ List.mem_cons_self)))
  match items with
  | [] => exact .inl ⟨rfl, same_text.1 (by simpa using go)⟩
  | [item] =>
    simp only [List.all_cons, List.all_nil, Bool.and_true, Bool.and_eq_true, same_text] at task about
    exact .inr ⟨item, rfl, same_text.1 (by simpa using go), task.1, written_of_stated task.2, about⟩
  | _ :: _ :: _ => simp at few

end OpenMath.Invariants
