import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private theorem settle_waits {observed : Json} {expected : List (String × String)} {used : List String}
    {need : Json} (held : Goals.busy observed (text (get need "repository"))) :
    ∃ kind detail, settle observed expected used need = (waiting need kind detail, false) := by
  have stopped : (truthy (get (get (get observed "repositories") (text (get need "repository"))) "busy")
      || (rows (get (get (get observed "repositories") (text (get need "repository"))) "chats")).any
        fun chat => get chat "state" != .str "idle") = true := by
    simpa [Goals.busy, other_text] using held
  simp only [settle, stopped]
  split
  · exact ⟨_, _, rfl⟩
  · split
    · split
      · exact ⟨_, _, rfl⟩
      · exact ⟨_, _, rfl⟩
    · rename_i refused
      simp [Recovery.authorized_iff] at refused

private theorem upsert_member {items : List (String × Json)} {key : String} {value : Json}
    {pair : String × Json} (member : pair ∈ upsert items key value) : pair ∈ items ∨ pair = (key, value) := by
  unfold upsert at member
  split at member
  · simp only [List.mem_map] at member
    obtain ⟨old, inside, same⟩ := member
    split at same
    · exact .inr same.symm
    · exact .inl (same ▸ inside)
  · simp only [List.mem_append, List.mem_singleton] at member
    exact member

theorem W5_031 : Goals.W5_031 := by
  intro needs observed expected pair member
  have each : ∀ (rest : List Json) (state : List (String × Json) × List String),
      pair ∈ (rest.foldl (fun (state : List (String × Json) × List String) need =>
        let (decision, acted) := settle observed expected state.2 need
        (upsert state.1 (text (get need "key")) decision,
          if acted then state.2 ++ [text (get need "repository")] else state.2)) state).1 →
      pair ∈ state.1 ∨ ∃ need ∈ rest, ∃ used, pair = (text (get need "key"), (settle observed expected used need).1) := by
    intro rest
    induction rest with
    | nil => intro state inside; exact .inl inside
    | cons need rest step =>
      intro state inside
      rcases step _ inside with old | ⟨other, among, used, same⟩
      · rcases upsert_member old with before | same
        · exact .inl before
        · exact .inr ⟨need, by simp, state.2, same⟩
      · exact .inr ⟨other, by simp [among], used, same⟩
  rcases each needs ([], []) member with none | ⟨need, among, used, same⟩
  · cases none
  · exact ⟨need, among, used, same, settle_waits⟩

end OpenMath.Invariants
