import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private def keeps (lane decision : Json) : Prop := ∃ held : Std.TreeMap.Raw String Json compare, held.WF ∧ decision = .obj held ∧
  Wire.get decision "key" = .str (text (Wire.get lane "key")) ∧ Wire.get decision "repository" = Wire.get lane "repository"

private theorem step {lane decision : Json} (kept : keeps lane decision) (new : List (String × Json))
    (key : new.reverse.lookup "key" = none) (repository : new.reverse.lookup "repository" = none) :
    keeps lane (merge decision new) := by
  obtain ⟨held, whole, rfl, first, second⟩ := kept
  obtain ⟨after, sound, same, read⟩ := Facts.merged new held whole
  rw [same]
  exact ⟨after, sound, rfl, (read _).trans (by rw [key]; exact first), (read _).trans (by rw [repository]; exact second)⟩

private theorem base (lane a b c d e f g : Json) : keeps lane (Json.mkObj [("key", .str (text (Wire.get lane "key"))),
    ("repository", Wire.get lane "repository"), ("checkout", a), ("run_id", b), ("state", c), ("updated", d),
    ("work_unit", e), ("holder", f), ("step", g)]) :=
  ⟨_, .ofList, rfl, Facts.get_mkObj (by simp) (by simp), Facts.get_mkObj (by simp) (by simp)⟩

private theorem reconciled {lane decision : Json} (kept : keeps lane decision) (reason : String) :
    keeps lane (reconciliation decision reason) := step kept _ rfl rfl

theorem R_016 : Goals.R_016 := by
  intro lane answers repository cycle free
  suffices main : keeps lane (laneNeed lane answers repository cycle free) by
    obtain ⟨_, _, _, both⟩ := main; exact both
  unfold laneNeed; dsimp only
  have kept := base lane (Wire.get lane "checkout") (Wire.get lane "run_id") (Wire.get lane "state") (Wire.get lane "updated")
    (Wire.get lane "work_unit") (Wire.get lane "holder") (Wire.get lane "step")
  generalize Json.mkObj [("key", _), ("repository", _), ("checkout", _), ("run_id", _), ("state", _), ("updated", _),
    ("work_unit", _), ("holder", _), ("step", _)] = need at kept ⊢
  repeat' split
  all_goals first
    | exact step kept _ rfl rfl
    | exact reconciled kept _
    | exact step (step kept _ rfl rfl) _ rfl rfl

end OpenMath.Invariants
