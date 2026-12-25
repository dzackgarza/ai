import Facts
import Goals

namespace OpenMath.Invariants

open UnitLife Goals

private theorem exactly {act : UnitLife.Act} {allowed : UnitLife.State → Prop} [DecidablePred allowed] {taken : UnitLife.State → UnitLife.Step}
    (checked : states.all (fun s => match UnitLife.decide act s with
      | .ok step => Decidable.decide (allowed s) && step == taken s
      | .error _ => !Decidable.decide (allowed s)) = true) (s : UnitLife.State) (step : UnitLife.Step) :
    UnitLife.decide act s = .ok step ↔ allowed s ∧ step = taken s := by
  have found := everywhere checked s
  cases decided : UnitLife.decide act s with
  | ok made =>
    simp only [decided, Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at found
    constructor
    · intro same
      injection same with same
      exact ⟨found.1, same ▸ found.2⟩
    · rintro ⟨_, same⟩
      rw [same, found.2]
  | error _ =>
    simp only [decided, Bool.not_eq_true', decide_eq_false_iff_not] at found
    exact ⟨fun impossible => by simp at impossible, fun given => absurd given.1 found⟩

theorem W1_190 : Goals.W1_190 := exactly (by decide +kernel)

end OpenMath.Invariants
