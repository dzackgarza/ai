import Reap

/-!
W6-078 and W6-157: the check of an operation contract and the cleanup of sessions read an assigned path in the same way.
`*` stands for any text within one name, `**` for any number of names, and a directory contains what lies below it.
-/

open OpenMath OpenMath.Contract

#guard ["src/a*", "src/ab.lean", "src", "src/*.lean", "*/ab.lean", "**/ab.lean", "**", "src/**"].all
  (assigns · "src/ab.lean")
#guard ["src/b*", "src/a", "*.lean", "ab.lean", "src/ab.lean/x", "sr"].all fun pattern => !assigns pattern "src/ab.lean"
#guard Reap.assignedTo "src/ab.lean" ["docs", "src/a*"]
#guard !Reap.assignedTo "src/cd.lean" ["docs", "src/a*"]
#guard assigns "src/**/x.lean" "src/deep/er/x.lean"

-- The surface of the owner lies in the assigned path or contains it.
#guard ["src", "src/ab.lean", "src/ab/deep"].all (covers · "src/a*")
#guard !covers "docs" "src/a*"
#guard !covers "src/b" "src/a*"
