import Facts
import Goals

open Lean OpenMath.Wire

namespace OpenMath.Invariants

private theorem stalled_iff (before after : List Monitor.Lane) :
    Monitor.stalled before after = true ↔ ∀ lane, lane ∈ before ↔ lane ∈ after := by
  simp only [Monitor.stalled, Bool.and_eq_true, List.all_eq_true, List.contains_iff_mem]
  constructor
  · intro h lane
    exact ⟨h.2 lane, h.1 lane⟩
  · intro h
    exact ⟨fun lane inside => (h lane).2 inside, fun lane inside => (h lane).1 inside⟩

private theorem progressed_iff (account : Json) :
    Cycle.progressed false account = false ↔
      ∀ row ∈ entries account, Cycle.moves row.2 = false := by
  simp [Cycle.progressed, List.any_eq_false]

theorem W5_020 : Goals.W5_020 := by
  intro cycle before after account
  constructor
  · unfold Monitor.cycleStall
    rw [← stalled_iff before after, ← progressed_iff account]
    split
    · rename_i h
      have parts : Monitor.stalled before after = true ∧ Cycle.progressed false account = false := by
        simpa using h
      simp [parts.1, parts.2]
    · rename_i h
      have notparts : ¬ (Monitor.stalled before after = true ∧
          Cycle.progressed false account = false) := by
        intro hp
        exact h (by simp [hp.1, hp.2])
      simp [notparts]
  · intro found member
    unfold Monitor.cycleStall at member
    split at member
    · rename_i h
      rw [List.mem_singleton] at member
      subst found
      have distinct : ([("property", "stalled_cycle"), ("project", "dzackgarza/openmath-status"),
          ("checkout", "."), ("run", .str cycle), ("workflow", "openmath-orchestrator"),
          ("state", "stalled"), ("unit", .str cycle),
          ("step", "cycle-action-evidence")] : List (String × Json)).map Prod.fst |>.Nodup := by
        show (["property", "project", "checkout", "run", "workflow", "state", "unit",
          "step"] : List String).Nodup
        decide
      exact ⟨Facts.get_mkObj distinct (by simp), Facts.get_mkObj distinct (by simp)⟩
    · simp at member

end OpenMath.Invariants
