import Proof

/-!
W3-057: the file that checks a reduction reads each child as one hypothesis, and it does not compile when a child is
the proposition itself or `False`.
-/

open OpenMath.Proof

#guard reductionSource "Fix.Sol" "Fix.reduce" "Fix.P" ["Fix.C1", "A → B"] == "import Fix.Sol

theorem SpeckitReductionCheck.reduction : (Fix.C1) → (A → B) → (Fix.P) :=
  @Fix.reduce

example : True := by
  fail_if_success (have : (Fix.C1) → (Fix.P) := fun h => h)
  fail_if_success (have : (Fix.C1) → False := fun h => h)
  trivial

example : True := by
  fail_if_success (have : (A → B) → (Fix.P) := fun h => h)
  fail_if_success (have : (A → B) → False := fun h => h)
  trivial

#print axioms SpeckitReductionCheck.reduction
"
