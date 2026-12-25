import Facts
import Goals

namespace OpenMath.Invariants

open UnitLife Goals

private def passes (s : UnitLife.State) : Bool :=
  match UnitLife.decide .land s with
  | .ok step => s.gate != .past && landable s && step.next.gate == .past && step.next.held == none
      && (step.writes.contains .commit == (workable s && s.prepared == .ready))
  | .error _ => s.gate == .past || !landable s

theorem W1_192 : Goals.W1_192 := by
  intro s
  have found := everywhere (holds := passes) (by decide +kernel) s
  unfold passes at found
  cases decided : UnitLife.decide .land s with
  | ok made =>
    simp only [decided, Bool.and_eq_true, bne_iff_ne, beq_iff_eq] at found
    obtain ⟨⟨⟨⟨gate, land⟩, past⟩, free⟩, commits⟩ := found
    refine ⟨⟨fun _ => ⟨gate, land⟩, fun _ => ⟨made, rfl⟩⟩, ?_⟩
    intro step same
    injection same with same
    subst same
    refine ⟨?_, past, free⟩
    rw [← List.contains_iff_mem, commits]
    simp
  | error _ =>
    refine ⟨⟨fun ⟨_, impossible⟩ => by simp at impossible, fun ⟨gate, land⟩ => ?_⟩, fun _ impossible => by simp at impossible⟩
    simp [decided, gate, land] at found

end OpenMath.Invariants
