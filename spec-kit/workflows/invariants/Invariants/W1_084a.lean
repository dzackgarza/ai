import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

/-- In a ranked order, a node that is not complete and has an unfinished prerequisite
has such a node before it: descending along the edges reaches a node whose prerequisites
are all complete. -/

private theorem ready_of_ranked {order nodes : List String} {edges : List (String × String)}
    {complete : String → Bool} (ranked : Tasks.ranked order edges = true) :
    ∀ n node, complete node = false → (node ∈ nodes ∨ ∃ edge ∈ edges, edge.1 = node) →
      order.idxOf node = n →
      ∃ task, complete task = false ∧ (task ∈ nodes ∨ ∃ edge ∈ edges, edge.1 = task) ∧
        ∀ edge ∈ edges, edge.2 = task → complete edge.1 = true := by
  have each : ∀ edge ∈ edges, order.idxOf edge.1 < order.idxOf edge.2 := by
    simpa [Tasks.ranked] using ranked
  intro n
  induction n using Nat.strongRecOn with
  | ind n below =>
    intro node unfinished placed same
    by_cases ready : ∀ edge ∈ edges, edge.2 = node → complete edge.1 = true
    · exact ⟨node, unfinished, placed, ready⟩
    · obtain ⟨edge, outside⟩ := Classical.not_forall.mp ready
      have member : edge ∈ edges :=
        match Classical.em (edge ∈ edges) with
        | .inl inside => inside
        | .inr absent => False.elim (outside (fun inside => absurd inside absent))
      have aimed : edge.2 = node :=
        match Classical.em (edge.2 = node) with
        | .inl holds => holds
        | .inr other => False.elim (outside (fun _ => fun holds => absurd holds other))
      have blocked : complete edge.1 ≠ true := fun held => outside (fun _ => fun _ => held)
      have before : order.idxOf edge.1 < n := by
        have bound : order.idxOf edge.1 < order.idxOf edge.2 := each edge member
        rw [aimed, same] at bound
        exact bound
      have stopped : complete edge.1 = false := by
        cases held : complete edge.1 with
        | false => rfl
        | true => exact absurd held blocked
      exact below _ before _ stopped (.inr ⟨edge, member, rfl⟩) rfl

theorem W1_084a : Goals.W1_084a := by
  intro kind nodes edges complete sorted unfinished
  have ranked : Tasks.ranked (Tasks.arrange nodes edges) edges = true := by
    simp only [Tasks.sorted] at sorted
    split at sorted
    · rename_i holds
      exact holds
    · simp at sorted
  obtain ⟨node, among, incomplete⟩ := unfinished
  exact ready_of_ranked ranked _ node incomplete (.inl among) rfl

end OpenMath.Invariants
