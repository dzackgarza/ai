import Research

/-!
W4-037: a campaign for a proof or a settled question closes only when a standing examination read the content of each
required deliverable. Here an examination read another file than the one that is delivered.
-/

open OpenMath.Research

#guard unexamined [("explanation", "a1"), ("proof", "b2")] ["b2", "c3"] == ["explanation"]
#guard unexamined [("explanation", "a1"), ("proof", "b2")] ["b2", "a1"] == []
#guard unexamined [("explanation", "a1")] [] == ["explanation"]
