import PlanCheckout
import Orchestrator

open Lean OpenMath.Wire
namespace OpenMath.NativeAcceptance

def recipe (feature : String) (tasks : List String) : Except String (List String) := do
  let task := ", ".intercalate tasks
  match feature with
  | "specs/000-feedback-loop" =>
    if tasks == ["T004"] then return ["_accept-000-t004"]
    if tasks == ["T011"] then return ["_accept-000-t011"]
    return []
  | "specs/050-role-workspaces-and-budgets" =>
    unless ["T008","T010","T003","T011","T012","T013","T014","T015","T016","T009","T007","T004",
        "T005","T006"].contains task do throw s!"No fixed acceptance for feature 050 unit {task}"
    return ["_accept-050", task]
  | "specs/002-task-bound-commits" =>
    unless ["T007","T008","T009","T005","T006"].contains task do
      throw s!"No fixed acceptance for feature 002 unit {task}"
    return ["_accept-002", task]
  | "specs/049-systemic-issue-investigation" =>
    unless ["T001","T002","T003","T004","T005","T006","T007","T008","T010"].contains task do
      throw s!"No fixed acceptance for feature 049 unit {task}"
    return ["_accept-049-" ++ task.toLower]
  | _ => return []

def trailer (fields : List String) (key : String) : Except String String := do
  let label := "spec-kit-" ++ key.toLower ++ ": "
  let values := fields.filterMap fun line =>
    if line.toLower.startsWith label then some (line.drop label.length).toString else none
  match values with
  | [] => return ""
  | [value] => return value
  | _ => throw s!"Duplicate Spec-Kit-{key} trailer"

def consistent (run step : String) (tasks : List String) (fields : List String) : Bool :=
  !tasks.isEmpty && (trailer fields "Tasks").toOption == some (", ".intercalate tasks) &&
    (trailer fields "Run").toOption == some run && (trailer fields "Step").toOption.any
      (fun name => (name.splitOn ":").getLast? == some step)

theorem bound_trailers {run step : String} {tasks fields : List String}
    (h : consistent run step tasks fields = true) :
    tasks ≠ [] ∧ (trailer fields "Tasks").toOption = some (", ".intercalate tasks) ∧
      (trailer fields "Run").toOption = some run := by
  simp [consistent] at h
  exact ⟨h.1.1.1, h.1.1.2, h.1.2⟩

def readMessage (path : System.FilePath) : IO (List String) := do
  unless path.isAbsolute && (← path.pathExists) do throw (IO.userError "Native execution has no valid commit message file")
  return (← Plan.git "." ["interpret-trailers","--parse",path.toString]).splitOn "\n"

def runRecipe (args : List String) : IO Unit := do
  if args.isEmpty then return
  let proc ← IO.Process.spawn { cmd := "just", args := args.toArray }
  if (← proc.wait) != 0 then throw (IO.userError s!"Acceptance failed for {" ".intercalate args}")

def gate : IO Unit := do
  let step := (← IO.getEnv "SPECKIT_GIT_STEP").getD ""
  if step != "git-commit-execute" then return
  let run := (← IO.getEnv "SPECKIT_GIT_RUN").getD ""
  unless !run.isEmpty && run.all ("abcdef0123456789-".toList.contains ·) do
    throw (IO.userError "Native execution has no valid run identity")
  let fields ← readMessage ((← IO.getEnv "SPECKIT_COMMIT_MESSAGE_FILE").getD "")
  let directory := System.FilePath.mk ".specify/workflows/runs" / run
  let path := directory / "binding.json"
  let label ← IO.ofExcept (trailer fields "Tasks")
  unless ← path.pathExists do
    unless label.isEmpty do throw (IO.userError "Missing native bound unit")
    if ← (directory / "state.json").pathExists then
      let state ← Orchestrator.load (directory / "state.json")
      if Plan.field (get state "inputs") "work_unit" == "dzackgarza/ai#128" then
        runRecipe ["_accept-shared-host-repair"]
    return
  let binding ← Orchestrator.load path
  let tasks ← IO.ofExcept (binding.getObjValAs? (List String) "tasks")
  if label.isEmpty then throw (IO.userError "Bound execution has no Spec-Kit-Tasks trailer")
  unless consistent run step tasks fields do throw (IO.userError "Commit trailers differ from bound unit, run or step")
  let feature ← IO.ofExcept (binding.getObjValAs? String "feature")
  let unit ← IO.ofExcept (binding.getObjValAs? String "unit")
  unless !feature.isEmpty && !unit.isEmpty && (← IO.ofExcept (trailer fields "Feature")) == feature &&
      (← IO.ofExcept (trailer fields "Unit")) == unit do
    throw (IO.userError "Commit feature or unit differs from the binding")
  let acceptance ← IO.ofExcept (trailer fields "Acceptance")
  match acceptance with
  | "shared-host-repair" => runRecipe ["_accept-shared-host-repair"]
  | "" => runRecipe (← IO.ofExcept (recipe feature tasks))
  | _ => throw (IO.userError s!"Unknown fixed acceptance {acceptance}")

def committed (root : Plan.Root) (branch name : String) (ids : List String)
    (separateRun : Option String) : IO Json := do
  let sha := Plan.strip (← Plan.git root ["rev-parse","--verify","--end-of-options",branch ++ "^{commit}"])
  unless Plan.isSha sha && !["",".",".."].contains name && !name.contains '/' && !ids.isEmpty &&
      ids.eraseDups == ids do throw (IO.userError "Expected a revision, a feature name and distinct task IDs")
  let plan ← Plan.document root sha name
  let (receipts, _) ← Plan.receipts root sha [plan]
  let mut work := []
  let mut results := #[]
  for id in ids do
    let some proof := receipts[(name,id)]? | throw (IO.userError s!"Missing execution receipt for {name}:{id} at {sha}")
    let commit := Plan.field proof "commit"
    if let some run := separateRun then
      let some u := plan.units.find? (·.task_ids.contains id) | throw (IO.userError s!"No unit for {id}")
      let tags ← Plan.git root ["show","-s","--format=%(trailers:key=Spec-Kit-Run,valueonly)%x00%(trailers:key=Spec-Kit-Tasks,valueonly)",commit]
      unless (tags.splitOn "\x00").map Plan.strip == [run,id] do throw (IO.userError s!"Wrong run or task at {commit}")
      let change ← Plan.git root ["diff-tree","--no-commit-id","--name-only","-r","-z",commit]
      let paths := (change.splitOn "\x00").filter fun path => !path.isEmpty &&
        path != "specs/" ++ name ++ "/tasks.md" && !("/" ++ path).contains "/records/timing/"
      if paths.isEmpty then throw (IO.userError s!"No delivered paths for {id}")
      for path in paths do
        unless u.paths.any (Plan.matchesPath path) do throw (IO.userError s!"Undeclared path {path} for {id}")
        if work.contains path then throw (IO.userError s!"Units share {path}")
        work := path :: work
    results := results.push (id, Json.str commit)
  return Json.mkObj results.toList

structure Finding where
  id : String
  owner : String
  subject : String
  deriving FromJson

structure Register where
  schema_version : String
  run : String
  review : Nat
  task : String
  recorded_by : String
  findings : List Finding
  deriving FromJson

def Register.covers (r : Register) (ids : List String) : Bool :=
  !ids.isEmpty && ids.eraseDups == ids && (r.findings.map (·.id)) == ids &&
    r.findings.all (fun f => !blank f.owner && !blank f.subject)

theorem recorded_owner {r : Register} {ids : List String} {id : String}
    (ok : r.covers ids = true) (member : id ∈ ids) :
    ∃ f ∈ r.findings, f.id = id ∧ blank f.owner = false := by
  simp [Register.covers] at ok
  rw [← ok.1.2, List.mem_map] at member
  obtain ⟨finding, listed, named⟩ := member
  exact ⟨finding, listed, named, (ok.2 finding listed).1⟩

def checkOwners (file run number : String) (ids : List String) : IO Unit := do
  let record : Register ← IO.ofExcept (fromJson? (← Orchestrator.load file))
  unless record.schema_version == "speckit.findings.v1" && record.run == run &&
      some record.review == number.toNat? && Plan.isSha record.recorded_by && !blank record.task &&
      record.covers ids do throw (IO.userError s!"Missing findings or owners in {file}")
  let owner ← Plan.git "." ["show","-s","--format=%(trailers:key=Spec-Kit-Run,valueonly)",record.recorded_by]
  unless Plan.strip owner == run && (← Plan.gitOutput "." ["merge-base","--is-ancestor",record.recorded_by,"HEAD"]).exitCode == 0 do
    throw (IO.userError s!"The record for {run} does not name a commit of that run in this history")
  IO.println (toJson (record.findings.map (·.id))).compress

def main (args : List String) : IO UInt32 := Orchestrator.guarded do
  match args with
  | [] => gate
  | "owners" :: file :: run :: number :: ids => checkOwners file run number ids
  | "committed" :: root :: branch :: name :: ids =>
    IO.println (← committed root branch name ids none).compress
  | "separate" :: root :: branch :: name :: run :: ids =>
    IO.println (← committed root branch name ids (some run)).compress
  | _ => throw (IO.userError "Use flow acceptance [committed ROOT REF FEATURE ID... | separate ROOT REF FEATURE RUN ID... | owners FILE RUN REVIEW ID...]")

end OpenMath.NativeAcceptance
