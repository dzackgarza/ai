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
    · split
      · exact .inl ⟨rfl, _, _, rfl⟩
      · split
        · exact .inl ⟨rfl, _, _, rfl⟩
        · exact .inl ⟨rfl, _, _, rfl⟩
    · rename_i allowed
      have granted : Recovery.authorized ((expected.lookup (text (get need "repository"))).getD "")
          (text (get need "key")) (truthy (get (get (get observed "repositories") (text (get need "repository"))) "busy")
            || (rows (get (get (get observed "repositories") (text (get need "repository"))) "chats")).any
              fun chat => get chat "state" != .str "idle")
          (((rows (get (get (get observed "repositories") (text (get need "repository"))) "chats")).any
              fun chat => truthy (get chat "queued")) && !truthy (get need "reconciliation"))
          (truthy (get observed "limited") && get need "kind" != .str "work")
          (used.contains (text (get need "repository"))) = true := by
        simpa using allowed
      rw [Recovery.authorized_iff] at granted
      obtain ⟨nonempty, same, -, -, -, prior⟩ := granted
      have expected_key : expected.lookup (text (get need "repository")) = some (text (get need "key")) := by
        cases found : expected.lookup (text (get need "repository")) with
        | none => rw [found] at nonempty; simp at nonempty
        | some value => rw [found] at same; simpa using same.symm
      have unused : text (get need "repository") ∉ used := by simpa using prior
      split
      · exact .inr ⟨rfl, expected_key, unused⟩
      · split
        · exact .inr ⟨rfl, expected_key, unused⟩
        · split
          · split
            · exact .inr ⟨rfl, expected_key, unused⟩
            · split
              · split
                · exact .inr ⟨rfl, expected_key, unused⟩
                · exact .inr ⟨rfl, expected_key, unused⟩
              · split
                · exact .inr ⟨rfl, expected_key, unused⟩
                · exact .inr ⟨rfl, expected_key, unused⟩
          · split
            · exact .inr ⟨rfl, expected_key, unused⟩
            · split
              · exact .inr ⟨rfl, expected_key, unused⟩
              · split
                · exact .inr ⟨rfl, expected_key, unused⟩
                · exact .inr ⟨rfl, expected_key, unused⟩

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

/-- Each pair of the plan after the needs `rest` of the plan were assigned to the pairs `state`
is a pair of `state` or the decision of one need of `rest`, made when the repositories `used` had
acted. A pair of `state` keeps the need of `done` that made it. -/
private theorem each (observed : Json) (expected : List (String × String)) (rest : List Json) :
    ∀ (done : List Json) (state : List (String × Json) × List String),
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
  induction rest with
  | nil => intro done state before pair inside; simpa using before pair inside
  | cons need rest step =>
    intro done state before pair inside
    have grown : ∀ old ∈ ((fun (state : List (String × Json) × List String) need =>
        let (decision, acted) := settle observed expected state.2 need
        (upsert state.1 (text (get need "key")) decision,
          if acted then state.2 ++ [text (get need "repository")] else state.2)) state need).1,
        ∃ other ∈ done ++ [need], ∃ used,
          old = (text (get other "key"), (settle observed expected used other).1) ∧
            ((∃ kind detail, old.2 = waiting other kind detail) ∨
              (expected.lookup (text (get other "repository")) = some old.1 ∧
                text (get other "repository") ∉ used)) := by
      intro old inside
      rcases upsert_member inside with kept | fresh
      · obtain ⟨earlier, among, used, same, property⟩ := before old kept
        exact ⟨earlier, List.mem_append_left _ among, used, same, property⟩
      · rcases settle_cases observed expected state.2 need with waited | acted
        · obtain ⟨_, kind, detail, waited⟩ := waited
          refine ⟨need, by simp, state.2, fresh, .inl ⟨kind, detail, ?_⟩⟩
          rw [fresh]
          exact waited
        · obtain ⟨_, expected_key, unused⟩ := acted
          refine ⟨need, by simp, state.2, fresh, .inr ⟨?_, unused⟩⟩
          rw [fresh]
          exact expected_key
    obtain ⟨other, among, used, same, property⟩ := step (done ++ [need]) _ grown pair inside
    rcases List.mem_append.1 among with before' | among
    · rcases List.mem_append.1 before' with before' | before'
      · exact ⟨other, List.mem_append.2 (.inl before'), used, same, property⟩
      · rcases List.mem_singleton.1 before' with rfl
        exact ⟨_, List.mem_append.2 (.inr (by simp)), used, same, property⟩
    · exact ⟨other, List.mem_append.2 (.inr (List.mem_cons.2 (.inr among))), used, same, property⟩

theorem W5_032b : Goals.W5_032b := by
  intro needs observed expected pair member
  exact each observed expected needs [] ([], []) (by simp) pair member

end OpenMath.Invariants
