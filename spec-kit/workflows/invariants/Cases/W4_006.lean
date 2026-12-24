import Research

/-!
W4-006: a contract that is accepted has an integration for each review round that the review loop admits. The loop runs a
further round while the round is below `review` and a repair is left.
-/

open OpenMath.Research

/-- The rounds that the loop runs when each round asks for a repair. -/
private def rounds (review repair : Nat) : Nat :=
  (List.range (review + repair + 1)).foldl
    (fun done _ => if done == 0 || (done < review && done ≤ repair) then done + 1 else done) 0

#guard (List.range 9).all fun campaign => (List.range 8).all fun review => (List.range 8).all fun repair =>
  !roundsCovered campaign (review + 1) (repair + 1) || rounds (review + 1) (repair + 1) ≤ campaign
#guard roundsCovered 8 4 4
#guard !roundsCovered 1 2 1
