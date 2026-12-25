import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private theorem kept (fields new : List (String × Json)) (kind : new.reverse.lookup "kind" = some (.str "work") ∨
    new.reverse.lookup "kind" = some (.str "send")) : Wire.get (merge (Json.mkObj fields) new) "kind" ≠ .str "start" := by
  rw [Facts.get_merge]
  rcases kind with kind | kind <;> rw [kind] <;> simp

theorem R_017 : Goals.R_017 := by
  intro name repository answers run order need made start
  refine ⟨quote (run / "openmath-lanes.json").toString, quote name, quote (project name), ?_, Facts.argument _,
    Facts.argument _, Facts.argument _⟩
  unfold repositoryNeed at made
  dsimp only at made
  generalize [("key", _), _, _, _, _, _, _, _] = fields at made
  repeat' split at made
  all_goals first
    | (cases made; done)
    | (simp only [Option.some.injEq] at made; subst made)
  all_goals first
    | exact absurd start (kept _ _ (.inl rfl))
    | exact absurd start (kept _ _ (.inr rfl))
    | (rw [Facts.get_merge]; simp only [toString, String.append_assoc]; rfl)

end OpenMath.Invariants
