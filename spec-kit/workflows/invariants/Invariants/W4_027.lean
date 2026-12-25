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

theorem W4_027 : Goals.W4_027 := by
  intro limit stage decision next items subject ok item member
  simp only [received, step, refusal_append] at ok
  have each := accepted ok.1.1.1.2 (List.mem_cons_of_mem _ (List.mem_singleton.2 rfl))
  exact written_of_stated (List.all_eq_true.1 each item member)

end OpenMath.Invariants
