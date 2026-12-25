import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Occurrence

namespace OpenMath.Invariants

private theorem kind_unknown (gap : String) :
    get (unknownOwner gap) "kind" = .str "preserve-unknown-owner" :=
  Facts.get_mkObj (by simp) (by simp)

theorem W6_074 : Goals.W6_074 := by
  constructor
  · intro seen unknown
    unfold persistedDecision
    dsimp only
    split
    · exact kind_unknown _
    · rename_i known
      split
      · exact kind_unknown _
      · rename_i kind
        split
        · exact kind_unknown _
        · rename_i holder
          simp only [Bool.or_eq_true, not_or] at known
          rcases unknown with lost | lost | lost | lost | ⟨name, own, other⟩
          · exact absurd (same_null.2 lost) known.1.1
          · exact absurd (same_null.2 lost) known.1.2
          · exact absurd (same_null.2 lost) known.2
          · exact absurd (other_text.2 lost) kind
          · exact absurd (own ▸ other_text.2 other) holder
  · intro seen unknown
    unfold initial
    dsimp only
    split
    · exact kind_unknown _
    · rename_i known
      simp only [Bool.or_eq_true, not_or] at known
      rcases unknown with lost | lost
      · exact absurd (same_null.2 lost) known.1
      · exact absurd (other_text.2 lost) known.2

end OpenMath.Invariants
