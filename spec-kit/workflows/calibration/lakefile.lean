import Lake
open Lake DSL

package calibration

require workflows from "../formal"
require mathlib from git "https://github.com/leanprover-community/mathlib4" @
  "cfd751b20c7bd676c1aa42e1f85f87833050a350"

@[default_target]
lean_lib Calibration where
  roots := #[`Calibration, `Report]
  leanOptions := #[⟨`warningAsError, true⟩]

/-- Refit the frozen workflow cohort, optionally writing the policy parameters. -/
script calibrate args do
  let build ← IO.Process.spawn { cmd := "lake", args := #["--quiet", "build"] }
  let code ← build.wait
  if code != 0 then return code
  let run ← IO.Process.spawn {
    cmd := "lake"
    args := #["env", "lean", "--run", "Main.lean"] ++ args.toArray }
  run.wait
