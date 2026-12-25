import Facts
import Goals

namespace OpenMath.Invariants

open UnitLife Goals

theorem W1_194 : Goals.W1_194 := by
  refine ⟨fun act s refusal refused => ?_, advice_passes⟩
  have allowed := refusal_names_permitted refused
  unfold permitted at allowed
  split at allowed
  · rename_i step decided
    exact ⟨step, decided⟩
  · simp at allowed

end OpenMath.Invariants
