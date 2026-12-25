import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Facts

namespace OpenMath.Invariants

theorem W5_063 : Goals.W5_063 := by
  intro snapshot allocations
  constructor
  · intro wrong
    unfold Driver.actionable
    have : ((entries snapshot).isEmpty || !Driver.isObject allocations
      || (entries snapshot).map (·.1) != (entries allocations).map (·.1)) = true := by
      rcases wrong with none | other
      · simp [none]
      · simp [other]
    rw [ite_eq_left this]; rfl
  · intro verdict accepted entry member shown
    unfold Driver.actionable at accepted
    split at accepted
    · cases accepted
    · obtain ⟨verdicts, judged, accepted⟩ := bound accepted
      cases accepted
      simp only [List.any_eq_true, id]
      refine ⟨true, ?_, rfl⟩
      rw [(mapped judged).2]
      refine ⟨entry, member, ?_⟩
      cases done : Driver.judged snapshot entry with
      | error why =>
        exact absurd done (mapped judged |> fun _ => by
          have := evaluated judged member
          obtain ⟨value, ok⟩ := this
          rw [ok]; exact fun h => by cases h)
      | ok value =>
        congr
        unfold Driver.judged at done
        dsimp only [bind, Except.bind] at done
        split at done
        · cases done
        · split at done
          · next lanes there =>
            split at done
            · cases done
            · cases done
              rcases shown with none | held
              · have : lanes = .null := by
                  rw [← none]
                  show lanes = ((Wire.get snapshot entry.1).getObjVal? "lanes").toOption.getD .null
                  rw [there]; rfl
                rw [this]; exact Driver.unobserved_outstanding _
              · exact Driver.held_outstanding held
          · cases done

end OpenMath.Invariants
