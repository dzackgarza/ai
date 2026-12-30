import Report

def replaceFit (source label body : String) : IO String := do
  let start := "-- BEGIN fitted " ++ label ++ "\n"
  let stop := "-- END fitted " ++ label
  let [before, rest] := source.splitOn start | throw (IO.userError "Missing unique fit start")
  let [_, after] := rest.splitOn stop | throw (IO.userError "Missing unique fit end")
  return before ++ start ++ body ++ stop ++ after

/-- Replace all fitted coefficients together. Prediction reads no ledger. -/
def syncModel (work rates allowances : String) (write : Bool) : IO Unit := do
  let file := "../formal/TaskEstimation.lean"
  let source ← IO.FS.readFile file
  let updated ← replaceFit source "workflow parameters" work
  let updated ← replaceFit updated "model rates" rates
  let updated ← replaceFit updated "critical allowances" allowances
  if source == updated then return
  unless write do throw (IO.userError "Stale parameters. Run lake run calibrate --fit")
  let tmp := file ++ ".fit.tmp"
  IO.FS.writeFile tmp updated
  IO.FS.rename tmp file
  IO.println "Updated fitted parameters in TaskEstimation.lean. Rebuild the policy to deploy."

def main (args : List String) : IO Unit := do
  unless args == [] || args == ["--fit"] do
    throw (IO.userError "Usage: lake run calibrate [--fit]")
  let tasks ← Report.readLedger "evidence.json"
  let work ← Report.readLedger "workflow_evidence.json"
  let visible ← Report.readLedger "visible_usage.json"
  let turns ← Report.readLedger "rates.json"
  let assignments ← Report.readLedger "long_tasks.json"
  let write := args == ["--fit"]
  let (lines, body) ← IO.ofExcept (Report.report tasks work visible write)
  let (diagnostics, rates) ← IO.ofExcept (Report.rateReport turns)
  let (validation, allowances) ← IO.ofExcept (Report.longReport assignments write)
  syncModel body rates allowances write
  validation.forM IO.println
  diagnostics.forM IO.println
  lines.forM IO.println
