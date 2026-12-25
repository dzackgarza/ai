import Facts
import Goals

open Lean OpenMath.Wire

namespace OpenMath.Invariants

private theorem require_bind {α : Type} {ok : Bool} {detail : String} {next : Unit → Except String α} {out : α}
    (done : (Cycle.require ok detail >>= next) = .ok out) : ok = true ∧ next () = .ok out := by
  cases ok
  · simp [Cycle.require, bind, Except.bind, throw, throwThe, MonadExceptOf.throw] at done
  · exact ⟨rfl, done⟩

private theorem step_bind {α β : Type} {first : Except String β} {next : β → Except String α} {out : α}
    (done : (first >>= next) = .ok out) : ∃ value, first = .ok value ∧ next value = .ok out := by
  cases first with
  | error e => simp [bind, Except.bind] at done
  | ok value => exact ⟨value, rfl, done⟩

private theorem same_iff {a b : List String} (same : Cycle.sameSet a b = true) : ∀ key, key ∈ a ↔ key ∈ b := by
  simp only [Cycle.sameSet, Bool.and_eq_true, List.all_eq_true, List.contains_iff_mem] at same
  exact fun key => ⟨same.1 key, same.2 key⟩

theorem W5_015a : Goals.W5_015a := by
  intro input accepted ok
  unfold Cycle.collect at ok
  dsimp only at ok
  obtain ⟨_, ok⟩ := require_bind ok
  obtain ⟨_, _, ok⟩ := step_bind ok
  obtain ⟨_, ok⟩ := require_bind ok
  obtain ⟨_, ok⟩ := require_bind ok
  obtain ⟨_, ok⟩ := require_bind ok
  obtain ⟨distinct, ok⟩ := require_bind ok
  obtain ⟨commands, ok⟩ := require_bind ok
  obtain ⟨work, ok⟩ := require_bind ok
  rw [decide_eq_true_eq, List.map_map] at distinct
  rw [List.map_map] at commands
  exact ⟨distinct, same_iff commands, same_iff work⟩

end OpenMath.Invariants
