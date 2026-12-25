import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_013 : Goals.R_013 := by
  intro need
  constructor
  · unfold subject
    generalize identifiers = names
    induction names with
    | nil => rfl
    | cons name rest step =>
      cases found : (need.getObjVal? name).toOption <;>
        simp [has, found, step]
  · intro pair member
    simp only [subject, List.mem_filterMap] at member
    obtain ⟨field, _, found⟩ := member
    cases recorded : need.getObjVal? field <;> simp [recorded, Except.toOption] at found
    subst found
    simp [Wire.get, recorded, Except.toOption]

end OpenMath.Invariants
