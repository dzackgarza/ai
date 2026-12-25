import Collect
import Driver
import Stage
import Design

open Lean

namespace OpenMath.Coordinate

open Wire Orchestrator

def refused {α : Type} (message : String) : IO α := throw (IO.userError message)

def parsed (path : System.FilePath) : IO Json := do IO.ofExcept (Json.parse (← IO.FS.readFile path))

def record (name : String) : System.FilePath := System.FilePath.mk ".specify/workflows/runs" / name

def linesOf (value : String) : List String :=
  match (value.splitOn "\n").reverse with
  | "" :: rest => rest.reverse
  | all => all.reverse

def halves (value mark : String) : Except String (String × String) :=
  match value.splitOn mark with
  | [first, second] => .ok (first, second)
  | _ => .error s!"The commitment report has no single section {strip mark}"

def beyond (start value : String) : Option String :=
  if value.startsWith start then some (String.ofList (value.toList.drop start.length)) else none

def sorted (items : List String) : List String := items.mergeSort fun a b => !decide (b < a)

def named (items : List String) : Json := toJson items

def assigned (unit run : String) (watch : Json) : Except String Json := do
  let report := text (get watch "report")
  let (_, history) ← halves report "Open commitments:\n"
  let (current, records) ← halves history "Recorded drops:\n"
  let (drops, stalled) ← halves records "Driverless commissions now:\n"
  let due := ((linesOf current).filterMap fun line => beyond (unit ++ " due ") (strip line)).eraseDups
  let missed := sorted (due.filter fun stamp => (linesOf drops).contains s!"  {unit} {stamp}")
  let idle := (linesOf stalled).filterMap fun line =>
    match line.splitOn " of " with
    | first :: rest@(_ :: _) =>
      if ((" of ".intercalate rest).splitOn " idle since ").headD "" == unit then some (strip first) else none
    | _ => none
  if missed.isEmpty && idle.isEmpty then return watch.setObjVal! "pending" (.bool false)
  let assignment := Json.mkObj [("coordinator", .str run), ("workstream", .str unit), ("drops", named missed),
    ("driverless", named idle)]
  let shown := "{" ++ s!"{(Json.str "coordinator").compress}: {dumps (.str run)}, "
    ++ s!"{(Json.str "workstream").compress}: {dumps (.str unit)}, "
    ++ s!"{(Json.str "drops").compress}: {dumps (named missed)}, "
    ++ s!"{(Json.str "driverless").compress}: {dumps (named idle)}" ++ "}"
  let added := "Recovery assigned to this coordinator: " ++ shown
    ++ "\nReconcile each missed commitment and each named run through its designated driver. "
    ++ "Honor owner pauses and cancellations. Escalate a failed remedy at its owner. "
    ++ "Keep the original acceptance. Fulfilment requires a fresh clear watch for this assignment.\n"
  return ((watch.setObjVal! "pending" (.bool true)).setObjVal! "recovery" assignment).setObjVal! "report"
    (.str (report ++ added))

def portfolio (unit run : String) : IO Json := do
  let gate := "if [ \"$(hostname)\" = racknerd-dd7c4e1 ]; then python3 \"$HOME/coordinator/scripts/commitment-watch\" gate; "
    ++ "else ssh -o BatchMode=yes rack 'python3 \"$HOME/coordinator/scripts/commitment-watch\" gate'; fi"
  let out ← IO.Process.output { cmd := "sh", args := #["-c", gate] }
  if out.exitCode != 0 then refused s!"The commitment watch exited {out.exitCode}: {strip out.stderr}"
  IO.ofExcept (assigned unit run (← IO.ofExcept (Json.parse out.stdout)))

def existing (run : String) : IO Json := do
  let name ← Design.one "Workflow: " (fun c => c.isLower || c.isDigit || c == '-') (← IO.FS.readFile (record run / "work.md"))
  if !(← Stage.isFile (← Design.definitionOf name)) then refused "Identify the installed workflow or use the design route"
  return Json.mkObj [("name", .str name)]

def lowerHex (c : Char) : Bool := c.isDigit || ('a' ≤ c && c ≤ 'f')

/-- Whether a design run delivered a workflow that its own evaluation accepted. -/
def delivered (state : Json) : Bool :=
  let results := get state "step_results"
  get state "workflow_id" == .str "workflow-design" && get state "status" == .str "completed"
    && get (get results "installed") "status" == .str "completed"
    && get (get (get results "evaluate") "output") "choice" == .str "complete"

/-- Why the workflow of a design run is not usable, with an action that the state of the run permits. -/
def undelivered (state : Json) : Option String :=
  if delivered state then none
  else if get state "status" == .str "completed" then
    some "The design run is complete and delivered no workflow that its evaluation accepted. Start another design run and name it after `Design: ` in work.md"
  else some "Resume the design run through its delivery decision: its last evaluation has to be complete"

def usable (run : String) : IO Json := do
  let design ← Design.one "Design: " lowerHex (← IO.FS.readFile (record run / "work.md"))
  let state ← parsed (record design / "state.json")
  if let some reason := undelivered state then refused reason
  let data := get (get (get (get state "step_results") "installed") "output") "data"
  if (← fileDigest (← Design.definitionOf (text (get data "name")))) != text (get data "sha256") then
    refused "The installed workflow changed. Reconcile the design decision before use"
  return data

def states (runs : System.FilePath) : IO (List (System.FilePath × Json)) := do
  let mut found : List (System.FilePath × Json) := []
  for entry in ← runs.readDir do
    let state := entry.path / "state.json"
    if ← Stage.isFile state then
      found := found ++ [(entry.path, ← parsed state)]
  return found

def newest (key : String) (items : List (System.FilePath × Json)) : List (System.FilePath × Json) :=
  items.mergeSort fun a b => !decide (text (get a.2 key) < text (get b.2 key))

def task : String := "run-kPRjGqZI5gP1_"

def has (value : Json) (key : String) : Bool := (value.getObjVal? key).isOk

def put (items : List (String × Json)) (key : String) (value : Json) : List (String × Json) :=
  if items.any (·.1 == key) then items.map fun item => if item.1 == key then (key, value) else item
  else items ++ [(key, value)]

def openAllocation (item : Json) : Bool :=
  let state := text (get item "state")
  (state == "ready" && !truthy (get item "started")) || (state != "ready" && state != "not_ready")
    || (state == "not_ready" && truthy (get item "issue") && !truthy (get item "held_by"))

theorem started_ready_closed {item : Json} (ready : text (get item "state") = "ready")
    (started : truthy (get item "started") = true) : openAllocation item = false := by
  simp [openAllocation, ready, started]

def focusOf (open_ : List (String × Json)) (blocked : Json) : String :=
  let lead := if open_.isEmpty then "" else
    let first := "You are the coordinator. OpenMath’s OpenCode orchestrator alone selects and directs its workers. "
      ++ "Allocate capacity across owners and engines. Read check-capacity.output.data.open for "
      ++ ", ".intercalate (open_.map (·.1)) ++ ". "
    let recover := if blocked == Json.mkObj [] then "" else
      "Recover the previous blocked attempt " ++ text (get blocked "run") ++ " at " ++ text (get blocked "step")
        ++ ". Check its outstanding prerequisites against current owner executions before relying on its reasons. "
    let disk := (open_.lookup "disk").getD .null
    let shared := if truthy (get disk "environment_failure") && get disk "dispatch" == .str "none" then
      "The last completed cycle recorded an environment operation-fit failure and dispatched no shared maintenance. Check for work already in progress. "
        ++ "Inspect open.disk for the original operations and the environment assignment. "
        ++ "Resolve the first unmet prerequisite with its owner. Commission eligible work there "
        ++ "using available capacity outside the constrained VM, or attach to the active execution. "
        ++ "Separate provider access, installation and publisher work. Do not wait for a release to arrange independent access. "
        ++ "Preserve the existing repair, pins and floor. Verify resumption through the orchestrator’s evidence. "
      else ""
    let waits := (open_.filter fun item => has item.2 "previous_wait").map (·.1)
    let compare := if waits.isEmpty then "" else
      "Compare successive waits for " ++ ", ".intercalate waits ++ ". Compare the pending operations with the orchestrator’s results. "
        ++ "Commission external prerequisites. Leave checkout arbitration with the orchestrator. "
    first ++ recover ++ shared ++ compare
      ++ "Check each earlier delivery at its consumer, including assignments absent from the latest index. "
      ++ "Preserve active writers. Resolve order refusals at the planning owner independently of storage. "
  lead ++ "Use specs/002-openmath-remediation/spec.md FR-009. Assess productive use of the 7-day allowance between actual resets. "
    ++ "Compare accepted work across projects with ready jobs left waiting, prerequisite delays and refill time. A point reading cannot measure the period. "
    ++ "Honor the 32-chat ceiling, task order and owner pauses. Keep scheduling with the sole driver. "

def environmentOwner (home : String) (disk : Json) : IO Json := do
  let ai := home ++ "/ai"
  let mut owned := disk
  for (checkout, lanes) in entries (← parsed (ai ++ "/.specify/workflows/lanes.json")) do
    for lane in rows lanes do
      if get lane "work_unit" == .str "openmath-worker-shared-environment" then
        let path := s!"{ai}/{checkout}/.specify/workflows/runs/{text (get lane "run_id")}/state.json"
        let state ← parsed path
        if get state "run_id" != get lane "run_id" || get (get state "inputs") "work_unit" != get lane "work_unit" then
          refused ("Resolve the stale environment binding at " ++ path)
        if has owned "owner" then refused "Reconcile conflicting environment assignments before dispatch"
        owned := owned.setObjVal! "owner" (Json.mkObj [("path", .str (← Driver.resolved path)),
          ("step", get state "current_step_id"), ("status", get state "status"),
          ("block", get (get state "inputs") "block_reason")])
  return owned

def returned (cycle : Json) : List (String × Json) :=
  let result := get (get cycle "step_results") "check-returns"
  if get result "status" == .str "completed" then entries (get (get result "output") "data") else []

def measured (state : Json) : List (String × Json) :=
  let steps := get state "step_results"
  let data := fun (step : String) => get (get (get steps step) "output") "data"
  let kept := (entries (get (data "check-capacity") "open")).map fun (key, value) =>
    (key, match value with
      | .obj fields => Json.mkObj (fields.toList.filter fun field =>
          !["cycle", "previous_wait", "previous_delivery"].contains field.1)
      | other => other)
  let recovery := get (data "portfolio-cycle") "recovery"
  kept ++ (["drops", "driverless"].filter fun field => truthy (get recovery field)).map fun field =>
    (field, get recovery field)

def stuck : List (List (String × Json)) → List String
  | latest :: prior :: _ => (latest.filter fun item => prior.any (· == item)).map Prod.fst
  | _ => []

theorem stuck_repeated {latest prior : List (String × Json)} {rest : List (List (String × Json))} {key : String}
    (found : key ∈ stuck (latest :: prior :: rest)) :
    ∃ item ∈ latest, item.1 = key ∧ prior.any (· == item) = true := by
  simp only [stuck, List.mem_map, List.mem_filter] at found
  obtain ⟨item, ⟨member, same⟩, named⟩ := found
  exact ⟨item, member, named, same⟩

theorem one_wake_free (wake : List (String × Json)) : stuck [wake] = [] := rfl

def workstream (unit : String) : String := (unit.splitOn ":").headD ""

def redesigned (state : Json) : Bool :=
  get (get (get state "step_results") "use-workflow") "status" == .str "completed"

def idle (latest prior : Option (List String)) : Bool :=
  match latest, prior with
  | some now, some before => now.all before.contains
  | _, _ => false

theorem idle_repeats {latest prior : Option (List String)} (found : idle latest prior = true) :
    ∃ now before, latest = some now ∧ prior = some before ∧ ∀ line ∈ now, line ∈ before := by
  cases latest <;> cases prior <;> simp_all [idle]

theorem advanced_wake_free {now before : List String} {line : String} (added : line ∈ now) (new : line ∉ before) :
    idle (some now) (some before) = false := by
  cases found : idle (some now) (some before) with
  | false => rfl
  | true =>
    obtain ⟨_, _, first, second, held⟩ := idle_repeats found
    cases first
    cases second
    exact absurd (held line added) new

def watched (driver : System.FilePath) (cycles : List Json) : IO (List Json) := do
  for cycle in cycles do
    let place := driver / text (get cycle "run_id")
    if get cycle "workflow_id" == .str "openmath-orchestrator" && (← Stage.isFile (place / "openmath-lanes.json")) then
      return ← Collect.monitored place (← parsed (place / "openmath-lanes.json")) (← Collect.epoch #[])
  return []

def notice (violations : List Json) : String :=
  if violations.isEmpty then "" else
    "The runtime monitor reports: " ++ "; ".intercalate (violations.map fun hold =>
      s!"{text (get hold "property")} {text (get hold "project")} run {text (get hold "run")}")
      ++ ". The OpenMath orchestrator answers each one with native runs. If the newest cycle did not, send this record to its driver. "

def capacity (run : String) : IO Json := do
  let directory := record run
  let current ← parsed (directory / "state.json")
  let home := (← IO.getEnv "HOME").getD ""
  let driver : System.FilePath := home ++ "/gitclones/openmath-status/.specify/workflows/runs"
  if !within task (text (get (get current "inputs") "work_unit"))
      && !within ("workstream=" ++ String.singleton (Char.ofNat 34) ++ task) (← IO.FS.readFile (directory / "request.md")) then
    let seen ← if ← driver.isDir then do watched driver ((newest "created_at" (← states driver)).map (·.2)) else pure []
    return Json.mkObj [("pending", .bool false), ("focus", .str (notice seen)), ("monitor", .arr seen.toArray)]
  let shown ← IO.Process.output { cmd := "systemctl", args := #["--user", "show", "openmath-cycle.service", "-p", "Result",
    "-p", "ActiveState", "-p", "ExecMainExitTimestamp"] }
  if shown.exitCode != 0 then refused s!"systemctl show exited {shown.exitCode}: {strip shown.stderr}"
  let service := shown.stdout
  let cycles := (newest "created_at" (← states driver)).map (·.2)
  let mut opened : List (String × Json) := []
  let settled := (linesOf service).contains "Result=success" && (linesOf service).contains "ActiveState=inactive"
    && (cycles.head?.map fun cycle => get cycle "status" == .str "completed").getD false
  if !settled then
    let last := (cycles.head?.map fun cycle => text (get cycle "run_id") ++ " " ++ text (get cycle "status")).getD ""
    opened := put opened "driver" (.str (service ++ last))
  let violations ← watched driver cycles
  if !violations.isEmpty then opened := put opened "monitor" (.arr violations.toArray)
  let mut latest : Option Json := none
  for cycle in cycles do
    if latest.isNone && get cycle "workflow_id" == .str "openmath-orchestrator" && get cycle "status" == .str "completed" then
      if ← Stage.isFile (driver / text (get cycle "run_id") / "allocations.json") then latest := some cycle
  match latest with
  | none => opened := put opened "cycle" (.str "No completed allocation")
  | some cycle =>
    let place := driver / text (get cycle "run_id")
    let fleet ← parsed (place / "openmath-lanes.json")
    let allocations ← parsed (place / "allocations.json")
    let mut repairs : List (String × Json) := []
    for (repository, project) in entries fleet do
      for (checkout, lanes) in entries (get project "lanes") do
        for entry in rows lanes do
          if get entry "workflow" == .str "disk-repair" && truthy (get entry "run_id") then
            repairs := put repairs (text (get entry "run_id")) (Json.mkObj [("repository", .str repository),
              ("checkout", .str checkout), ("state", get entry "state"), ("step", get entry "step"),
              ("holder", get entry "holder"), ("block", get entry "block")])
    let results := get cycle "step_results"
    let failures := (entries (get (get (get results "check-returns") "output") "data")).filter fun (_, row) =>
      get (get row "wait") "kind" == .str "space" || get row "cause" == .str "capacity"
    let fits := failures.map fun (name, row) => (name, Json.mkObj [("repository", get row "repository"),
      ("checkout", get row "checkout"), ("cause", get row "cause"),
      ("wait", if (get row "wait") matches .obj _ then get row "wait" else Json.mkObj []), ("owner", get row "owner")])
    let failing := !fits.isEmpty || repairs.any fun (_, entry) =>
      get entry "state" == .str "blocked" || get entry "state" == .str "failed"
    if !repairs.isEmpty || failing then
      let dispatch := get (get (get results "disk-repair") "output") "choice"
      let disk := Json.mkObj [("repairs", Json.mkObj repairs), ("environment_failure", .bool failing),
        ("failures", Json.mkObj fits), ("dispatch", dispatch)]
      let owned ← if failing && dispatch == .str "none" then environmentOwner home disk else pure disk
      opened := put opened "disk" owned
    for (repository, item) in entries allocations do
      if openAllocation item then
        opened := put opened repository (if has item "reason" then get item "reason" else get item "state")
    let mut checked : List (String × (String × Json)) := []
    let mut earlier : List (String × Json) := []
    for each in cycles do
      for (key, row) in returned each do
        if checked.any (·.1 == key) then
          if !earlier.any (·.1 == key) then earlier := earlier ++ [(key, row)]
        else checked := checked ++ [(key, (text (get each "run_id"), row))]
    for (key, (source, row)) in checked do
      let bindings := rows (get (get (get fleet (text (get row "repository"))) "bindings") (text (get row "checkout")))
      let done := bindings.any fun binding => get binding "run_id" == .str key && get binding "status" == .str "completed"
      if !done && get row "cause" != .str "pause" then
        let kept := ["repository", "checkout", "work_unit", "step", "consumer", "owner", "cause", "delivery", "effect", "wait"]
        let mut pending := (kept.filter (has row)).map fun name => (name, get row name)
        if let some prior := earlier.lookup key then
          if ["repository", "checkout", "work_unit", "step"].all fun name => get prior name == get row name then
            if truthy (get row "wait") && get (get prior "wait") "kind" == get (get row "wait") "kind" then
              pending := pending ++ [("previous_wait", get prior "wait")]
            if truthy (get prior "delivery") then pending := pending ++ [("previous_delivery", get prior "delivery")]
        opened := put opened key (Json.mkObj (pending ++ [("cycle", .str source)]))
  let mut previous : List (String × Json) := []
  let mut blocked := Json.mkObj []
  let here ← Driver.resolved directory.toString
  let mut others : List (System.FilePath × Json) := []
  for other in ← states ".specify/workflows/runs" do
    if (← Driver.resolved other.1.toString) != here then others := others ++ [other]
  for (_, attempt) in newest "updated_at" others do
    if get attempt "workflow_id" == .str "coordinate-workstream"
        && (text (get (get attempt "inputs") "work_unit")).startsWith task then
      let steps := get attempt "step_results"
      let reason := get (get attempt "inputs") "block_reason"
      if truthy reason && blocked == Json.mkObj [] then
        let keys := get (get (get (get steps "check-capacity") "output") "data") "open"
        let shared := sorted ((opened.map (·.1)).filter (has keys))
        if !shared.isEmpty then
          blocked := Json.mkObj [("run", get attempt "run_id"), ("step", get attempt "current_step_id"),
            ("reason", reason), ("keys", named shared)]
      let result := get steps "check-uptake"
      if get result "status" == .str "completed" then
        for (key, entry) in entries (get (get result "output") "data") do
          if opened.any (·.1 == key) && !previous.any (·.1 == key) then previous := previous ++ [(key, get entry "evidence")]
  return Json.mkObj [("pending", .bool !opened.isEmpty),
    ("cycle", (latest.map fun cycle => get cycle "run_id").getD .null), ("open", Json.mkObj opened),
    ("previous", Json.mkObj previous), ("blocked", blocked), ("focus", .str (focusOf opened blocked))]

def expanded (path : String) : IO String := do
  let home := (← IO.getEnv "HOME").getD ""
  if path == "~" then return home
  match beyond "~/" path with
  | some rest => return home ++ "/" ++ rest
  | none => return path

def ownerOf (path : String) : Option String :=
  let parts := path.splitOn "/"
  ((List.range parts.length).reverse.filter fun size => 4 ≤ size).findSome? fun size =>
    if ((parts.take (size - 1)).drop (size - 4)) == [".specify", "workflows", "runs"] then
      some ("/".intercalate (parts.take size)) else none

theorem owner_in_runs {path owner : String} (found : ownerOf path = some owner) :
    ∃ size, owner = "/".intercalate ((path.splitOn "/").take size)
      ∧ (((path.splitOn "/").take (size - 1)).drop (size - 4)) = [".specify", "workflows", "runs"] := by
  unfold ownerOf at found
  obtain ⟨size, _, matched⟩ := List.exists_of_findSome?_eq_some found
  refine ⟨size, ?_⟩
  split at matched
  · next same => exact ⟨by simpa using matched.symm, by simpa using same⟩
  · cases matched

def suffix (path : String) : String :=
  let name := (path.splitOn "/").getLastD ""
  match name.splitOn "." with
  | _ :: rest@(_ :: _) => "." ++ rest.getLastD ""
  | _ => ""

def words (line : String) : List String :=
  (line.split space).toList.map (·.toString) |>.filter (· != "")

def written (path : String) : IO (Nat × Int) := do
  let data ← (path : System.FilePath).metadata
  return (data.byteSize.toNat, data.modified.sec * 1000 + data.modified.nsec.toNat / 1000000)

def began (state : Json) : IO Int := do
  match ← Driver.epoch (text (get state "created_at")) with
  | some moment => return moment
  | none => refused "The run state has no readable created_at"

def link (line : String) : Option (String × String) :=
  let chars := line.toList.dropWhile space
  let rest := (chars.dropWhile fun c => !space c).dropWhile space
  let key := rest.takeWhile fun c => !space c
  let locator := (rest.drop key.length).dropWhile space
  if key.isEmpty || locator.isEmpty then none else some (String.ofList key, String.ofList locator)

def uptake (run : String) : IO Json := do
  let directory := record run
  let current ← parsed (directory / "state.json")
  let pending := get (get (get (get (get current "step_results") "check-capacity") "output") "data") "open"
  let lines := linesOf (← IO.FS.readFile (directory / "work.md"))
  let mut links : List (String × String) := []
  for line in lines.filter (·.startsWith "Recovery ") do
    match link line with
    | some found => links := links ++ [found]
    | none => refused ("Write Recovery KEY LOCATOR: " ++ line)
  let disk := get pending "disk"
  let shared := truthy (get disk "environment_failure") && get disk "dispatch" == .str "none"
  let bound := text (get (get disk "owner") "path")
  if shared && !links.any (·.1 == "disk") then
    if bound.isEmpty || !lines.contains ("Dependency disk " ++ bound) then
      refused "Account for the shared repair separately from progress elsewhere"
    let state ← parsed bound
    if get state "status" != .str "running"
        && !(get state "status" == .str "paused" && truthy (get (get state "inputs") "block_reason")) then
      refused "The environment owner needs a new action. Inspect the original operation and resume recovery"
  if links.isEmpty then refused "Bind the affected key to observed owner execution in work.md, then resume this check"
  let here ← Driver.resolved directory.toString
  let start ← began current
  let mut results : List (String × (String × String × String)) := []
  for (key, locator) in links do
    if !has pending key then refused ("Use a current check-capacity key: " ++ key)
    let evidence := (← IO.FS.realPath (← expanded locator)).toString
    let name := (evidence.splitOn "/").getLastD ""
    let owner ← match ownerOf evidence with
      | some owner => pure owner
      | none => refused ("Use the owning execution result for " ++ key)
    if owner == here || ["request.md", "work.md", "workflow.yml", "inputs.json", "log.jsonl"].contains name then
      refused ("Use the owning execution result for " ++ key)
    let state ← parsed (owner ++ "/state.json")
    if key == "disk" && shared then
      if get (get state "inputs") "work_unit" != .str "openmath-worker-shared-environment"
          || (!bound.isEmpty && owner != Stage.parentOf bound) then
        refused "Use execution from the bound shared environment owner"
    if get state "run_id" != .str ((owner.splitOn "/").getLastD "") || get state "workflow_id" == .str "coordinate-workstream" then
      refused ("Trace the actual repair execution for " ++ key)
    if get state "workflow_id" == .str "openmath-orchestrator" && !["driver", "cycle"].contains key then
      refused ("A scheduling pass cannot stand in for a repair of " ++ key)
    let digest ← if evidence == owner ++ "/state.json" then do
        if get state "current_step_index" == (0 : Json) && get state "status" == .str "paused"
            && !truthy (get (get state "inputs") "block_reason")
            && !(entries (get state "step_results")).any (fun step => get step.2 "status" == .str "completed") then
          refused "Admission alone cannot establish uptake"
        sha256 (dumps (Json.arr #[get state "run_id", get state "current_step_id", get state "status",
          get (get state "inputs") "block_reason"]))
      else do
        if ![".log", ".stdout", ".stderr", ".patch", ".diff", ".out"].contains (suffix evidence) then
          refused "Supply native state, raw command output or the actual repair diff"
        fileDigest evidence
    let (size, modified) ← written evidence
    if size == 0 || modified < start then refused ("No new owner execution observed for " ++ key)
    results := results ++ [(key, (owner, evidence, digest))]
  let mut seen : List (String × List String) := results.map fun (key, _) => (key, [])
  for (_, state) in ← states ".specify/workflows/runs" do
    let prior := get (get (get (get state "step_results") "check-uptake") "output") "data"
    for (key, (_, _, digest)) in results do
      let before := (rows (get (get prior key) "seen")).map text
      if before.contains digest then
        refused ("Unchanged repair for " ++ key ++ ". Use the failed operation to obtain a different remedy.")
      seen := seen.map fun item => if item.1 == key then (key, item.2 ++ before) else item
  return Json.mkObj (results.map fun (key, (owner, evidence, digest)) =>
    (key, Json.mkObj [("owner", .str owner), ("evidence", .str evidence), ("digest", .str digest),
      ("seen", named (sorted (((seen.lookup key).getD [] ++ [digest]).eraseDups)))]))

def quiet (cmd : String) (args : Array String) : IO IO.Process.Output := IO.Process.output { cmd := cmd, args := args }

def evidenceFault (here : String) (start : Int) (fields : List String) : IO (Option String) := do
  match fields with
  | [_, "commit", place, revision] =>
    let checkout ← expanded place
    let git := #["-C", checkout]
    if (← quiet "git" (git ++ #["fetch", "-q", "origin"])).exitCode != 0 then
      return some ("cannot read the remote of " ++ checkout)
    let named := strip (← quiet "git" (git ++ #["symbolic-ref", "-q", "refs/remotes/origin/HEAD"])).stdout
    let head := if named.isEmpty then "refs/remotes/origin/main" else named
    if (← quiet "git" (git ++ #["merge-base", "--is-ancestor", revision, head])).exitCode != 0 then
      return some s!"{revision} is not on {head} of {checkout}"
    return none
  | [_, "github", locator] =>
    let found ← quiet "gh" #["api", locator]
    if found.exitCode != 0 then return some (locator ++ " cannot be read from GitHub")
    let created := match Json.parse found.stdout with
      | .ok value => text (get value "created_at")
      | .error _ => ""
    let moment ← if created.isEmpty then pure none else Driver.epoch created
    if (moment.map fun at_ => decide (at_ < start)).getD true then
      return some (locator ++ " was not created after this run began")
    return none
  | [_, kind, locator] =>
    if kind != "run" && kind != "output" then return some ("unrecognized evidence line: " ++ " ".intercalate fields)
    let path ← Driver.resolved (← expanded locator)
    if !(← Stage.isFile path) then return some (path ++ " does not exist")
    let owner := (ownerOf path).getD here
    if owner == here then return some (path ++ " is not in another native run")
    let state ← parsed (owner ++ "/state.json")
    if get state "workflow_id" == .str "coordinate-workstream" then
      return some (path ++ " belongs to a coordination run, not an owner")
    if kind == "run" then
      if path != owner ++ "/state.json" || get state "status" != .str "completed" then
        return some (path ++ " is not the state of a completed run")
      return none
    let (size, modified) ← written path
    if ![".log", ".stdout", ".stderr", ".out", ".exit"].contains (suffix path) || size == 0 || modified < start then
      return some (path ++ " is not raw output written after this run began")
    return none
  | _ => return some ("unrecognized evidence line: " ++ " ".intercalate fields)

def results (wake : System.FilePath × Json) : IO (Option (List String)) := do
  if get wake.2 "status" == .str "completed" then return none
  let notes := wake.1 / "work.md"
  if !(← Stage.isFile notes) then return some []
  let here ← Driver.resolved wake.1.toString
  let start ← began wake.2
  let mut found : List String := []
  for line in linesOf (← IO.FS.readFile notes) do
    if line.startsWith "Evidence " then
      if (← evidenceFault here start (words line)).isNone then found := found ++ [line]
    else if let some path := (words line)[2]? then
      if line.startsWith "Recovery " then
        let full ← Driver.resolved (← expanded path)
        let owner := (ownerOf full).getD here
        if owner != here && (← Stage.isFile full) then
          let (size, modified) ← written full
          if size != 0 && start ≤ modified
              && get (← parsed (owner ++ "/state.json")) "workflow_id" != .str "coordinate-workstream" then found := found ++ [line]
  return some found

def outcome (run : String) : IO Json := do
  let directory := record run
  let current ← parsed (directory / "state.json")
  let unit := workstream (text (get (get current "inputs") "work_unit"))
  let here ← Driver.resolved directory.toString
  let mut wakes : List (System.FilePath × Json) := []
  for other in ← states ".specify/workflows/runs" do
    if (← Driver.resolved other.1.toString) != here && get other.2 "workflow_id" == .str "coordinate-workstream"
        && get other.2 "status" != .str "running" && workstream (text (get (get other.2 "inputs") "work_unit")) == unit then wakes := wakes ++ [other]
  let recent := (newest "created_at" wakes).takeWhile fun wake => !redesigned wake.2
  let still ← match recent with
    | latest :: prior :: _ => repeats latest prior
    | _ => pure false
  let keys := stuck (recent.map fun wake => measured wake.2) ++ (if still then ["result"] else [])
  let report := if keys.isEmpty then "" else
    "The last two wakes of this workstream recorded the same unmet outcome for " ++ ", ".intercalate keys
      ++ ". That is a violation of the coordination procedure. This wake takes the workflow-design route for the coordination procedure itself.\n\n"
  let report := if still then report ++ "Neither of the two wakes was fulfilled, and the later one has no new 'Evidence' or 'Recovery' line in work.md that a reader can check.\n\n" else report
  return Json.mkObj [("stuck", .bool !keys.isEmpty), ("keys", named keys), ("report", .str report)]
where
  repeats (latest prior : System.FilePath × Json) : IO Bool := do return idle (← results latest) (← results prior)

def failuresOf (lines : List (List String)) (faults : List String) : List String :=
  if lines.isEmpty then ["work.md has no Evidence line"] else faults

theorem established_evidence {lines : List (List String)} {faults : List String}
    (ok : (failuresOf lines faults).isEmpty = true) : lines ≠ [] ∧ faults = [] := by
  unfold failuresOf at ok
  by_cases none : lines.isEmpty
  · simp [none] at ok
  · exact ⟨by simpa using none, by simpa [none] using ok⟩

def verdict (lines : List (List String)) (faults : List String) : Json :=
  let failures := failuresOf lines faults
  let reason := if failures.isEmpty then "" else
    "Fulfilled was not established: " ++ "; ".intercalate failures
      ++ ". Continue the work or record authoritative evidence, then verify again. "
  Json.mkObj [("established", .bool failures.isEmpty), ("reason", .str reason),
    ("evidence", named (lines.map fun fields => " ".intercalate (fields.drop 1)))]

def fulfilled (run : String) : IO Json := do
  let directory := record run
  let start ← began (← parsed (directory / "state.json"))
  let lines := ((linesOf (← IO.FS.readFile (directory / "work.md"))).filter (·.startsWith "Evidence ")).map words
  let here ← Driver.resolved directory.toString
  let mut faults : List String := []
  for fields in lines do
    if let some fault ← evidenceFault here start fields then faults := faults ++ [fault]
  return verdict lines faults

def command : List String → IO Json
  | ["portfolio", unit, run] => portfolio unit run
  | ["existing", run] => existing run
  | ["usable", run] => usable run
  | ["outcome", run] => outcome run
  | ["capacity", run] => capacity run
  | ["uptake", run] => uptake run
  | ["fulfilled", run] => fulfilled run
  | _ => refused "usage: flow coordinate portfolio UNIT RUN | existing RUN | usable RUN | outcome RUN | capacity RUN | uptake RUN | fulfilled RUN"

def main (arguments : List String) : IO UInt32 := do
  try
    IO.println (← command arguments).compress
    return 0
  catch error =>
    IO.eprintln error
    return 1

end OpenMath.Coordinate
