import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

/-- One call of `settle` is a wait, or it acts: then the order expects the key of the need for the
repository of the need, and no earlier need of this repository acted. -/
private theorem settle_cases (observed : Json) (expected : List (String × String)) (used : List String)
    (need : Json) : ((settle observed expected used need).2 = false ∧
        ∃ kind detail, (settle observed expected used need).1 = waiting need kind detail) ∨
      ((settle observed expected used need).2 = true ∧
        expected.lookup (text (get need "repository")) = some (text (get need "key")) ∧
        text (get need "repository") ∉ used) := by
  simp only [settle]
  split
  · exact .inl ⟨rfl, _, _, rfl⟩
  · split
    all_goals
      split
      all_goals exact .inl ⟨rfl, _, _, rfl⟩
  · rename_i allowed
    rw [Recovery.authorized_iff] at allowed
    obtain ⟨nonempty, same, -, -, -, prior⟩ := allowed
    refine ⟨rfl, ?_, by simpa using prior⟩
    cases found : expected.lookup (text (get need "repository")) with
    | none => simp at nonempty
    | some value => rw [found] at same; simpa using same.symm

/-- A pair of `upsert` is a pair of the items or the pair that it is given. -/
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

theorem W5_032b : Goals.W5_032b := by
  intro needs observed expected pair member
  have each : ∀ (done rest : List Json) (state : List (String × Json) × List String),
      (∀ old ∈ state.1, ∃ need ∈ done, ∃ used,
        old = (text (get need "key"), (settle observed expected used need).1) ∧
          ((∃ kind detail, old.2 = waiting need kind detail) ∨
            (expected.lookup (text (get need "repository")) = some old.1 ∧
              text (get need "repository") ∉ used))) →
      ∀ pair ∈ (rest.foldl (fun (state : List (String × Json) × List String) need =>
        let (decision, acted) := settle observed expected state.2 need
        (upsert state.1 (text (get need "key")) decision,
          if acted then state.2 ++ [text (get need "repository")] else state.2)) state).1,
        ∃ need ∈ done ++ rest, ∃ used,
          pair = (text (get need "key"), (settle observed expected used need).1) ∧
            ((∃ kind detail, pair.2 = waiting need kind detail) ∨
              (expected.lookup (text (get need "repository")) = some pair.1 ∧
                text (get need "repository") ∉ used)) := by
    intro done rest
    induction rest with
    | nil => intro state before pair inside; simpa using before pair inside
    | cons need rest step =>
      intro state before
      have grown : ∀ old ∈ ((fun (state : List (String × Json) × List String) need =>
          let (decision, acted) := settle observed expected state.2 need
          (upsert state.1 (text (get need "key")) decision,
            if acted then state.2 ++ [text (get need "repository")] else state.2)) state need).1,
          ∃ need ∈ done ++ [need], ∃ used,
            old = (text (get need "key"), (settle observed expected used need).1) ∧
              ((∃ kind detail, old.2 = waiting need kind detail) ∨
                (expected.lookup (text (get need "repository")) = some old.1 ∧
                  text (get need "repository") ∉ used)) := by
        intro old inside
        rcases upsert_member inside with kept | fresh
        · obtain ⟨earlier, among, used, same, property⟩ := before _ kept
          exact ⟨earlier, List.mem_append_left _ among, used, same, property⟩
        · rcases settle_cases observed expected state.2 need with waited | acted
          · obtain ⟨_, kind, detail, waited⟩ := waited
            refine ⟨need, List.mem_singleton _, state.2, fresh, .inl ⟨kind, detail, ?_⟩⟩
            rw [fresh]
            exact waited
          · obtain ⟨_, expected_key, unused⟩ := acted
            refine ⟨need, List.mem_singleton _, state.2, fresh, .inr ⟨?_, unused⟩⟩
            rw [fresh]
            exact expected_key
      intro pair inside
      obtain ⟨other, among, used, same, property⟩ := step _ grown pair inside
      exact ⟨other, List.mem_append_right _ among, used, same, property⟩
  exact each [] needs ([], []) (by simp) pair member

end OpenMath.Invariants
