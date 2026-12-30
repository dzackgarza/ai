import Observe
open Lean OpenMath
def exercise (args : List String) (directory : System.FilePath) : IO Unit := do
  let db := (← IO.getEnv "SPECKIT_DB").getD ""
  unless db.startsWith "sqlite:///" do throw (IO.userError "Use a disposable SQLite database")
  let path := args.headD ""
  let raw ← IO.FS.readFile path
  let plan ← IO.ofExcept (Plan.parseText raw)
  let repo := "test/structured"
  IO.Process.setCurrentDir directory
  let feature := "specs/" ++ plan.feature
  IO.FS.createDirAll feature
  IO.FS.writeFile (feature ++ "/plan.json") raw
  let git := fun (options : Array String) => IO.Process.run {cmd := "git", args := options}
  discard <| git #["init", "-q"]
  discard <| git #["config", "core.hooksPath", "/dev/null"]
  discard <| git #["config", "user.name", "Test"]
  discard <| git #["config", "user.email", "test@example.invalid"]
  discard <| git #["config", "commit.gpgsign", "false"]
  discard <| git #["remote", "add", "origin", "git@github.com:test/structured.git"]
  discard <| git #["add", "specs"]
  discard <| git #["commit", "-qm", "Define work"]
  let base := (← git #["rev-parse", "HEAD"]).trimAscii.toString
  discard <| IO.Process.run {cmd := "speckit", args := #["load", feature ++ "/plan.json", "--repo", repo, "--sha", base]}
  let some u := plan.units.head? | throw (IO.userError "no unit")
  let some tid := u.task_ids.head? | throw (IO.userError "no task")
  let units ← IO.ofExcept (Stage.units raw)
  let milestones ← IO.ofExcept (Stage.milestones raw)
  unless milestones.length == plan.milestones.length do throw (IO.userError "milestones")
  unless units.length == plan.units.length do throw (IO.userError "membership")
  let accept ← IO.ofExcept (Observe.acceptanceOf raw tid)
  let some task := plan.tasks.find? (·.id == tid) | throw (IO.userError "task")
  unless accept == task.acceptance do throw (IO.userError "acceptance")
  let some ready ← Plan.queryReadyUnits repo plan.feature | throw (IO.userError "store")
  unless ready.contains u.task_ids do throw (IO.userError "missing ready unit")
  let binding := Json.mkObj [("unit", .str u.id), ("tasks", toJson u.task_ids), ("paths", toJson u.paths),
    ("feature", .str feature), ("base_sha", .str base)]
  let some rid ← Plan.bindUnitInStore repo plan.feature u.id "speckit-flow:fixture" (some binding)
    | throw (IO.userError "bind")
  let active ← Plan.queryActiveRuns repo
  let some lease := active.head? | throw (IO.userError "missing lease")
  let stored ← IO.ofExcept (lease.getObjVal? "binding")
  unless Stage.unbound stored == Stage.unbound binding && (stored.getObjValAs? String "workflow_run_id").toOption == some rid do
    throw (IO.userError "binding recovery")
  unless active.any (fun row => (row.getObjValAs? String "run_id").toOption == some rid) do
    throw (IO.userError "active run missing")
  if (← Plan.bindUnitInStore repo plan.feature u.id "other").isSome then throw (IO.userError "duplicate lease")
  let trailers := "Implement\n\nSpec-Kit-Step: git-commit-execute\nSpec-Kit-Feature: " ++ feature ++
    "\nSpec-Kit-Tasks: " ++ ",".intercalate u.task_ids
  discard <| git #["commit", "--allow-empty", "-qm", trailers]
  let revision := (← git #["rev-parse", "HEAD"]).trimAscii.toString
  Plan.completeRunInStore rid revision
  let some pending ← Plan.openTaskIds repo plan.feature raw | throw (IO.userError "states")
  if pending.contains tid then throw (IO.userError "completion")
  Plan.syncVerdict repo "fixture" revision "test-reviewer" "aligned" "fixture:1" [revision]
  let status ← IO.Process.output { cmd := "speckit", args := #["status", "--repo", repo] }
  let result ← IO.ofExcept (Json.parse status.stdout)
  let features ← IO.ofExcept result.getArr?
  let verdicts ← IO.ofExcept (features[0]!.getObjValAs? (Array Json) "latest_verdicts")
  unless verdicts.size == 1 && (verdicts[0]!.getObjValAs? String "run_id").toOption == some rid &&
      (verdicts[0]!.getObjValAs? String "outcome").toOption == some "accepted" do
    throw (IO.userError "review projection")
  IO.println s!"passed {plan.feature}: {units.length} units, {tid} completed"

def main (args : List String) : IO Unit := do
  let root ← IO.currentDir
  IO.FS.withTempDir fun directory => do
    try exercise args directory
    finally IO.Process.setCurrentDir root
