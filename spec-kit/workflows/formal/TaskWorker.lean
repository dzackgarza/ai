import TaskTransport
import SpeckitBase

open Lean OpenMath.Wire OpenMath.ReviewClients

namespace OpenMath.Worker

def checked (argv : List String) (cwd : Path := ".") (env : List (String × String) := []) : IO String := do
  let cmd :: args := argv | fail "Missing worker command"
  let result ← IO.Process.output {
    cmd, args := args.toArray, cwd := some cwd,
    env := (env.map fun (k,v) => (k,some v)).toArray}
  if result.exitCode != 0 then fail s!"{cmd} failed with status {result.exitCode}"
  return result.stdout

def exposed (path : String) : Bool :=
  let hidden := [".specify",".git","request.jsonl","original-request.jsonl","request.md",
    "original-request.md","plan.json","spec.json","design.json","review.json","node_modules"]
  !path.isEmpty && (path.splitOn "/").all fun part => !hidden.contains part && !part.startsWith ".env"

theorem private_context {path : String} (ok : exposed path = true) (part : String)
    (inside : part ∈ path.splitOn "/") : part ≠ "request.jsonl" ∧ part ≠ "plan.json" ∧ part.startsWith ".env" = false := by
  simp only [exposed, Bool.and_eq_true, List.all_eq_true] at ok
  have h := ok.2 part inside
  simp at h
  grind

def snapshot (work : Path) (args : List String) : IO String := do
  let some parent := work.parent | fail "Missing scratch directory"
  checked (["git","--git-dir=" ++ (parent / "snapshot").toString,"--work-tree=" ++ work.toString] ++ args) work

def checkout (work : Path) (base : String) : IO String := do
  let some parent := work.parent | fail "Missing scratch directory"
  IO.FS.createDir work
  let paths := (← checked ["git","ls-tree","-rz","--name-only",base]).splitOn "\x00"
  let allowed := paths.filter exposed
  let env := [("GIT_INDEX_FILE",(parent / "source.index").toString)]
  discard <| checked ["git","read-tree",base] "." env
  if !allowed.isEmpty then
    let child ← IO.Process.spawn {
      cmd := "git", args := #["checkout-index","--prefix=" ++ work.toString ++ "/","--stdin","-z"],
      env := (env.map fun (k,v) => (k,some v)).toArray, stdin := .piped, stderr := .null }
    let (input,child) ← child.takeStdin
    input.putStr ("\x00".intercalate allowed ++ "\x00")
    input.flush
    if (← child.wait) != 0 then fail "Could not export committed files"
  discard <| checked ["git","init","-q","--bare",(parent / "snapshot").toString]
  discard <| snapshot work ["add","-f","--","."]
  return Plan.strip (← snapshot work ["write-tree"])

def identity (binding : Json) : IO String := do
  let terms := (entries (get binding "budget")).filter (fun (k,_) => !["paused","stopped"].contains k)
  Orchestrator.sha256 (binding.setObjVal! "budget" (Json.mkObj terms)).compress

def instructions (paths : List String) (task : Plan.TaskDef) : String :=
  "\n".intercalate [s!"Implement {task.id} in this workspace. Leave changes for native review.",
    (Json.mkObj [("paths",toJson paths),("task",Plan.taskJson {task with token_budget := none})]).compress]

theorem instructions_independent_of_budget (paths : List String) (task : Plan.TaskDef) (budget : Option Nat) :
    instructions paths {task with token_budget := budget} = instructions paths task := rfl

def assignment (binding : Json) : IO (Plan.UnitDef × List (Plan.TaskDef × Nat)) := do
  let base := str binding "base_sha"
  unless Plan.isSha base && base == (← Plan.rev ".") do fail "The bound checkout is no longer current"
  let ["specs",feature] := (str binding "feature").splitOn "/" | fail "Missing feature"
  if ["",".",".."].contains feature then fail "Invalid feature"
  let doc ← Plan.document "." base feature
  let some unit := doc.units.find? (·.id == str binding "unit") | fail "The unit is missing from the committed plan"
  let budget := get binding "budget"
  let limits := get budget "token_limits"
  unless !unit.paths.isEmpty && unit.paths == Plan.texts binding "paths" &&
      get binding "tasks" == toJson unit.task_ids && get budget "hours" == unit.budget_hours.json &&
      (entries limits).length == unit.task_ids.length do fail "The worker binding differs from the committed unit"
  let tasks ← unit.task_ids.mapM fun id => do
    let some row := doc.tasks.find? (·.id == id) | fail "Missing bound task"
    let some tokens := row.token_budget | fail "Missing task budget"
    unless tokens > 0 && get limits id == toJson tokens do fail "Changed token limit"
    return (row,tokens)
  return (unit,tasks)

def dispatch (host : Host) (work : Path) (ledger : Ledger) (brief : String) (untilMs : Nat) : IO (Option Json) := do
  let mut tried := []
  let mut exhausted := []
  for _ in Reviewers.routes do
    if (← IO.monoMsNow) ≥ untilMs || !(← ledger.current.get).available ledger.limit then return none
    let .ok options ← (capacity host [] tried exhausted).run | return none
    let some route := (rows (get options "eligible")).head? | return none
    if (← IO.monoMsNow) ≥ untilMs then return none
    tried := str route "model" :: tried
    ledger.refusal.set none
    let success ← IO.FS.withTempDir fun place => do
      let candidate := place / "work"
      discard <| checked ["cp","-a","--",work.toString,candidate.toString]
      let result ← (attempt host candidate ledger route brief untilMs).toBaseIO
      let latest : Meter ← if ← ledger.path.pathExists then IO.ofExcept (fromJson? (← Orchestrator.load ledger.path))
        else ledger.current.get
      ledger.current.set latest
      unless result.toOption == some true && latest.available ledger.limit &&
          (← ledger.refusal.get).isNone && (← IO.monoMsNow) < untilMs do return false
      IO.FS.rename work (place / "previous")
      IO.FS.rename candidate work
      return true
    if success then return some (Json.mkObj [("client",get route "client"),("model",get route "model")])
    if (← ledger.refusal.get) == some 429 then exhausted := str route "pool" :: exhausted
  return none

def task (host : Host) (work ledgerDir : Path) (feature : String) (row : Plan.TaskDef)
    (limit : Nat) (paths : List String) (untilMs : Nat) : IO (Option Json) := do
  let key ← Orchestrator.sha256 ("[" ++ (toJson feature).compress ++ ", " ++ (toJson row.id).compress ++ "]")
  let lock ← IO.FS.Handle.mk (ledgerDir / (key ++ ".lock")) .append
  unless ← lock.tryLock do fail "Task is held"
  try
    let ledger ← Ledger.open (ledgerDir / (key ++ ".json")) limit
    dispatch host work ledger (instructions paths row) untilMs
  finally lock.unlock

def execute (run report : Path) (binding : Json) : IO Json := do
  let host : Host := { home := ← ReviewClients.home, library := (← Speckit.definitions) / "clerk" }
  let (unit,tasks) ← assignment binding
  let h := unit.budget_hours
  let untilMs := (← IO.monoMsNow) + h.mantissa * 3600000 / 10 ^ h.exponent
  let ledgerDir := System.FilePath.mk (Plan.strip (← checked ["git","rev-parse","--git-common-dir"])) / "task-workers"
  IO.FS.createDirAll ledgerDir
  let base := str binding "base_sha"
  IO.FS.withTempDir fun root => do
    let work := root / "work"
    let baseline ← checkout work base
    let mut workers := []
    for (row,limit) in tasks do
      let result ← (task host work ledgerDir (str binding "feature") row limit unit.paths untilMs).toBaseIO
      let .ok (some worker) := result | return Json.mkObj [("state",.str "incomplete"),
          ("task",.str row.id),("outstanding",.str (instructions unit.paths row))]
      workers := (row.id,worker) :: workers
    discard <| snapshot work ["add","-f","--","."]
    let patterns := unit.paths.map Stage.globbed
    let patch := report.withExtension "patch"
    discard <| snapshot work (["diff","--cached","--binary","--no-renames","--output=" ++ patch.toString,
      baseline,"--"] ++ patterns)
    let current ← Orchestrator.load (run / "binding.json")
    unless (← identity binding) == (← identity current) && (← Plan.rev ".") == base &&
        (← checked (["git","status","--porcelain","--untracked-files=all","--"] ++ patterns)).isEmpty do
      fail "The bound checkout changed during the session"
    if (← patch.metadata).byteSize != 0 then
      discard <| checked ["git","apply","--check","--",patch.toString]
      discard <| checked ["git","apply","--",patch.toString]
    return Json.mkObj [("state",.str "finished"),("workers",Json.mkObj workers)]

def checkName (name : String) : IO Unit := do
  unless !name.isEmpty && name.all (fun c => c.isAlphanum || c == '-' || c == '_') do fail "Invalid worker run"

def paths (run : String) : IO (Path × Path × Json) := do
  checkName run
  let dir ← Proof.runDirectory run
  let binding ← Orchestrator.load (dir / "binding.json")
  let report := dir / ("worker-" ++ (← identity binding) ++ ".json")
  return (dir,report,binding)

def serveRun (run key : String) : IO UInt32 := do
  let (dir,report,binding) ← paths run
  unless report.fileName == some key do fail "The worker binding changed before launch"
  let lock ← IO.FS.Handle.mk (report.withExtension "lock") .append
  unless ← lock.tryLock do
    IO.println "running"
    return 0
  try
    if ← report.pathExists then
      IO.println (str (← Orchestrator.load report) "state")
      return 0
    let state ← Orchestrator.load (dir / "state.json")
    unless str state "workflow_id" == "owner-sdd" && str state "status" == "paused" &&
        ((str state "current_step_id").splitOn ":").contains "execute" do fail "No worker at this gate"
    IO.println "running"
    (← IO.getStdout).flush
    let result ← (execute dir report binding).toBaseIO
    let receipt := match result with
      | .ok done => done
      | .error _ => Json.mkObj [("state",.str "incomplete"),("reason",.str "The worker could not complete the bound unit"),
          ("tasks",get binding "tasks")]
    Driver.record report receipt
    return 0
  finally lock.unlock

def session (run action : String) : IO String := do
  let (_,report,_) ← paths run
  if ← report.pathExists then return str (← Orchestrator.load report) "state"
  let lock ← IO.FS.Handle.mk (report.withExtension "lock") .append
  unless ← lock.tryLock do return "running"
  lock.unlock
  if action != "start" then return "inactive"
  let child ← IO.Process.spawn {
    cmd := (← IO.appPath).toString, args := #["worker", run,report.fileName.getD ""],
    stdin := .null, stderr := .null, stdout := .piped, setsid := true }
  let state := Plan.strip (← child.stdout.getLine)
  unless ["running","finished","incomplete"].contains state do fail "Worker failed to start"
  return state

end OpenMath.Worker
