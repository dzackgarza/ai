import Successor
import SpeckitBase
import Ordered
import Turn
import Plan

open Lean
open OpenMath.Wire
open OpenMath.Contract

namespace OpenMath.Speckit

open OpenMath.Proof (refused halt Native runState runDirectory)

structure Unit3 where
  feature : String
  tasks : String
  artifact : Option String

def featureUnit (value : String) : Option Unit3 :=
  match value.splitOn ":" with
  | feature :: tasks :: rest =>
    let artifact := ":".intercalate rest
    if feature.startsWith "specs/" && feature.length > 6 && (tasks.splitOn ",").all taskId
        && (rest.isEmpty || (!artifact.isEmpty && !artifact.contains '\n')) then
      some { feature, tasks, artifact := if rest.isEmpty then none else some artifact }
    else none
  | _ => none

def invalid (reason : String) : IO α := throw (IO.userError ("\x01" ++ reason))

def invalidOf (problem : IO.Error) : Option String := Stage.after "\x01" (toString problem)

def refusable : List String := ["research-task", "research-plan"] ++ Table.prose

def needed (record : Json) (key : String) : IO Json :=
  match record.getObjVal? key with
  | .ok value => pure value
  | .error _ => refused s!"'{key}'"

def unitScope (inputs : Json) : IO (String × String) := do
  let parsed := featureUnit (text (← needed inputs "work_unit"))
  let feature := text (get inputs "feature_directory")
  let tasks := text (get inputs "task_ids")
  return (if feature.isEmpty then (parsed.map (·.feature)).getD "" else feature,
          if tasks.isEmpty then (parsed.map (·.tasks)).getD "" else tasks)

structure Start where
  workflow : String
  unit : String
  feature : Option String := none
  tasks : Option String := none
  revision : Option String := none
  domain : Option String := none
  authority : Option String := none
  supersede : Option String := none
  statement : Option String := none

def startBinding (workflow : String) (revision domain authority supersede statement : Option String) : Json :=
  Json.mkObj [("workflow", .str workflow), ("plan_revision", .str (revision.getD "")), ("domain", .str (domain.getD "")),
    ("authority", .str (authority.getD "")), ("supersede", .str (supersede.getD "")),
    ("statement_run", .str (statement.getD ""))]

partial def spaced (width depth : Nat) : Json → String
  | .arr items =>
    if items.isEmpty then "[]" else
    let pad := String.ofList (List.replicate (width * (depth + 1)) ' ')
    let close := String.ofList (List.replicate (width * depth) ' ')
    "[\n" ++ ",\n".intercalate (items.toList.map fun item => pad ++ spaced width (depth + 1) item) ++ "\n" ++ close ++ "]"
  | .obj fields =>
    if fields.isEmpty then "{}" else
    let pad := String.ofList (List.replicate (width * (depth + 1)) ' ')
    let close := String.ofList (List.replicate (width * depth) ' ')
    "{\n" ++ ",\n".intercalate (fields.toList.map fun (key, value) =>
      pad ++ (Json.str key).compress ++ ": " ++ spaced width (depth + 1) value) ++ "\n" ++ close ++ "}"
  | value => value.compress

def commonDirectory (directory : Option String := none) : IO String := do
  let found ← IO.Process.output { cmd := "git", args := #["rev-parse", "--path-format=absolute", "--git-common-dir"], cwd := directory.map fun path => (path : System.FilePath) }
  if found.exitCode != 0 then
    refused "Command 'git rev-parse --path-format=absolute --git-common-dir' returned non-zero exit status."
  return Orchestrator.strip found.stdout

def ancestors (path : String) : List String :=
  let parts := (path.splitOn "/").filter (· != "")
  (List.range parts.length).map fun count => "/" ++ "/".intercalate (parts.take count)

def indexRoot : IO String := do
  let root := Stage.parentOf (← commonDirectory)
  for parent in ancestors root do
    if ← System.FilePath.isDir (parent ++ "/.specify") then return parent
  return root

def privateFile (root common name : String) : IO System.FilePath := do
  let path : System.FilePath := (root : System.FilePath) / ".specify/workflows" / name
  IO.FS.createDirAll (root ++ "/.specify/workflows")
  let ignored ← IO.Process.spawn { cmd := "git", args := #["check-ignore", "-q", path.toString], cwd := some root }
  if (← ignored.wait) != 0 then
    let exclude ← IO.FS.Handle.mk ((common : System.FilePath) / "info/exclude") .append
    exclude.putStr s!"\n/.specify/workflows/{name}\n"
    exclude.flush
  return path

def now : IO String := Driver.moment "+%Y-%m-%dT%H:%M:%S+00:00" #["-u"]

def recordRefusal (start : Start) (reason : String) : IO Unit := do
  let identity ← workIdentity start.unit
  if !refusable.contains start.workflow then return
  let scope := match start.feature.bind Stage.filled, featureUnit identity with
    | some feature, _ => some (Json.str feature, (start.tasks.map Json.str).getD .null)
    | none, some parsed => some (Json.str parsed.feature, Json.str parsed.tasks)
    | none, none => none
  let some (feature, tasks) := scope | return
  let path ← privateFile (← IO.currentDir).toString (← commonDirectory) "refused.json"
  let known ← if ← Stage.isFile path then IO.ofExcept (Json.parse (← IO.FS.readFile path)) else pure (Json.mkObj [])
  let entry := Json.mkObj [("workflow", .str start.workflow), ("feature", feature), ("tasks", tasks),
    ("binding", startBinding start.workflow start.revision start.domain start.authority start.supersede start.statement),
    ("reason", .str reason), ("time", .str (← now))]
  IO.FS.writeFile path (spaced 1 0 (known.mergeObj (Json.mkObj [(identity, entry)])) ++ "\n")

def handoverLimit : Nat := Successor.limit

def assignmentLine (holder : String) : String :=
  s!"The orchestration cycle hands this run to {holder}. Do the pending stage now, without a confirmation from anyone, and " ++
  "advance it. No one reads a reply in chat. When the stage needs a decision or an action that you cannot take, record " ++
  "that on the run with speckit-flow block and stop."

def stamped (path : System.FilePath) : IO (Int × Nat) := do
  let modified := (← path.metadata).modified
  return (modified.sec, modified.nsec.toNat)

def later (a b : Int × Nat) : Bool := a.1 > b.1 || (a.1 == b.1 && a.2 ≥ b.2)

def counted (path : System.FilePath) : IO Nat := do
  match (Orchestrator.strip (← IO.FS.readFile path)).toNat? with
  | some count => return count
  | none => refused s!"invalid literal for int() with base 10 in {path}"

def handovers (directory : System.FilePath) : IO Nat := do
  let handed := directory / "handed"
  if !(← Stage.isFile handed) then return 0
  if later (← stamped handed) (← stamped (directory / "state.json")) then counted handed else return 0

def repeatsFailure (directory : System.FilePath) : IO Bool := do
  let repeats := directory / "failed-resumes"
  if ← Stage.isFile repeats then return (← counted repeats) ≥ handoverLimit else return false

def stepName (step : String) : String :=
  match step.splitOn ":" with
  | [_, name, _] => name
  | _ => step

def parentRun (entry : Json) : String :=
  let stated := text (get entry "parent_run_id")
  if !stated.isEmpty then stated else
  let workflow := text (get entry "workflow")
  let parts := ((Stage.normal (text (get entry "request"))).splitOn "/").filter (· != "")
  let reviewed := if workflow == "review" && parts.length ≥ 3 && parts.getD (parts.length - 2) "" == "reviews" then
      some (parts.getD (parts.length - 3) "") else none
  match reviewed with
  | some found => found
  | none =>
    if workflow != "statement-construction" then "" else
    match (text (get entry "work_unit")).splitOn ":" with
    | ["construction", parent, module, name] => if parent.isEmpty || module.isEmpty || name.isEmpty then "" else parent
    | _ => ""

def retiredMathematicalTask (state : Json) : IO Bool := do
  if get state "workflow_id" != .str "research-task" then return false
  let run := text (get state "run_id")
  if !Proof.domains.contains (text (get (← runInputs run) "domain")) then return false
  return !Reap.has (get (← definition run) "inputs") "statement_run"

def stepIds (steps : Json) : List String := (rows steps).map fun step => text (get step "id")

def legacyStatement (state inputs : Json) : IO Bool := do
  if get state "workflow_id" != .str "research-plan" || !Proof.domains.contains (text (get inputs "domain")) then
    return false
  let run := text (get state "run_id")
  let directory ← runDirectory run
  if truthy (get inputs "block_reason") || (← (directory / "block").pathExists)
      || ["running", "pending"].contains (text (get state "status")) then return false
  if !(← Stage.isFile (directory / "workflow.yml")) then return false
  let steps ← match ← (definition run).toBaseIO with
    | .ok found => match found.getObjVal? "steps" with
      | .ok listed => pure listed
      | .error _ => return false
    | .error _ => return false
  let route := ((rows steps).find? fun step => get step "id" == .str "mathematical-statement-route").getD (Json.mkObj [])
  let body := get route "then"
  if stepIds body != ["capture-mathematical-plan", "bind-lean-statement", "statement-fidelity",
      "require-reviewed-statement", "publish-statement", "verify-statement-publication"] then return false
  return stepIds (get ((rows body).getD 2 .null) "steps") == ["formalize-statement", "retain-statement-request",
    "check-lean-statement", "check-premises", "prepare-statement-review", "await-statement-review", "review-statement"]

def retirement (state inputs : Json) : IO (Option String) := do
  if retired.contains (text (get state "workflow_id")) then
    return some ("This obsolete workflow is preserved as historical evidence. "
      ++ "Use the authorized successor with its exact task binding.")
  if ← legacyStatement state inputs then
    return some "This statement run lacks proof assignment. Use its authorized statement successor."
  if ← retiredMathematicalTask state then
    return some ("This mathematical task has a retired planning-return route. Start its authorized one-way successor "
      ++ "with a completed statement workflow; do not resume it.")
  if get state "workflow_id" == .str "openmath-orchestrator" && !Reap.has inputs "answer_result" then
    return some s!"This cycle uses an earlier graph; preserve it and start its successor with {String.ofList ['-', '-']}supersede."
  return none

def retiredGraph (state inputs : Json) : IO Bool := return (← retirement state inputs).isSome

def isoTime (seconds : Int) : IO String :=
  Driver.moment "+%Y-%m-%dT%H:%M:%S+00:00" #["-u", "-d", s!"@{seconds}"]

def idleSince (budget : Json) : IO (List (String × Json)) := do
  let some since := (Stage.Clock.read budget).idleSince | return []
  return [("idle_since", .str (← isoTime (since / 1000)))]

/-- Only these steps consume prepared reviews. A completed review can refer to
    a checkout that has since been retired. -/
def reviewSteps (status name : String) (state : Json) : List (String × Json) :=
  if status == "failed" || name.startsWith "await-" then entries (get state "step_results") else []

theorem review_steps_irrelevant (status name : String) (normal : status ≠ "failed")
    (other : name.startsWith "await-" = false) (a b : Json) :
    reviewSteps status name a = reviewSteps status name b := by
  simp [reviewSteps, normal, other]

def lane (state : Json) (reviews : List (String × String)) : IO Json := do
  let inputs ← needed state "inputs"
  let run := text (← needed state "run_id")
  let workflow := text (← needed state "workflow_id")
  let status := text (← needed state "status")
  let step := text (get state "current_step_id")
  let name := stepName step
  let (feature, tasks) ← unitScope inputs
  let directory : System.FilePath := (".specify/workflows/runs" : System.FilePath) / run
  let mut entry : List (String × Json) := [("run_id", .str run), ("workflow", .str workflow),
    ("work_unit", get inputs "work_unit"), ("tasks", .str tasks), ("feature", .str feature), ("status", .str status),
    ("step", .str step)]
  let parent := parentRun (Json.mkObj (entry ++ [("request", .str (text (get inputs "request"))),
    ("parent_run_id", get inputs "parent_run")]))
  if !parent.isEmpty then entry := entry ++ [("parent_run_id", .str parent)]
  entry := entry ++ [("updated", .str (← isoTime (← stamped (directory / "state.json")).1))]
  if let some binding ← Stage.load (directory / "binding.json") then
    entry := entry ++ (← idleSince (get binding "budget"))
  let mut handed := 0
  if ← Stage.isFile (directory / "holder") then
    handed ← handovers directory
    entry := entry ++ [("holder", .str (Orchestrator.strip (← IO.FS.readFile (directory / "holder")))),
      ("handed", toJson handed)]
  if workflow == "review" then entry := entry ++ [("request", ← needed inputs "request")]
  if ← retiredGraph state inputs then return Json.mkObj (entry ++ [("state", .str "retired_workflow")])
  let block ← if ← Stage.isFile (directory / "block") then pure (Orchestrator.strip (← IO.FS.readFile (directory / "block")))
    else pure (text (get inputs "block_reason"))
  if !block.isEmpty then entry := entry ++ [("block", .str block)]
  let mut request : Option (String × (Int × Nat)) := none
  for (key, result) in reviewSteps status name state do
    let named := stepName key
    if named.startsWith "prepare-" && named.endsWith "-review" && get result "status" == .str "completed" then
      let prepared := text (← needed (← needed (← needed result "output") "data") "directory")
      let time ← (stamped ((prepared : System.FilePath) / "request.json")).toBaseIO
      let .ok time := time | do
        let reason := s!"Review request unavailable for {key} in run {run}"
        return (Json.mkObj entry).mergeObj (Json.mkObj [("state",.str "blocked"),("block",.str reason)])
      if request.all fun best => !later best.2 time then request := some (prepared, time)
  let mut condition := "paused"
  let verdict ← match request with
    | some (path, _) => Stage.isFile ((path : System.FilePath) / "verdict.json")
    | none => pure false
  if let some (path, _) := request then
    if !verdict then
      entry := (entry.filter (·.1 != "request")) ++ [("request", .str path)]
      condition := "review_" ++ ((reviews.lookup (← Driver.resolved path)).getD "pending")
    else if name.startsWith "await-" && status != "failed" then
      entry := (entry.filter (·.1 != "request")) ++ [("request", .str path)]
      condition := "review_issued"
  if condition == "paused" then
    if !block.isEmpty then condition := "blocked"
    else if status == "failed" then
      condition ← if name == "proposition-not-settled-failure" then pure "unsettled"
        else if exhaustionSteps.contains name then pure "exhausted"
        else if ← repeatsFailure directory then pure "stuck"
        else pure "failed"
  if ["paused", "review_issued"].contains condition && handed ≥ handoverLimit then condition := "stalled"
  return Json.mkObj (entry ++ [("state", .str condition)])

partial def publishedRevisions : Json → List String
  | .obj fields => fields.toList.flatMap fun (key, item) =>
    match key, item with
    | "published", .str revision => [revision]
    | _, other => publishedRevisions other
  | .arr items => items.toList.flatMap publishedRevisions
  | _ => []

def deliveryRevisions (directory : System.FilePath) (state : Json) : IO (List String) := do
  let mut revisions : List String := []
  let ledger := directory / "units.jsonl"
  if ← Stage.isFile ledger then
    for line in Stage.lines (← IO.FS.readFile ledger) do
      if (Orchestrator.strip line).isEmpty then continue
      match Json.parse line with
      | .ok row => revisions := revisions ++ [text (get row "sha")]
      | .error _ => revisions := revisions ++ [""]
  return revisions ++ publishedRevisions (get state "step_results")

def quiet (arguments : List String) (directory : Option String := none) : IO IO.Process.Output :=
  IO.Process.output { cmd := "git", args := arguments.toArray, cwd := directory.map fun path => (path : System.FilePath) }

def runRecords (runs : System.FilePath) : IO (List System.FilePath) := do
  if !(← runs.isDir) then return []
  let names := ((← runs.readDir).toList.map (·.fileName)).mergeSort fun a b => !decide (b < a)
  let mut found : List System.FilePath := []
  for name in names do
    if ← Stage.isFile (runs / name / "state.json") then found := found ++ [runs / name / "state.json"]
  return found

def nativeMainReclaimReason (worktree : String) : IO (Option String) := do
  let some remote ← destinationRemote | return none
  let runs : System.FilePath := (worktree : System.FilePath) / ".specify/workflows/runs"
  if !(← runs.isDir) then return none
  let mut required : List String := []
  let mut governed := false
  for record in ← runRecords runs do
    let state ← IO.ofExcept (Json.parse (← IO.FS.readFile record))
    if get state "status" != .str "completed" then continue
    let directory := record.parent.getD "."
    let frozen := directory / "workflow.yml"
    let revisions ← deliveryRevisions directory state
    let native ← if ← Stage.isFile frozen then Stage.nativeSteps frozen else pure false
    if !revisions.isEmpty || native then
      governed := true
      required := required ++ revisions
  if !governed then return none
  let head := Orchestrator.strip (← quiet ["-C", worktree, "rev-parse", "HEAD"]).stdout
  let revisions := Stage.unique (head :: required)
  for revision in revisions do
    if !Stage.hex40 revision || (← quiet ["-C", worktree, "cat-file", "-e", revision ++ "^{commit}"]).exitCode != 0 then
      return some "a required delivery revision is unresolved"
  if (← quiet ["-C", worktree, "fetch", "--no-tags", remote, "refs/heads/main"]).exitCode != 0 then
    return some "fetching the owned native main failed"
  let main := Orchestrator.strip (← quiet ["-C", worktree, "rev-parse", "FETCH_HEAD"]).stdout
  if !Stage.hex40 main then return some "a required delivery revision is unresolved"
  for revision in revisions do
    if (← quiet ["-C", worktree, "merge-base", "--is-ancestor", revision, main]).exitCode != 0 then
      return some "its delivered revisions are not on the fetched native main"
  return some ""

def below (root path : String) : Bool := path == root || path.startsWith (root ++ "/")

def recordPath (path : String) : Bool :=
  match (path.splitOn "/").reverse with
  | "state.json" :: _ :: "runs" :: "workflows" :: ".specify" :: _ => true
  | _ => false

def smallest (rows : List (List String)) : Option (List String) :=
  rows.foldl (fun best row => match best with
    | none => some row
    | some found => if row < found then some row else some found) none

def held (worktree : String) : IO String := do
  if below worktree (← IO.currentDir).toString then return "this command runs in it"
  let listed ← IO.Process.output { cmd := "find", args := #[worktree, "-name", "state.json", "-path", "*/.specify/workflows/runs/*/state.json"] }
  let records := ((Stage.outputLines listed.stdout).filter recordPath).mergeSort fun a b => !decide (b < a)
  let mut required : List (List String) := []
  let mut released : List (List String) := []
  for record in records do
    let state ← IO.ofExcept (Json.parse (← IO.FS.readFile record))
    let status := text (← needed state "status")
    if status != "completed" then return s!"run {text (get state "run_id")} is {status}"
    let source := get state "inputs"
    let workflow := text (get state "workflow_id")
    if !["research-plan", "research-task"].contains workflow || !Proof.domains.contains (text (get source "domain")) then
      continue
    let scope := [Stage.parentOf (Stage.parentOf record), text (← needed source "feature_directory"),
      text (← needed source "task_ids"), text (get source "domain")]
    if workflow == "research-plan" then
      let revision := text (← needed source "plan_revision")
      required := required ++ [scope ++ [revision, text (get state "run_id")]]
      if truthy (get source "supersedes") then released := released ++ [scope ++ [revision, text (get source "supersedes")]]
    else if truthy (get source "statement_run") then
      released := released ++ [scope ++ [text (← needed source "plan_revision"), text (get source "statement_run")]]
  if let some pending := smallest (required.filter fun row => !released.contains row) then
    return s!"statement {pending.getLastD ""} is retained for its proof"
  if !(Orchestrator.strip (← Proof.capture worktree "git" ["status", "--porcelain"])).isEmpty then
    return "it has uncommitted or untracked files"
  if let some governed ← nativeMainReclaimReason worktree then return governed
  if (Orchestrator.strip (← Proof.capture worktree "git" ["branch", "-r", "--contains", "HEAD"])).isEmpty then
    return "its HEAD is on no remote branch"
  return ""

def worktrees (directory : Option String := none) : IO (List String) := do
  let listed ← quiet ["worktree", "list", "--porcelain", "-z"] directory
  if listed.exitCode != 0 then refused "Command 'git worktree list --porcelain -z' returned non-zero exit status."
  return (listed.stdout.splitOn "\x00").filterMap (Stage.after "worktree ")

def reclaim : IO Json := do
  let root ← indexRoot
  let common ← commonDirectory
  if (← quiet ["worktree", "prune"]).exitCode != 0 then
    refused "Command 'git worktree prune' returned non-zero exit status."
  let mut removed : List String := []
  let mut kept : List Json := []
  let time ← now
  for worktree in (← worktrees).drop 1 do
    let mut reason ← held worktree
    if reason.isEmpty then reason := Orchestrator.strip (← quiet ["worktree", "remove", worktree]).stderr
    if reason.isEmpty then removed := removed ++ [worktree]
    else kept := kept ++ [Json.mkObj [("path", .str worktree), ("reason", .str reason)]]
  let free := Orchestrator.strip (← IO.Process.output { cmd := "df", args := #["--output=avail", "-B1", root] }).stdout
  let bytes := (((free.splitOn "\n").getLastD "").trimAscii.toString.toNat?).getD 0
  let report := Json.mkObj [("time", .str time), ("removed", toJson removed), ("kept", .arr kept.toArray),
    ("free_bytes", toJson bytes)]
  IO.FS.writeFile (← privateFile root common "reclaim.json") (spaced 1 0 report ++ "\n")
  return report

def researchBinding (state : Json) : IO Json := do
  let inputs ← needed state "inputs"
  let workflow := text (get state "workflow_id")
  let domain := text (← needed inputs "domain")
  let optional := fun (key : String) => Json.str (text (get inputs key))
  let mut record : List (String × Json) := [("run_id", get state "run_id"), ("workflow", .str workflow),
    ("feature", ← needed inputs "feature_directory"), ("tasks", optional "task_ids"), ("domain", .str domain),
    ("supersedes", optional "supersedes"), ("plan_revision", optional "plan_revision"), ("status", get state "status")]
  if workflow == "research-plan" && Proof.domains.contains domain then
    record := record ++ (["work_unit", "lean_project", "statement_module", "proposition"].map fun key => (key, optional key))
      ++ [("authority", optional "plan_authority")]
    if get (get (get state "step_results") "record-proof-assignment") "status" == .str "completed" then
      let read : IO Json := do Proof.recordedAssignment (← IO.ofExcept (Proof.native state))
      match ← read.toBaseIO with
      | .ok found => record := record ++ entries found
      | .error problem => record := record ++ [("assignment_error", .str (toString problem))]
    else if get state "status" == .str "completed" then
      if ← legacyStatement state inputs then record := record ++ [("legacy_statement", .bool true)]
  return Json.mkObj record

def correctionExact (order : Json) (workflow unit predecessor : String) : Bool :=
  match featureUnit unit with
  | some { feature, tasks, artifact := some _ } =>
    let admission := get order "admission"
    let route := get order "route"
    let assignment := get order "assignment"
    let evidence := Json.str s!".specify/workflows/runs/{predecessor}/state.json"
    Table.prose.contains workflow
      && get admission "kind" == .str "accepted-independent-assessment" && get admission "review_status" == .str "completed"
      && (rows (get admission "evidence")).contains evidence && (rows (get order "evidence")).contains evidence
      && get route "kind" == .str "start" && get route "work_unit" == .str unit && get route "workflow" == .str workflow
      && get assignment "feature" == .str feature && Reap.names (get assignment "tasks") == tasks.splitOn ","
  | _ => false

theorem correction_names_artifact {order : Json} {workflow unit predecessor : String}
    (exact : correctionExact order workflow unit predecessor = true) :
    ∃ parsed, featureUnit unit = some parsed ∧ parsed.artifact.isSome = true := by
  unfold correctionExact at exact
  split at exact
  · rename_i feature tasks artifact found
    exact ⟨_, found, rfl⟩
  · exact absurd exact (by simp)

def authorizesCorrection (order : Json) (workflow unit predecessor : String) : IO Bool := do
  if !correctionExact order workflow unit predecessor then return false
  let some parsed := featureUnit unit | return false
  let tasks := parsed.tasks.splitOn ","
  Stage.matching (← Stage.here) order
    { workflow, identity := unit, feature := some parsed.feature, tasks, run := none }
    (← Stage.derivedIssue unit (some parsed.feature)) none

def orderedHead (pairs : List (String × Bool)) : IO (Option String) :=
  match Ordered.orderedHead pairs with
  | .ok head => pure head
  | .error problem => invalid problem

def artifactHead (artifacts : List String) (bindings : Json) (feature task : String) :
    IO (Option String × Option Json) := do
  let mut records : List Json := []
  for (path, listed) in entries bindings do
    for row in rows listed do
      if text (← needed row "feature") == feature && text (← needed row "tasks") == task
          && Table.prose.contains (text (← needed row "workflow")) then
        records := records ++ [row.mergeObj (Json.mkObj [("checkout", .str path)])]
  let key := fun (row : Json) (name : String) => (text (get row "checkout"), text (get row name))
  let replaced := (records.filter fun row => truthy (get row "supersedes")).map fun row => key row "supersedes"
  let live := records.filter fun row => !replaced.contains (key row "run_id")
  let completed := fun (row : Json) => get row "status" == .str "completed"
  let corrections := (live.filter fun row => truthy (get row "correction") && completed row).map fun row =>
    (text (get row "artifact"), row)
  let done := (live.filter fun row => completed row && !truthy (get row "correction")).map fun row => text (get row "artifact")
  let accepted := (records.filter completed).map fun row => text (get row "artifact")
  let pending ← orderedHead (artifacts.map fun path => (path, accepted.contains path))
  let reopened := (artifacts.filter fun path => accepted.contains path && !done.contains path).map fun path => (path, false)
  for (path, _) in corrections do
    if !artifacts.contains path || (live.filter fun row => get row "artifact" == .str path).length != 1 then
      invalid s!"Conflicting owners for correction of {feature}:{task}:{path}"
  let artifact := (← orderedHead reopened).orElse fun _ => pending
  return (artifact, artifact.bind fun path => (corrections.reverse.lookup path))

def relative (path root : String) : String :=
  let target := (path.splitOn "/").filter (· != "")
  let base := (root.splitOn "/").filter (· != "")
  let rec shared : List String → List String → Nat
    | a :: rest, b :: more => if a == b then shared rest more + 1 else 0
    | _, _ => 0
  let same := shared target base
  let parts := List.replicate (base.length - same) ".." ++ target.drop same
  if parts.isEmpty then "." else "/".intercalate parts

def publishLanes : IO Unit := do
  let root ← indexRoot
  let common ← commonDirectory (some root)
  let mut states : List Json := []
  let checkout ← IO.FS.realPath (← IO.currentDir)
  for record in ← runRecords ".specify/workflows/runs" do
    if (← IO.FS.realPath record) != checkout / record then continue
    states := states ++ [← IO.ofExcept (Json.parse (← IO.FS.readFile record))]
  let superseded := states.filterMap fun state => match get (get state "inputs") "supersedes" with
    | .str run => some run
    | _ => none
  let mut reviews : List (String × String) := []
  for state in states do
    if get state "workflow_id" == .str "review" && get state "status" != .str "completed" then
      let request ← Driver.resolved (text (← needed (get state "inputs") "request"))
      reviews := (reviews.filter (·.1 != request))
        ++ [(request, if get state "status" == .str "failed" then "failed" else "running")]
  let parents := (states.filter fun state => get state "workflow_id" == .str "research-plan").map fun state =>
    (text (get state "run_id"), state)
  let mut runs : List Json := []
  for state in states do
    if get state "status" != .str "completed" && !superseded.contains (text (get state "run_id"))
        && shared (text (get state "workflow_id")) && !Proof.rejectedSelfReference state parents then
      runs := runs ++ [← lane state reviews]
  let gone := (runs.filter fun entry => get entry "state" == .str "retired_workflow").map fun entry => text (get entry "run_id")
  runs := runs.map fun entry =>
    if get entry "workflow" == .str "review" && gone.contains (parentRun entry) then
      entry.mergeObj (Json.mkObj [("state", .str "retired_workflow")])
    else entry
  let mut bindings : List Json := []
  for state in states do
    if ["research-task", "research-plan"].contains (text (get state "workflow_id"))
        && truthy (get (get state "inputs") "feature_directory") then
      bindings := bindings ++ [← researchBinding state]
  let mut commissions : List Json := []
  for state in states do
    let run := text (get state "run_id")
    if get state "workflow_id" == .str investigationWorkflow && !["completed", "aborted"].contains (text (get state "status"))
        && !superseded.contains run then
      if let some closed ← sealedCommission (← runDirectory run) then commissions := commissions ++ [closed]
  for state in states do
    let unit := text (← needed (get state "inputs") "work_unit")
    let workflow := text (get state "workflow_id")
    match featureUnit unit with
    | some { feature, tasks, artifact := some artifact } =>
      if Table.prose.contains workflow then
        let run := text (get state "run_id")
        let mut entry := [("run_id", Json.str run), ("workflow", .str workflow), ("feature", .str feature),
          ("tasks", .str tasks), ("artifact", .str artifact), ("status", get state "status"),
          ("supersedes", .str (text (get (get state "inputs") "supersedes")))]
        if get state "status" == .str "completed" && !superseded.contains run then
          for closed in commissions do
            if ← authorizesCorrection (get closed "commission") workflow unit run then
              entry := entry ++ [("correction", get closed "sha256")]
              break
        bindings := bindings ++ [Json.mkObj entry]
    | _ => pure ()
  let refusedPath : System.FilePath := ".specify/workflows/refused.json"
  let refusals ← if ← Stage.isFile refusedPath then IO.ofExcept (Json.parse (← IO.FS.readFile refusedPath))
    else pure (Json.mkObj [])
  for (identity, refusal) in entries refusals do
    let time := (← Driver.epoch (text (← needed refusal "time"))).getD 0
    let mut started := false
    for state in states do
      if get (get state "inputs") "work_unit" == .str identity then
        if ((← Driver.epoch (text (← needed state "created_at"))).getD 0) ≥ time then started := true
    if started then continue
    runs := runs ++ [Json.mkObj [("run_id", .null), ("workflow", get refusal "workflow"), ("work_unit", .str identity),
      ("tasks", get refusal "tasks"), ("feature", get refusal "feature"), ("status", .str "refused"), ("step", .str ""),
      ("state", .str "blocked"), ("block", get refusal "reason"), ("binding", get refusal "binding"),
      ("updated", get refusal "time")]]
  let slug := (← Stage.originSlug).getD ""
  let dbRuns ← OpenMath.Plan.queryActiveRuns slug
  let allRuns := runs ++ dbRuns
  let handle ← IO.FS.Handle.mk ((common : System.FilePath) / "speckit-lanes.lock") .append
  handle.lock
  let here := relative (← IO.currentDir).toString root
  for (name, value) in [("lanes.json", allRuns), ("bindings.json", bindings)] do
    let index ← privateFile root common name
    let published ← if ← Stage.isFile index then IO.ofExcept (Json.parse (← IO.FS.readFile index)) else pure (Json.mkObj [])
    let mut kept : List (String × Json) := []
    for (place, listed) in entries published do
      if place != here && (← System.FilePath.isDir (root ++ "/" ++ place ++ "/.specify/workflows/runs")) then
        kept := kept ++ [(place, listed)]
    IO.FS.writeFile index (spaced 1 0 (Json.mkObj (kept ++ [(here, .arr value.toArray)])) ++ "\n")
  handle.unlock

def locked (allocate : Bool) (start : Option Start) (body : IO α) : IO α := do
  let path : System.FilePath := ".specify/workflows"
  if !(← path.pathExists) then IO.FS.createDir path
  if (← path.symlinkMetadata).type == .symlink then refused "Refusing a symlinked workflow directory."
  let handle ← IO.FS.Handle.mk (path / ".owner-sdd.lock") .append
  handle.lock
  let common ← if allocate then
      let wide ← IO.FS.Handle.mk (((← commonDirectory) : System.FilePath) / "speckit-allocation.lock") .append
      wide.lock
      pure (some wide)
    else pure none
  let result ← (do
    let checkout ← IO.FS.realPath (← IO.currentDir)
    for record in ← runRecords Stage.runs do
      if (← IO.FS.realPath record) == checkout / record then
        if let some run := record.parent.bind (·.fileName) then Stage.Clock.observe run
    body).toBaseIO
  if let .error problem := result then
    if let some stated := start then
      let message := toString problem
      if !message.startsWith "\x00" && !message.startsWith "\x01" then recordRefusal stated message
  let published ← publishLanes.toBaseIO
  if let some wide := common then wide.unlock
  handle.unlock
  match result, published with
  | .error problem, _ => throw problem
  | .ok _, .error problem => throw problem
  | .ok value, .ok _ => return value

end OpenMath.Speckit
