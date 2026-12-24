import Lanes
import Reap
import Manifest

open Lean

namespace OpenMath.Driver

open Wire Orchestrator

def title : String := "OpenMath cycle"

def productionClient : String := "/home/dzack/.opencode/bin/opencode"

def productionCheckout : String := "/home/dzack/gitclones/openmath-status"

def productionSource : String := "/home/dzack/ai"

def productionState : String := "/home/dzack/.local/state/openmath-orchestrator/preflight"

def productionMeter : String := "openmath-status"

def githubApi : String := "https://api.github.com"

def cycleWorkflow : String := "openmath-orchestrator"

def commentLimit : Nat := 60000

def firstWindow : Int := 3 * 3600

def freshness : Int := 300000

def tracked : List String := ["scripts", "spec-kit/workflows", ":(exclude)scripts/tests"]

def states : List String := ["ready", "not_ready", "held", "tree_error", "no_index"]

def prompt : String :=
  "Run the next OpenMath orchestration cycle from current repository state. " ++
  "Work and run CLI commands from /home/dzack/gitclones/openmath-status. " ++
  "Read /home/dzack/gitclones/openmath-status/AGENTS.md plus " ++
  "/home/dzack/gitclones/openmath-status/docs/orchestration/cycle-prompt.md in full before acting."

def declared (configuration : String) : List String :=
  (configuration.splitOn "\n").filterMap fun line =>
    if !line.startsWith "openmath_host" then none else
    let rest := strip (String.ofList (line.toList.drop 13))
    if !rest.startsWith ":=" then none else
    match (strip (String.ofList (rest.toList.drop 2))).toList with
    | '"' :: more =>
      match more.reverse with
      | '"' :: inner =>
        if inner.isEmpty || inner.contains '"' then none else some (String.ofList inner.reverse)
      | _ => none
    | _ => none

def allowed (node configuration groups : String) : Bool :=
  node != "" && declared configuration == [node] &&
    (groups.splitOn "\n").any fun row => row.endsWith "/openmath-cycle.service"

theorem allowed_declared {node configuration groups : String}
    (ok : allowed node configuration groups = true) : declared configuration = [node] := by
  simp only [allowed, Bool.and_eq_true, beq_iff_eq] at ok
  exact ok.1.2

def squeezed (value : String) : String :=
  let step := fun (state : List String × String) (c : Char) =>
    if space c then (if state.2.isEmpty then state else (state.2 :: state.1, "")) else (state.1, state.2.push c)
  let (done, last) := value.toList.foldl step ([], "")
  " ".intercalate (if last.isEmpty then done else last :: done).reverse

def flat (value : String) : String := (squeezed value).replace "|" "\\|"

def clip (value : String) (limit : Nat := 400) : String :=
  let shown := flat value
  if shown.length ≤ limit then shown else String.ofList (shown.toList.take (limit - 1)) ++ "…"

def clipTail (value : String) (limit : Nat := 1500) : String :=
  let shown := flat value
  if shown.length ≤ limit then shown
  else "…" ++ String.ofList (shown.toList.drop (shown.length - (limit - 1)))

def said : Json → String
  | .str s => s
  | .null => "None"
  | .bool true => "True"
  | .bool false => "False"
  | value => dumps value

def field (record : Json) (key : String) (absent : String := "") : String :=
  match (record.getObjVal? key).toOption with
  | some value => said value
  | none => absent

def first (record : Json) (keys : List String) : String :=
  (((keys.map (get record)).find? truthy).map said).getD ""

def isObject : Json → Bool
  | .obj _ => true
  | _ => false

def unobserved : Json → Bool
  | .null => true
  | _ => false

def put (pairs : List (String × String)) (key value : String) : List (String × String) :=
  pairs.filter (·.1 != key) ++ [(key, value)]

def rule (columns : Nat) : String :=
  "| " ++ " | ".intercalate (List.replicate columns (String.ofList (List.replicate 3 '-'))) ++ " |"

def holders (allocation : Json) : String :=
  ", ".intercalate ((rows (get allocation "held_by")).map fun entry =>
    if isObject entry && truthy (get entry "run_id") then said (get entry "run_id") else said entry)

def allocationTable (allocations : Json) : List String :=
  if (entries allocations).isEmpty then ["No allocations were recorded."] else
  ["| repository | state | held by | reason |", rule 4] ++
    (entries allocations).map fun (repository, entry) =>
      let state := clip (field entry "state")
      let reason := clip (first entry ["reason", "feature"])
      s!"| {repository} | {state} | {clip (holders entry)} | {reason} |"

def detail (need : Json) : String :=
  let wait := get need "wait"
  if isObject wait then field wait "kind" ++ ": " ++ field wait "evidence"
  else first need ["work", "line", "command"]

def lanesValid : Json → Bool
  | .null => true
  | .obj fields => fields.toList.all fun (_, value) =>
    match value with
    | .arr _ => true
    | _ => false
  | _ => false

def outstanding (allocation lanes : Json) : Bool :=
  get allocation "state" != .str "not_ready" || truthy (get allocation "held_by")
    || truthy (get allocation "issue") || truthy (get allocation "head") || truthy (get allocation "repair")
    || unobserved lanes || (entries lanes).any fun (_, value) => truthy value

theorem unobserved_outstanding (allocation : Json) : outstanding allocation .null = true := by
  simp [outstanding, unobserved]

theorem held_outstanding {allocation lanes : Json} (held : truthy (get allocation "held_by") = true) :
    outstanding allocation lanes = true := by
  simp [outstanding, held]

def judged (snapshot : Json) (entry : String × Json) : Except String Bool := do
  if !isObject entry.2 || !states.contains (text (get entry.2 "state")) then
    throw s!"invalid allocation for {entry.1}"
  let some lanes := ((get snapshot entry.1).getObjVal? "lanes").toOption
    | throw s!"missing lane observation for {entry.1}"
  if !lanesValid lanes then throw s!"invalid lane observation for {entry.1}"
  return outstanding entry.2 lanes

def actionable (snapshot allocations : Json) : Except String Bool := do
  if (entries snapshot).isEmpty || !isObject allocations
      || (entries snapshot).map (·.1) != (entries allocations).map (·.1) then
    throw "incomplete fleet snapshot or allocation coverage"
  return ((← (entries allocations).mapM (judged snapshot))).any id

structure Quota where
  identifier : Json
  used : Json
  reset : Json
  resets : Option Int

def spent : Json → Bool
  | .num n => decide (n.mantissa ≥ 100 * (10 : Int) ^ n.exponent)
  | _ => false

def named : Json → Bool
  | .str name => !blank name
  | _ => false

def measure : Json → Bool
  | .num n => decide (n.mantissa ≥ 0)
  | _ => false

def quotaChecks (now : Int) (seen : List Json) (row : Quota) : List (Bool × String) :=
  [(!seen.contains row.identifier, "ambiguous provider meter row"),
   (named row.identifier && measure row.used, "invalid provider quota"),
   (!spent row.used || (truthy row.reset && row.resets.any fun moment => decide (moment > now)),
    "provider depleted with no future reset")]

def meterChecks (team : Json) (captured : Option Int) (quotas : List Quota) (now : Int) : List (Bool × String) :=
  ((captured.any fun moment => decide (0 ≤ now - moment ∧ now - moment < freshness)) && named team
      && !quotas.isEmpty, "missing or stale provider measurement") ::
    quotas.zipIdx.flatMap fun (row, index) => quotaChecks now ((quotas.take index).map (·.identifier)) row

def meterResult (team : Json) (captured : Option Int) (quotas : List Quota) (now : Int) : Except String String := do
  refuse (meterChecks team captured quotas now)
  return "; ".intercalate ((quotas.filter fun row => spent row.used).map fun row =>
    s!"the {said row.identifier} allowance is used up; the meter gives its reset as {said row.reset}")

theorem measured_fresh {team : Json} {captured : Option Int} {quotas : List Quota} {now : Int} {message : String}
    (ok : meterResult team captured quotas now = .ok message) :
    ∃ moment, captured = some moment ∧ 0 ≤ now - moment ∧ now - moment < freshness := by
  unfold meterResult at ok
  cases checked : refuse (meterChecks team captured quotas now) with
  | error reason => simp [checked, bind, Except.bind] at ok
  | ok done =>
    have head := accepted (refuse_ok checked) (List.mem_cons_self ..)
    simp only [Bool.and_eq_true, Option.any_eq_true, decide_eq_true_eq] at head
    obtain ⟨⟨⟨moment, same, low, high⟩, _⟩, _⟩ := head
    exact ⟨moment, same, low, high⟩

def number : Json → Option Float
  | .num n => some n.toFloat
  | _ => none

def quiet (times : Json) : Bool :=
  match number (get times "idle") with
  | some idle => decide (((number (get times "busy")).getD 0) ≤ idle)
  | none => false

def sessionCheck (known : List String) (entry : String × Json) : Bool × String :=
  (known.contains entry.1 && quiet (get entry.2 "time"), s!"cycle session {entry.1} still active after interrupt")

def automationCheck (known : List String) (item : Json) : Bool × String :=
  (!known.contains (text (get item "sessionID")) || get item "status" == .str "done",
   s!"cycle automation {said (get item "id")} still active after delete")

def drained (sessions : List (String × Json)) (automations : List Json) (known : List String) :
    Except String Unit :=
  refuse (sessions.map (sessionCheck known) ++ automations.map (automationCheck known))

theorem drained_known {sessions : List (String × Json)} {automations : List Json} {known : List String}
    (ok : drained sessions automations known = .ok ()) {entry : String × Json} (member : entry ∈ sessions) :
    known.contains entry.1 = true ∧ quiet (get entry.2 "time") = true := by
  have checked := accepted (refuse_ok ok)
    (List.mem_append_left _ (List.mem_map_of_mem (f := sessionCheck known) member))
  simpa [sessionCheck] using checked

def lossy (bytes : ByteArray) : String :=
  match String.fromUTF8? bytes with
  | some value => value
  | none => String.ofList (bytes.toList.map fun byte => Char.ofNat byte.toNat)

def readText (path : System.FilePath) : IO String := do
  match ← (IO.FS.readBinFile path).toBaseIO with
  | .ok bytes => return lossy bytes
  | .error _ => return ""

def readJson (path : System.FilePath) : IO Json := do
  match Json.parse (← readText path) with
  | .ok value => return value
  | .error _ => return .null

def pairs (path : System.FilePath) (key : String) : IO (List (String × Json)) := do
  let filter := "(if $key == \"\" then . else .[$key]? end) | if type == \"object\" then to_entries else [] end"
  let out ← IO.Process.output { cmd := "jq", args := #["-c", "--arg", "key", key, filter, path.toString] }
  if out.exitCode != 0 then return []
  match Json.parse out.stdout with
  | .ok found => return (rows found).map fun row => (text (get row "key"), get row "value")
  | .error _ => return []

def second : String := "+%Y-%m-%dT%H:%M:%S+00:00"

def precise : String := "+%Y-%m-%dT%H:%M:%S.%6N+00:00"

def moment (format : String) (arguments : Array String := #[]) : IO String := do
  let out ← IO.Process.output { cmd := "date", args := #["-u"] ++ arguments ++ #[format] }
  return strip out.stdout

def epoch (value : String) : IO (Option Int) := do
  let out ← IO.Process.output { cmd := "date", args := #["-u", "-d", value, "+%s%3N"] }
  return if out.exitCode == 0 then (strip out.stdout).toInt? else none

def runSection (directory : System.FilePath) (state : Json) : IO (List String) := do
  let file := directory / "state.json"
  let updated ← moment second #["-r", file.toString]
  let steps ← pairs file "step_results"
  let name := field state "run_id" (directory.fileName.getD "")
  let status := field state "status" "unknown"
  let mut lines := [s!"### Cycle run `{name}`: {status}", "", s!"Last change {updated}."]
  if !steps.isEmpty then
    let shown := steps.map fun (step, result) =>
      let outcome := if isObject result then field result "status" "?" else "?"
      s!"`{step}` {outcome}"
    lines := lines ++ ["Steps: " ++ ", ".intercalate shown ++ "."]
  let current := get state "current_step_id"
  if field state "status" != "completed" && truthy current then
    let output := get (((steps.find? (·.1 == said current)).map (·.2)).getD .null) "output"
    let found := first output ["stderr", "error"]
    let tail := clip (String.ofList (found.toList.drop (found.length - 1500))) 1500
    lines := lines ++ [s!"Stopped at `{said current}`" ++ (if found.isEmpty then "." else ": " ++ tail)]
  lines := lines ++ ["", "Allocations:", ""] ++ allocationTable (← readJson (directory / "allocations.json"))
  let plan := directory / "plan.json"
  let decisions ← pairs plan "decisions"
  let lanes := (rows (get (← readJson (directory / "facts.json")) "lanes")).filter isObject
  lines := lines ++ ["", "Decisions:", ""] ++
    (if decisions.isEmpty then ["No decisions were recorded."] else
      ["| lane | repository | run | work unit | step | lane state | decision | detail |",
       rule 8] ++ decisions.map fun (key, need) =>
        let lane := (lanes.find? fun lane => said (get lane "key") == key).getD .null
        let cells := [clip key 120, clip (field need "repository"), clip (first need ["run_id"]),
          clip (first lane ["work_unit"]) 160, clip (first lane ["step"]) 120, clip (field need "state"),
          clip (field need "kind"), clip (detail need)]
        "| " ++ " | ".intercalate cells ++ " |")
  let work ← pairs (directory / "work.json") ""
  if !work.isEmpty then
    lines := lines ++ ["", "Work results:", ""] ++ work.map fun (key, result) =>
      s!"- `{clip key 120}`: {clip (said result)}"
  let commands := rows (get (← readJson plan) "commands")
  if !commands.isEmpty then
    lines := lines ++ ["", "Command results:", ""]
    for row in commands do
      let key := if isObject row then field row "id" else said row
      let stem := (directory / "receipts" / ((key.replace "/" "_").replace ":" "_" ++ ".json")).toString
      let code := strip (← readText (stem ++ ".exit"))
      if code.isEmpty then
        lines := lines ++ [s!"- `{clip key 120}`: no exit status recorded"]
      else
        let error := strip (← readText (stem ++ ".err"))
        let output := strip (← readText (stem ++ ".out"))
        let shown := if code != "0" && !error.isEmpty then error else output
        lines := lines ++ [s!"- `{clip key 120}`: exit {code}" ++
          (if shown.isEmpty then "" else ": " ++ clipTail shown 600)]
  let returns ← pairs (directory / "returns.json") ""
  if !returns.isEmpty then
    lines := lines ++ ["", "Recovery actions:", ""] ++ returns.map fun (key, row) =>
      if !isObject row then s!"- `{clip key 120}`: {clip (said row)}" else
      let wait := get row "wait"
      let shown := if isObject wait then
          "waits (" ++ field wait "kind" "None" ++ "): " ++ clip (field wait "evidence" "None") 400
        else "sends: " ++ clip (field row "action" "None") 800
      s!"- `{clip key 120}`: cause {clip (field row "cause" "None")}; {shown}"
  let receipts ← pairs (directory / "receipts.json") ""
  if !receipts.isEmpty then
    lines := lines ++ ["", "Dispatch receipts:", ""] ++ receipts.map fun (key, receipt) =>
      let wait := get receipt "wait"
      let outcome := if isObject wait then
          "waits (" ++ field wait "kind" "None" ++
            (if truthy (get wait "operation") then ", at " ++ said (get wait "operation") else "") ++
            "): " ++ clipTail (field wait "evidence" "None") 1200
        else clip (field receipt "outcome" (said receipt))
      s!"- `{clip key 120}`: {outcome}"
  return lines

structure Changed where
  directory : System.FilePath
  state : Json
  mark : String
  modified : Int

def changedRuns (checkout : String) (published : List (String × String)) (fresh : Bool) (now : Int) :
    IO (List Changed × List (String × String)) := do
  let root : System.FilePath := checkout ++ "/.specify/workflows/runs"
  if !(← root.isDir) then return ([], published)
  let names := ((← root.readDir).toList.map (·.fileName)).mergeSort fun a b => !decide (b < a)
  let mut shown := published
  let mut changed : List Changed := []
  for name in names do
    let file := root / name / "state.json"
    if !(← file.pathExists) then continue
    let state ← readJson file
    if !isObject state || get state "workflow_id" != .str cycleWorkflow then continue
    let mark := said (get state "status") ++ "@" ++ said (get state "current_step_id")
    if (shown.find? (·.1 == name)).map (·.2) == some mark then continue
    let modified := (← file.metadata).modified.sec
    if fresh && now - modified > firstWindow then
      shown := put shown name mark
      continue
    changed := changed ++ [{ directory := root / name, state, mark, modified }]
  return (changed.mergeSort fun a b => decide (a.modified ≤ b.modified), shown)

structure Publication where
  repository : String
  issue : Nat
  api : String

structure Settings where
  checkout : String
  lanes : String
  allocator : String
  state : String
  source : String
  opencode : String
  meter : List String
  sessionLimit : Nat
  commandLimit : Nat
  publication : Publication
  restartAfter : Nat := 0
  client : String := "openmath-status"

def cleared : Array (String × Option String) :=
  #[("GIT_INDEX_FILE", none), ("SPECKIT_GIT_RUN", none), ("SPECKIT_GIT_STEP", none),
    ("SPECKIT_COMMIT_MESSAGE_FILE", none)]

structure Ended where
  code : UInt32
  out : String
  err : String

def bounded (argv : List String) (cwd : String) (milliseconds : Nat) (census : UInt32 → IO String) :
    IO (Except String Ended) := do
  let child ← IO.Process.spawn { cmd := argv.headD "", args := (argv.drop 1).toArray, cwd := some cwd, env := cleared, stdout := .piped, stderr := .piped, setsid := true }
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let err ← IO.asTask child.stderr.readToEnd Task.Priority.dedicated
  let stop := (← IO.monoMsNow) + milliseconds
  let mut code : Option UInt32 := none
  repeat
    code ← child.tryWait
    if code.isSome then break
    if (← IO.monoMsNow) ≥ stop then break
    IO.sleep 50
  match code with
  | some status =>
    let stdout ← IO.ofExcept out.get
    let stderr ← IO.ofExcept err.get
    return .ok { code := status, out := stdout, err := stderr }
  | none =>
    let waited ← census child.pid
    let group := s!"-{child.pid}"
    discard <| IO.Process.output { cmd := "kill", args := #["-KILL", "--", group] }
    discard <| child.wait
    return .error waited

def waitedOn (session : UInt32) : IO String := do
  let mut commands : List (Nat × String) := []
  let mut members : List Nat := []
  for entry in (← System.FilePath.readDir "/proc") do
    let some pid := entry.fileName.toNat? | continue
    let stat ← readText (entry.path / "stat")
    if stat.isEmpty then continue
    commands := (pid, clip ((← readText (entry.path / "cmdline")).replace "\x00" " ")) :: commands
    let fields := (squeezed ((stat.splitOn ")").getLastD "")).splitOn " "
    if fields[3]? == some (toString session) then members := pid :: members
  let command := fun (pid : Nat) => ((commands.find? (·.1 == pid)).map (·.2)).getD ""
  let mut holding : List (String × Nat) := []
  let mut waits : List String := []
  for line in (← readText "/proc/locks").splitOn "\n" do
    let fields := (squeezed line).splitOn " "
    if fields.length < 5 then continue
    if fields[1]? != some "->" then
      holding := (fields.headD "", ((fields[4]?).bind String.toNat?).getD 0) :: holding
    else if let some waiter := (fields[5]?).bind String.toNat? then
      if members.contains waiter then
        let holder := ((holding.find? (·.1 == fields.headD "")).map (·.2)).getD 0
        waits := waits ++
          [s!"pid {waiter} waits for a lock that pid {holder} holds (`{command holder}`)"]
  let running := (members.mergeSort fun a b => decide (a ≤ b)).map fun pid => s!"pid {pid} `{command pid}`"
  return "; ".intercalate (waits ++ ["still running: " ++ ", ".intercalate running])

def runCommand (argv : List String) (cwd : String) (seconds : Nat) : IO String := do
  let census := fun (session : UInt32) => do
    match ← (waitedOn session).toBaseIO with
    | .ok waited => pure waited
    | .error problem => pure s!"process census failed: {problem}"
  match ← bounded argv cwd (seconds * 1000) census with
  | .error waited =>
    let line := " ".intercalate argv
    throw (IO.userError s!"{line} timed out after {seconds} seconds; {waited}")
  | .ok done =>
    if done.code != 0 then
      throw (IO.userError s!"{argv.headD ""} failed with exit {done.code}: {strip done.err}")
    return done.out

def gitIn (source : String) (arguments : List String) : IO IO.Process.Output :=
  IO.Process.output { cmd := "timeout", args := (["120", "git", "-C", source] ++ arguments).toArray, env := cleared }

def parts (value : String) : List String := (value.splitOn "\x00").filter (· != "")

def deliveredCopies (source : String) : IO (Option (List String)) := do
  if (← gitIn source ["merge-base", "--is-ancestor", "HEAD", "@{upstream}"]).exitCode != 0 then return none
  let incoming := parts (← gitIn source ["diff", "--name-only", "-z", "HEAD", "@{upstream}"]).stdout
  if incoming.isEmpty then return some []
  let status ← gitIn source (["status", "--porcelain=v1", "-z", "--untracked-files=all", "--"] ++ incoming)
  let dirty := ((parts status.stdout).map fun entry => String.ofList (entry.toList.drop 3)).filter incoming.contains
  for name in dirty do
    let path : System.FilePath := source ++ "/" ++ name
    match ← path.symlinkMetadata.toBaseIO with
    | .ok data => if data.type != .file then return none
    | .error _ => return none
    let content := strip (← gitIn source ["hash-object", "--", name]).stdout
    let history ← gitIn source ["log", "--format=%H", "HEAD..@{upstream}", "--", name]
    let mut versions : List String := []
    for commit in ((squeezed history.stdout).splitOn " ").filter (· != "") do
      let object := commit ++ ":" ++ name
      versions := strip (← gitIn source ["rev-parse", "--verify", "-q", object]).stdout :: versions
    if !versions.contains content then return none
  return some dirty

def short (out : IO.Process.Output) : String := String.ofList ((strip out.stdout).toList.take 12)

def syncAi (source : String) : IO String := do
  let old := short (← gitIn source ["rev-parse", "HEAD"])
  let mut pull ← gitIn source ["pull", "-q", "--ff-only"]
  let mut aside : List String := []
  if pull.exitCode != 0 then
    let copies := (← deliveredCopies source).getD []
    if !copies.isEmpty then
      let kept ← gitIn source (["stash", "push", "-q", "--include-untracked", "-m",
        "openmath-cycle: delivered copies main already holds", "--"] ++ copies)
      if kept.exitCode == 0 then
        pull ← gitIn source ["merge", "-q", "--ff-only", "@{upstream}"]
        if pull.exitCode == 0 then
          discard <| gitIn source ["stash", "drop", "-q"]
          aside := copies
        else
          discard <| gitIn source ["stash", "pop", "-q"]
      else
        pull := kept
  let head := short (← gitIn source ["rev-parse", "HEAD"])
  let place := if head.isEmpty then "unknown" else head
  if pull.exitCode != 0 then
    let problem := squeezed (if pull.stderr.isEmpty then pull.stdout else pull.stderr)
    IO.eprintln s!"ai pull failed at {place}: {problem}"
    return s!"failed at {place}: {problem}"
  if old == head then return s!"current at {head}"
  let replaced := if aside.isEmpty then "" else " replacing delivered copies of " ++ ", ".intercalate aside
  return s!"updated {old}..{head}{replaced}"

def uncommittedSource (source : String) : IO (List String) := do
  let changed ← gitIn source (["diff", "--name-only", "-z", "HEAD", "--"] ++ tracked)
  if changed.exitCode != 0 then throw (IO.userError s!"source verification failed: {strip changed.stderr}")
  return parts changed.stdout

def measured (reading : Json) (now : Int) : IO String := do
  let stamp := text (get reading "captured_at")
  let captured ← if Lanes.zoned stamp then epoch stamp else pure none
  let mut quotas : List Quota := []
  for row in rows (get reading "rows") do
    let reset := get row "reset_at"
    let resets ← if truthy reset then epoch (said reset) else pure none
    quotas := quotas ++ [{ identifier := get row "identifier", used := get row "pct_used", reset, resets }]
  IO.ofExcept (meterResult (get reading "team") captured quotas now)

def record (path : System.FilePath) (data : Json) : IO Unit := do
  let temporary := path.withExtension "tmp"
  IO.FS.writeFile temporary data.compress
  discard <| IO.Process.output { cmd := "sync", args := #[temporary.toString] }
  IO.FS.rename temporary path
  if let some parent := path.parent then
    discard <| IO.Process.output { cmd := "sync", args := #[parent.toString] }

abbrev Event := IO.Ref (List (String × Json))

def note (event : Event) (fields : List (String × Json)) : IO Unit :=
  event.modify fun held => (held.filter fun pair => !(fields.any (·.1 == pair.1))) ++ fields

def written (event : Event) : IO Json := do return Json.mkObj (← event.get)

def checkpoint (state : String) (event : Event) (stage : String) : IO Unit := do
  note event [("stage", .str stage)]
  let held ← written event
  record (state ++ "/wakes/" ++ text (get held "attempt") ++ ".pending") held

def attempt {α : Type} (state operation : String) (work : Event → IO α) : IO α := do
  let history : System.FilePath := state ++ "/wakes"
  IO.FS.createDirAll history
  for entry in (← history.readDir) do
    if entry.path.extension != some "pending" then continue
    let prior ← readJson entry.path
    if !isObject prior then throw (IO.userError s!"Unreadable outstanding wake {entry.path}")
    if !Reap.has prior "ended" then
      record entry.path (prior.mergeObj (Json.mkObj [("outcome", .str "interrupted"), ("owner", .str "engineer"),
        ("failure", .str "no final result before next lock acquisition")]))
    IO.FS.rename entry.path (entry.path.withExtension "json")
  let stamp := (← moment ("+%s%N " ++ precise.drop 1)).splitOn " "
  let pid ← IO.Process.getPID
  let name := s!"{stamp.headD ""}-{pid}"
  let path := history / (name ++ ".pending")
  let machine := strip (← readText "/proc/sys/kernel/hostname")
  let uid := (strip (← IO.Process.output { cmd := "id", args := #["-u"] }).stdout).toNat?.getD 0
  let event ← IO.mkRef [("attempt", Json.str name), ("operation", .str operation),
    ("started", .str (stamp.getLastD "")), ("owner", .str "driver"), ("machine", .str machine),
    ("uid", toJson uid), ("outcome", .str "outstanding"), ("stage", .str operation)]
  record path (← written event)
  let close : IO Unit := do
    note event [("ended", .str (← moment precise))]
    record path (← written event)
    IO.FS.rename path (path.withExtension "json")
  match ← (work event).toBaseIO with
  | .ok result =>
    close
    return result
  | .error problem =>
    note event [("outcome", .str "failed"), ("owner", .str "engineer"),
      ("failure", .str (clipTail (toString problem)))]
    close
    throw problem

def capacity (paths : List String) : IO Json := do
  let mut found : List Json := []
  for path in paths do
    let room ← IO.Process.output { cmd := "stat", args := #["-f", "-c", "%S %a %d", path] }
    let device ← IO.Process.output { cmd := "stat", args := #["-c", "%d", path] }
    match ((strip room.stdout).splitOn " ").map String.toNat?, (strip device.stdout).toNat? with
    | [some size, some free, some nodes], some number =>
      found := found ++ [Json.mkObj [("path", .str path), ("device", toJson number),
        ("free_bytes", toJson (size * free)), ("free_inodes", toJson nodes)]]
    | _, _ => found := found ++ [Json.mkObj [("path", .str path), ("error", .str (strip (room.stderr ++ device.stderr)))]]
  return .arr found.toArray

def postComment (settings : Settings) (body : String) : IO String := do
  let home := (← IO.getEnv "HOME").getD "/"
  let token := strip (← runCommand ["gh", "auth", "token"] home 60)
  let payload := settings.state ++ "/comment.json"
  IO.FS.writeFile payload (Json.mkObj [("body", .str body)]).compress
  let place := settings.publication
  let target := s!"{place.api}/repos/{place.repository}/issues/{place.issue}/comments"
  let args := #["-sS", "-m", "60", "-K", "-", "-X", "POST", "-H", "Accept: application/vnd.github+json",
    "-H", "Content-Type: application/json", "-H", "X-GitHub-Api-Version: 2022-11-28", "-A", "openmath-cycle-reap",
    "--data-binary", "@" ++ payload, "-o", "-", "-w", "\n%{http_code}", target]
  let child ← IO.Process.spawn { cmd := "curl", args, stdin := .piped, stdout := .piped, stderr := .piped }
  let (input, child) ← child.takeStdin
  input.putStr ("header = \"Authorization: Bearer " ++ token ++ "\"\n")
  input.flush
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let problem ← child.stderr.readToEnd
  let code ← child.wait
  let reply ← IO.ofExcept out.get
  IO.FS.removeFile payload
  if code != 0 then throw (IO.userError s!"comment creation failed: {strip problem}")
  let lines := reply.splitOn "\n"
  if lines.getLastD "" != "201" then throw (IO.userError s!"comment creation answered {lines.getLastD ""}")
  match (Json.parse ("\n".intercalate lines.dropLast)).map fun made => get made "html_url" with
  | .ok (.str url) => return url
  | _ => throw (IO.userError "comment creation returned no html_url")

def publish (settings : Settings) (sync : String) (allocations : Json) (acting : Bool) (session : String)
    (onlyRuns : Bool := false) : IO String := do
  let file : System.FilePath := settings.state ++ "/published.json"
  let held ← readJson file
  let runs := (entries (get held "runs")).map fun (name, mark) => (name, said mark)
  let now := (← Reap.clock) / 1000
  let (changed, shown) ← changedRuns settings.checkout runs (!isObject held) now
  if onlyRuns && changed.isEmpty then return "unchanged"
  let listed := dumps (Json.mkObj ((entries allocations).map fun (name, entry) =>
    (name, .arr #[get entry "state", .str (holders entry)])))
  let measured := if acting then listed else dumps (.arr #[.str listed, .str session])
  let marks := fun (found : List (String × String)) => Json.mkObj (found.map fun (name, mark) => (name, .str mark))
  if !acting && changed.isEmpty && get held "allocations" == .str measured then
    IO.FS.writeFile file (Json.mkObj ((entries held).filter (·.1 != "runs") ++ [("runs", marks shown)])).pretty
    return "unchanged"
  let stamp ← moment second
  let mut lines := [s!"## Wake {stamp}", "", s!"ai checkout: {sync}.", s!"Session: {session}.", "",
    "Measured allocations:", ""] ++ allocationTable allocations ++ [""]
  if changed.isEmpty then
    lines := lines ++ ["No orchestrator run changed status since the last result."]
  for run in changed do
    lines := lines ++ (← runSection run.directory run.state) ++ [""]
  let whole := "\n".intercalate lines
  let body := if whole.length > commentLimit then
      String.ofList (whole.toList.take (commentLimit - 80)) ++ "\n\n(The result is cut here at the comment size limit.)"
    else whole
  match ← (postComment settings body).toBaseIO with
  | .error problem =>
    IO.eprintln s!"cycle result not published: {problem}"
    return s!"failed: {problem}"
  | .ok url =>
    let final := changed.foldl (fun found run => put found (run.directory.fileName.getD "") run.mark) shown
    IO.FS.writeFile file (Json.mkObj [("allocations", .str measured), ("runs", marks final), ("last", .str url)]).pretty
    return url

def apiRequest (settings : Settings) (deadline : Option Nat) (method path : String) : IO String := do
  let now ← IO.monoMsNow
  let remaining := match deadline with
    | none => settings.commandLimit * 1000
    | some stop => stop - now
  if remaining == 0 then throw (IO.userError "cycle session drain exceeded its deadline")
  match ← bounded [settings.opencode, "api", method, path] "." remaining (fun _ => pure "") with
  | .error _ => throw (IO.userError s!"{method} {path} timed out")
  | .ok done =>
    if done.code != 0 then
      throw (IO.userError s!"{method} {path} failed with exit {done.code}: {strip done.err}")
    return done.out

def api (settings : Settings) (deadline : Option Nat) (method path : String) : IO Json := do
  match Json.parse (← apiRequest settings deadline method path) with
  | .ok reply => return reply
  | .error _ => throw (IO.userError s!"{method} {path} returned malformed JSON")

partial def descend (settings : Settings) (deadline : Option Nat) (pending : List String)
    (lineage : List (String × Json)) : IO (List (String × Json)) := do
  match pending with
  | [] => return lineage
  | parent :: rest =>
    let children := rows (get (← api settings deadline "GET" ("/api/session?parentID=" ++ parent)) "data")
    let fresh := (children.map fun child => (text (get child "id"), child)).filter fun child =>
      !(lineage.any (·.1 == child.1))
    descend settings deadline (rest ++ fresh.map (·.1)) (lineage ++ fresh)

def census (settings : Settings) (deadline : Option Nat) (known : List String) : IO (List (String × Json)) := do
  let sessions := rows (get (← api settings deadline "GET" "/api/session") "data")
  let lineage := (sessions.filter fun session =>
    get session "title" == .str title || known.contains (text (get session "id"))
      || known.contains (text (get session "parentID"))).map fun session => (text (get session "id"), session)
  descend settings deadline (lineage.map (·.1)) lineage

def reap (settings : Settings) (deadline : Option Nat) (lineage : List (String × Json)) : IO Unit := do
  let members := lineage.map (·.1)
  for automation in rows (get (← api settings deadline "GET" "/api/experimental/automation") "data") do
    if get automation "status" != .str "done" && members.contains (text (get automation "sessionID")) then
      let id := text (get automation "id")
      discard <| apiRequest settings deadline "DELETE" ("/api/experimental/automation/" ++ id)
      IO.eprintln s!"deleted {id} {text (get automation "name")}"
  for id in members do
    discard <| api settings deadline "POST" ("/api/session/" ++ id ++ "/interrupt")
    IO.eprintln s!"interrupted {id}"

def drain (settings : Settings) : IO Unit := do
  let deadline := some ((← IO.monoMsNow) + settings.commandLimit * 1000)
  let file : System.FilePath := settings.state ++ "/draining.json"
  let previous := Reap.names (get (← readJson file) "sessions")
  let lineage ← census settings deadline previous
  let known := previous ++ (lineage.map (·.1)).filter fun id => !previous.contains id
  record file (Json.mkObj [("sessions", toJson (known.mergeSort fun a b => !decide (b < a)))])
  reap settings deadline lineage
  let fresh ← census settings deadline known
  let automations := rows (get (← api settings deadline "GET" "/api/experimental/automation") "data")
  IO.ofExcept (drained fresh automations known)
  IO.FS.removeFile file

def runSession (settings : Settings) (argv : List String) : IO Unit := do
  match ← bounded argv settings.checkout (settings.sessionLimit * 1000) (fun _ => pure "") with
  | .error _ =>
    let reason := s!"ran past the {settings.sessionLimit}-second turn limit"
    match ← (drain settings).toBaseIO with
    | .error problem => throw (IO.userError s!"{reason}, drain unconfirmed: {problem}")
    | .ok _ => throw (IO.userError s!"{reason} and was stopped")
  | .ok done =>
    if done.code != 0 then
      throw (IO.userError s!"{argv.headD ""} failed with exit {done.code}: {strip done.err}")

def resolved (path : String) : IO String := do
  match ← (IO.FS.realPath path).toBaseIO with
  | .ok found => return found.toString
  | .error _ => return path

def production (settings : Settings) (operation : String) : IO Bool := do
  let same := fun (a b : String) => do return (← resolved a) == (← resolved b)
  let session := (← same settings.state productionState) || (← same settings.opencode productionClient)
  if operation != "wake" then return session
  return session || (← same settings.source productionSource) || (← same settings.checkout productionCheckout)
    || settings.meter.headD "" == productionMeter || settings.publication.api == githubApi

def requireDriver : IO Unit := do
  let binary ← resolved (← IO.appPath).toString
  let expected ← resolved (productionSource ++ "/spec-kit/workflows/formal/.lake/build/bin/flow")
  let node := strip (← readText "/proc/sys/kernel/hostname")
  let configuration ← readText (productionSource ++ "/justfile")
  unless binary == expected && allowed node configuration (← readText "/proc/self/cgroup") do
    throw (IO.userError "OpenMath driver requires its installed production service")

def linkLost (problem : String) : Bool :=
  ["waiting_for_link", "link was lost"].any fun mark => (problem.splitOn mark).length > 1

def linkFile (settings : Settings) : System.FilePath := settings.state ++ "/link-lost.json"

def scratchFile (settings : Settings) : System.FilePath := settings.state ++ "/scratch.json"

/-- Records, at a measured wake, which projects' `.scratch` holds entries. `vm restart`
deletes every `.scratch`, and the files API cannot show whether a checkout there is clean
and pushed, so any entry, or a listing that fails, keeps the VM from being restarted. -/
def scratchRecord (settings : Settings) (allocations : Json) : IO Unit := do
  let mut held : List (String × Json) := []
  let mut unknown : List (String × Json) := []
  for (repository, _) in entries allocations do
    let argv := [settings.client, "files", "list", repository, ".scratch", "--json"]
    match ← (runCommand argv settings.checkout settings.commandLimit).toBaseIO with
    | .ok listed =>
      match Json.parse listed with
      | .ok (.arr found) => if !found.isEmpty then held := held ++ [(repository, toJson found.size)]
      | _ => unknown := unknown ++ [(repository, .str "the listing is not a JSON array")]
    | .error problem =>
      let said := toString problem
      if (said.toLower.splitOn "no such file").length == 1 then
        unknown := unknown ++ [(repository, .str (clip said))]
  record (scratchFile settings)
    (Json.mkObj [("at", .str (← moment second)), ("held", Json.mkObj held), ("unknown", Json.mkObj unknown)])

/-- The sentence a failed measurement adds when the team VM has lost its platform link.
The first such failure records when the loss was first seen. Once the loss has lasted
`restartAfter` seconds (0: never), the cycle runs the restart of openmath-status TRAPS.md,
which ends every process on the VM and deletes every project's `.scratch`, but only when the
last measured wake found every `.scratch` empty. A later loss is timed afresh. -/
def lostLink (settings : Settings) (problem : String) : IO String := do
  if !linkLost problem then return ""
  let file := linkFile settings
  let held ← readJson file
  let now ← Reap.clock
  let (since, stamp) ← match (get held "since").getInt?, get held "at" with
    | .ok found, .str shown => pure (found, shown)
    | _, _ => do
      let shown ← moment second
      record file (Json.mkObj [("since", toJson now), ("at", .str shown)])
      pure (now, shown)
  let lost := s!"the team VM has had no platform link since {stamp}"
  if settings.restartAfter == 0 then
    return s!"{lost}, and this cycle does not restart the VM; "
  if now - since < Int.ofNat (settings.restartAfter * 1000) then
    return s!"{lost}; the cycle restarts the VM once the loss lasts {settings.restartAfter} seconds; "
  let kept ← readJson (scratchFile settings)
  if !isObject kept then
    return s!"{lost}; the cycle has no record of each project's .scratch, which a restart deletes, so it does not restart the VM; "
  let blocking := (entries (get kept "held") ++ entries (get kept "unknown")).map (·.1)
  if !blocking.isEmpty then
    return s!"{lost}; at {text (get kept "at")} the .scratch of {", ".intercalate blocking} held entries or could not be listed, and a restart deletes it, so the cycle does not restart the VM; "
  match ← (runCommand [settings.client, "vm", "restart"] settings.checkout settings.commandLimit).toBaseIO with
  | .ok said =>
    IO.FS.removeFile file
    IO.FS.removeFile (scratchFile settings)
    return s!"{lost}; the cycle restarted the VM, which ended every process on it: {clip said}; "
  | .error failure => return s!"{lost}; the VM restart failed: {clip (toString failure)}; "

def linkHeld (settings : Settings) : IO Unit := do
  if ← (linkFile settings).pathExists then IO.FS.removeFile (linkFile settings)

structure Fleet where
  allocations : Json
  snapshotPath : String
  allocationsPath : String
  acting : Bool
  reading : Json
  refusal : String

def preflight (settings : Settings) (event : Event) : IO Fleet := do
  checkpoint settings.state event "preflight"
  let snapshotPath := settings.state ++ "/openmath-lanes.json"
  let allocationsPath := settings.state ++ "/allocations.json"
  let seen ← runCommand [settings.lanes, "lanes"] settings.checkout settings.commandLimit
  IO.FS.writeFile snapshotPath (if seen.endsWith "\n" then seen else seen ++ "\n")
  if ← System.FilePath.pathExists allocationsPath then IO.FS.removeFile allocationsPath
  discard <| runCommand [settings.allocator, "allocate", "--lanes", snapshotPath] settings.checkout
    settings.commandLimit
  let snapshot ← IO.ofExcept (Json.parse (← IO.FS.readFile snapshotPath))
  let allocations ← IO.ofExcept (Json.parse (← IO.FS.readFile allocationsPath))
  let acting ← IO.ofExcept (actionable snapshot allocations)
  note event [("repositories", Json.mkObj ((entries allocations).map fun (name, allocation) =>
    (name, Json.mkObj (["state", "head", "issue", "repair", "held_by"].map fun key => (key, get allocation key)))))]
  if !acting then
    return { allocations, snapshotPath, allocationsPath, acting, reading := .null, refusal := "" }
  checkpoint settings.state event "meter"
  let reading ← IO.ofExcept (Json.parse (← runCommand settings.meter settings.checkout settings.commandLimit))
  let refusal ← measured reading (← Reap.clock)
  note event [("meter", Json.mkObj [("team", get reading "team"), ("measured", get reading "captured_at"),
    ("rows", .arr ((rows (get reading "rows")).map fun row =>
      Json.mkObj (["identifier", "pct_used", "reset_at"].map fun key => (key, get row key))).toArray)])]
  return { allocations, snapshotPath, allocationsPath, acting, reading, refusal }

structure Report where
  acting : Bool
  session : Bool
  snapshot : String
  allocations : String
  sync : String
  published : String

def Report.json (report : Report) : Json :=
  Json.mkObj [("actionable", .bool report.acting), ("created_session", .bool report.session),
    ("created_native_run", .bool false), ("snapshot", .str report.snapshot),
    ("allocations", .str report.allocations), ("ai_sync", .str report.sync), ("published", .str report.published)]

def measuredWake (settings : Settings) (event : Event) : IO Report := do
  let sync ← syncAi settings.source
  note event [("source", .str sync)]
  let unstarted := fun (reason : String) => do
    discard <| publish settings sync (Json.mkObj []) false ("none started: " ++ clip reason 1500)
    throw (α := Fleet) (IO.userError reason)
  let edited ← uncommittedSource settings.source
  if !edited.isEmpty then
    discard <| unstarted ("the ai checkout holds uncommitted source: " ++ ", ".intercalate edited)
  if (← resolved settings.source) == (← resolved productionSource) then
    checkpoint settings.state event "workflow release"
    Manifest.verify settings.source
  let fleet ← match ← (preflight settings event).toBaseIO with
    | .ok found => do
      linkHeld settings
      if settings.restartAfter > 0 then scratchRecord settings found.allocations
      pure found
    | .error problem => do
      let lost ← lostLink settings (toString problem)
      unstarted s!"{lost}the measurement failed: {problem}"
  let report := fun (session : Bool) (published : String) =>
    ({ acting := fleet.acting, session, snapshot := fleet.snapshotPath, allocations := fleet.allocationsPath,
       sync, published } : Report)
  if !fleet.acting || !fleet.refusal.isEmpty then
    note event [("outcome", .str (if fleet.refusal.isEmpty then "idle" else "waiting"))]
    if !fleet.refusal.isEmpty then
      let mut latest : Option (Int × Json) := none
      for row in rows (get fleet.reading "rows") do
        if spent (get row "pct_used") then
          if let some found := (← epoch (said (get row "reset_at"))) then
            if latest.all fun held => decide (held.1 < found) then latest := some (found, get row "reset_at")
      note event [("reason", .str fleet.refusal), ("reset", (latest.map (·.2)).getD .null)]
    let session := "none started: " ++ (if fleet.refusal.isEmpty then "nothing is actionable" else fleet.refusal)
    return report false (← publish settings sync fleet.allocations false session)
  let prior ← publish settings sync fleet.allocations true "starting; these runs ended before it" true
  note event [("prior_publication", .str prior)]
  checkpoint settings.state event "launch"
  discard <| measured fleet.reading (← Reap.clock)
  let argv := [settings.opencode, "run", "--agent", "orchestrator", "--model", Reap.model, "--archived",
    "--title", title, prompt]
  match ← (runSession settings argv).toBaseIO with
  | .error problem =>
    discard <| publish settings sync fleet.allocations true ("failed: " ++ clip (toString problem) 1500)
    throw problem
  | .ok _ => pure ()
  note event [("outcome", .str "session_ended")]
  checkpoint settings.state event "publication"
  return report true (← publish settings sync fleet.allocations true "ended")

def wake (settings : Settings) : IO Report :=
  attempt settings.state "wake" fun event => do
    note event [("capacity", ← capacity [settings.checkout, settings.state, "/dev/shm"])]
    checkpoint settings.state event "source"
    let report ← measuredWake settings event
    note event [("published", .str report.published), ("created_session", .bool report.session)]
    if report.published.startsWith "failed:" then
      note event [("owner", .str "engineer"), ("publication_failure", .str report.published)]
    return report

def usage (reason : String) : IO UInt32 := do
  IO.eprintln s!"openmath-cycle: error: {reason}"
  return 2

def main (arguments : List String) : IO UInt32 := do
  let (flags, plain) := Reap.options arguments
  let option := fun (name fallback : String) => ((flags.find? (·.1 == name)).map (·.2)).getD fallback
  let operation := plain.headD "drain"
  if !["wake", "drain", "reap"].contains operation || plain.length > 1 then
    return ← usage "Expected wake or no arguments"
  let some issue := (option "--results-issue" "49").toNat? | usage "--results-issue takes a number"
  let some sessionLimit := (option "--session-limit" "3600").toNat? | usage "--session-limit takes seconds"
  let some commandLimit := (option "--command-limit" "300").toNat? | usage "--command-limit takes seconds"
  let some restartAfter := (option "--restart-lost-link-after" "0").toNat?
    | usage "--restart-lost-link-after takes seconds"
  let client := option "--vm-client" "openmath-status"
  let source := option "--ai-checkout" productionSource
  let meter := match flags.find? (·.1 == "--meter") with
    | some found => [found.2]
    | none => [productionMeter, "meter"]
  let publication : Publication := { repository := option "--results-repository" "dzackgarza/openmath-status", issue, api := option "--github-api" githubApi }
  let settings : Settings := { checkout := option "--checkout" productionCheckout, lanes := option "--lanes-script" (productionSource ++ "/spec-kit/workflows/formal/.lake/build/bin/flow"), allocator := option "--speckit-flow" (productionSource ++ "/scripts/speckit-flow"), state := option "--state-dir" productionState, source, opencode := option "--opencode" productionClient, meter, sessionLimit, commandLimit, publication, restartAfter, client }
  try
    if ← production settings operation then requireDriver
    match operation with
    | "wake" => IO.println (← wake settings).json.compress
    | "reap" => reap settings none (← census settings none [])
    | _ =>
      IO.FS.createDirAll settings.state
      let parent := (System.FilePath.parent settings.state).getD "."
      let handle ← IO.FS.Handle.mk (parent / "cycle.lock") .append
      if !(← handle.tryLock) then throw (IO.userError "the cycle lock is held")
      attempt settings.state "drain" fun event => do
        drain settings
        note event [("outcome", .str "drained")]
      handle.unlock
    return 0
  catch problem =>
    IO.eprintln s!"openmath-cycle: {problem}"
    return 1

def parsed (value : String) : Json := (Json.parse value).toOption.getD .null

def unit : String := "0::/user.slice/openmath-cycle.service"

def host : String := "openmath_host := \"rack\""

#guard allowed "rack" host unit
#guard !allowed "rack" host "0::/user.slice/test.service"
#guard !allowed "rack" host (unit ++ "/test.scope")
#guard !allowed "other" host unit
#guard !allowed "rack" (host ++ "\n" ++ host) unit

def idle : String := "{\"one\":{\"state\":\"not_ready\"}}"

def observed : Json := parsed "{\"one\":{\"lanes\":{\".\":[]}}}"

#guard (actionable observed (parsed idle)).toOption == some false
#guard ["repair", "head", "issue", "held_by"].all fun key =>
  (actionable observed (parsed ("{\"one\":{\"state\":\"not_ready\",\"" ++ key ++ "\":\"outstanding\"}}"))).toOption
    == some true
#guard (actionable (parsed "{\"one\":{\"lanes\":{\".\":[{\"run_id\":\"a\"}]}}}") (parsed idle)).toOption == some true
#guard (actionable (parsed "{\"one\":{\"lanes\":null}}") (parsed idle)).toOption == some true
#guard ["{}", "{\"two\":{\"state\":\"not_ready\"}}", "{\"one\":{\"state\":\"unknown\"}}"].all fun bad =>
  (actionable observed (parsed bad)).toOption == none

def instant : Int := 1797552000000

def partly : Quota := { identifier := .str "OpenMath (7d)", used := parsed "98", reset := .null, resets := none }

def exhausted : Quota :=
  { identifier := .str "budget", used := parsed "100", reset := .str "later", resets := some (instant + 3600000) }

#guard (meterResult (.str "team") (some instant) [partly] instant).toOption == some ""
#guard (meterResult (.str "team") (some instant) [partly, exhausted] instant).toOption
  == some "the budget allowance is used up; the meter gives its reset as later"
#guard (meterResult (.str "team") (some instant) [partly] (instant + 3600000)).toOption == none
#guard (meterResult (.str "team") none [partly] instant).toOption == none
#guard [[], [partly, partly], [{ partly with used := .bool true }], [{ partly with used := parsed "-1" }],
    [{ exhausted with reset := .null, resets := none }], [{ exhausted with resets := some instant }]].all fun quotas =>
  (meterResult (.str "team") (some instant) quotas instant).toOption == none

def owners : List String := ["root", "child"]

def timed (id times : String) : String × Json := (id, parsed ("{\"time\":" ++ times ++ "}"))

#guard (drained [timed "child" "{\"busy\":1,\"idle\":2}"] [] owners).toOption.isSome
#guard [[timed "child" "{\"busy\":3,\"idle\":2}"], [timed "new_child" "{\"busy\":1,\"idle\":2}"],
    [timed "child" "{\"busy\":1}"], [("child", parsed "{}")]].all fun sessions =>
  (drained sessions [] owners).toOption.isNone
#guard (drained [] [parsed "{\"id\":\"auto\",\"sessionID\":\"child\",\"status\":\"paused\"}"] owners).toOption.isNone
#guard (drained [] [parsed "{\"id\":\"auto\",\"sessionID\":\"child\",\"status\":\"done\"}"] owners).toOption.isSome

#guard linkLost "openmath-status status exited 124: The VM of team t is at stage waiting_for_link. If it stays there"
#guard linkLost "code 1011: the team's VM's link was lost"
#guard !linkLost "openmath-status status exited 124: The VM of team t is at stage starting."

#guard clip "a | b\n c" == "a \\| b c"
#guard clip "abcdef" 4 == "abc…"
#guard clipTail "abcdef" 4 == "…def"

end OpenMath.Driver
