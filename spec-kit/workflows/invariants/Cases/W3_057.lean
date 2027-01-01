import Proof

namespace OpenMath.Proof

/-- W3-057. Every child contributes a parenthesized hypothesis and two
identity exclusions, regardless of the terms on either side of it. -/
theorem reduction_child (module reduction proposition child : String) (before after : List String) :
    ∃ pre post : String,
      reductionSource module reduction proposition (before ++ child :: after) =
        s!"import Lean\nimport {module}\n\ntheorem SpeckitReductionCheck.reduction : " ++
        " → ".intercalate (((before ++ child :: after) ++ [proposition]).map fun part => s!"({part})") ++
        s!" :=\n  @{reduction}\n\n" ++ pre ++
        s!"example : True := by\n  fail_if_success (have : ({child}) → ({proposition}) := fun h => h)\n" ++
        s!"  fail_if_success (have : ({child}) → False := fun h => h)\n  trivial\n\n" ++ post := by
  unfold reductionSource
  simp only [List.map_append, List.map_cons, String.join_append, String.join_cons, String.append_assoc]
  exact ⟨_, _, rfl⟩

end OpenMath.Proof
