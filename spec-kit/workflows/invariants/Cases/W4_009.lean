import Research

/-!
W4-009: a stage that may not read the candidate proof gets no file with the content of that proof, whatever the kind
that its commissioner states. A manuscript that is the proof stays readable for the stages that read manuscripts.
-/

open Lean OpenMath.Research

private def fingerprints : Json :=
  Json.mkObj [("statement", "a"), ("proof", "b"), ("manuscript", "c"), ("dependencies", "d")]

private def written : Json := Json.mkObj [("statement", "a"), ("proof", "b"), ("manuscript", "b")]

#guard withheld ["target", "statement", "background"] fingerprints "b" == some "proof"
#guard withheld ["target", "statement", "background"] fingerprints "c" == some "manuscript"
#guard withheld ["target", "statement", "background"] fingerprints "a" == none
#guard withheld ["target", "statement", "background"] fingerprints "d" == none
#guard withheld ["target", "statement", "candidate_proof"] fingerprints "b" == none
#guard withheld ["target", "statement", "manuscript"] written "b" == none
