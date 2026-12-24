import Reap

/-!
W6-087a: the clock refuses an output of `date` that is not a time in milliseconds.
-/

open OpenMath.Reap

#guard (stamp "1766600000123\n").toOption == some 1766600000123
#guard ["", "\n", "1766600000%3N", "17666000003N\n", "date: illegal option"].all fun output =>
  (stamp output).toOption.isNone
