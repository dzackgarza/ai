import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Facts

namespace OpenMath.Invariants

theorem W5_092 : Goals.W5_092 := by
  have every : ∀ (batches : List (String × List (String × Json))) (held given : List (String × Json)),
      Orchestrator.gathered held batches = .ok given ↔
        given = held ++ batches.flatMap Prod.snd ∧
          (∀ batch ∈ batches, ∀ key ∈ held.map Prod.fst, key ∉ batch.2.map Prod.fst) ∧
            batches.Pairwise fun one other => ∀ key ∈ one.2.map Prod.fst, key ∉ other.2.map Prod.fst := by
    intro batches
    induction batches with
    | nil => intro held given; simp [Orchestrator.gathered, eq_comm]
    | cons batch rest step =>
      intro held given
      unfold Orchestrator.gathered
      dsimp only
      split
      · next free =>
        have apart : ∀ key ∈ held.map Prod.fst, key ∉ batch.2.map Prod.fst := by
          intro key first second
          rw [List.isEmpty_iff, List.filter_eq_nil_iff] at free
          obtain ⟨pair, member, rfl⟩ := List.mem_map.1 first
          exact free _ second (List.any_eq_true.2 ⟨pair, member, by simp⟩)
        rw [step]
        simp only [List.flatMap_cons, List.append_assoc, List.map_append, List.mem_append, List.mem_cons, List.pairwise_cons]
        constructor
        · rintro ⟨shape, each, pairs⟩
          exact ⟨shape, fun other member key first => member.elim (fun same => same ▸ apart key first)
            fun member => each other member key (.inl first), fun other member key first => each other member key (.inr first), pairs⟩
        · rintro ⟨shape, each, own, pairs⟩
          exact ⟨shape, fun other member key first => first.elim (each other (.inr member) key) (own other member key), pairs⟩
      · next repeated =>
        constructor
        · intro h; cases h
        · rintro ⟨_, each, _⟩
          exfalso; apply repeated
          rw [List.isEmpty_iff, List.filter_eq_nil_iff]
          intro key second any
          obtain ⟨pair, member, same⟩ := List.any_eq_true.1 any
          exact each batch List.mem_cons_self key (List.mem_map.2 ⟨pair, member, by simpa using same⟩) second
  intro batches given
  rw [every]
  simp

end OpenMath.Invariants
