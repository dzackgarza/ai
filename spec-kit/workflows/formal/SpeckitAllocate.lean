import ResearchReview

open Lean
open OpenMath.Wire
open OpenMath.Contract

namespace OpenMath.Speckit

open OpenMath.Proof (refused halt runDirectory)

def featureNamed (feature : String) : Bool :=
  match Stage.after "specs/" feature with
  | some name => !name.isEmpty && !name.contains '/' && !name.contains ':'
  | none => false

def taskIds (value : String) : Bool := (value.splitOn ",").all taskId

def finishingSteps : List String :=
  ["complete-task", "complete-mathematical-task", "verify-completion", "verify-git-task-completion",
   "verify-external-task-completion", "converge", "audit-contribution", "deliver"]

def here : IO String := do return (← IO.currentDir).toString

def returnsToPlan (command step result : String) : Bool :=
  command == "receive" || command == "advance" && (result == "plan_defect"
    || ["await-result-review", "deliver-task", "await-delivery-review"].contains (stepName step))

def requireLocalOrder (workflow : String) (inputs : Json) (step : String := "")
    (heldAt : Option String := none) : IO Unit := do
  let (feature, scope) ← unitScope inputs
  if feature.isEmpty || scope.isEmpty || !(refusable ++ ["owner-sdd", "decompose"]).contains workflow then return
  if !featureNamed feature then refused s!"Invalid owning feature {feature}"
  let cwd ← here
  if workflow == "owner-sdd" then
    if let some raw ← shownAt cwd s!"{feature}/plan.json" then
      let binding := get inputs "structured_binding"
      let list ← if Reap.has binding "returned" then do
          let proposed := Orchestrator.strip (← IO.FS.readFile (feature ++ "/plan.json"))
          unless get binding "returned" == .str (← Orchestrator.sha256 proposed) do
            refused s!"{feature}/plan.json differs from the leased return"
          pure proposed
        else pure raw
      let plan ← IO.ofExcept (OpenMath.Plan.parseText list)
      let assigned := scope.splitOn ","
      let some unit := OpenMath.Plan.unitIdForTasks plan assigned
        | refused s!"{feature}:{scope} is not an exact committed unit"
      if binding != .null then
        if get binding "unit" != .str unit || !(← Stage.leaseCurrent (text (get inputs "native_run")) binding) then
          refused s!"{feature}:{scope} has no matching active lease"
        return
      let slug := (← Stage.originSlug).getD ""
      let some states ← OpenMath.Plan.queryTaskStates slug plan.feature
        | refused s!"Cannot read task states for {feature}"
      if assigned.all (fun tid => states.lookup tid == some true) &&
          (finishingSteps.contains (stepName step) || assigned.all (Reap.names (get inputs "landed")).contains) then return
      let some ready ← OpenMath.Plan.queryReadyUnits slug plan.feature
        | refused s!"Cannot read ready units for {feature}"
      unless ready.contains assigned do refused s!"{feature}:{scope} is not ready"
      return
  let some committed ← shownAt cwd s!"{feature}/tasks.md"
    | refused s!"{feature} has no committed task list. Reconcile the assigned plan."
  let mut listing := committed
  let mut tasks := scope.splitOn ","
  let mut candidate : Option String := none
  let returned := get inputs "returned"
  if truthy returned && !(← taskStates listing).any fun (task, _) => tasks.contains task then
    let working ← IO.FS.readFile ((feature : System.FilePath) / "tasks.md")
    let proposed := Stage.tick (Orchestrator.strip working) tasks " "
    let found ← match ← (Stage.returnedUnit (Orchestrator.strip listing) proposed).toBaseIO with
      | .ok found => pure found
      | .error problem => refused (toString problem)
    if (found.lookup "returned").getD .null != returned then
      refused s!"{feature}/tasks.md changed outside the returned unit {scope}"
    candidate := some proposed
    listing := proposed
  if truthy (get inputs "delivered") then
    let states ← taskStates listing
    if tasks.all fun task => states.lookup task == some true then
      let proposed := Stage.tick (Orchestrator.strip listing) tasks " "
      candidate := some proposed
      listing := proposed
  let boxes ← taskStates listing
  let landed := Stage.unique (tasks ++ Reap.names (get inputs "landed"))
  if (landed.any fun task => !tasks.contains task) && landed.all fun task => boxes.lookup task == some true then
    tasks := (boxes.map (·.1)).filter landed.contains
  let finishing := !step.isEmpty && (tasks.all fun task => boxes.lookup task == some true)
    && (finishingSteps.contains (stepName step)
      || (Reap.has inputs "landed" && (scope.splitOn ",").all (Reap.names (get inputs "landed")).contains))
  let current := listing
  let assigned := tasks
  let proposal := candidate
  let work : IO Unit := do
    let reason ← match heldAt, finishing with
      | some revision, true => do
        discard <| laneHead (← executionOrder feature current (shownAt cwd))
        unless ← Stage.ancestor revision "HEAD" do refused s!"The held commit {revision} is missing from HEAD."
        let read := fun path => Stage.git ["show", revision ++ ":" ++ path]
        let atLanding ← read s!"{feature}/tasks.md"
        let states ← taskStates atLanding
        unless assigned.all (fun task => states.lookup task == some true) do
          refused s!"The held commit {revision} did not finish {feature}:{scope}."
        assignmentError feature assigned atLanding (fun path => some <$> read path) true
      | _, _ => assignmentError feature assigned current (shownAt cwd) finishing
    if !reason.isEmpty then refused reason
    if finishing then return
    if grouped current then
      match ← (readyTasks cwd feature proposal).run with
      | .error fields => refused (text (get (Json.mkObj fields) "reason"))
      | .ok ready =>
        if !ready.contains scope then refused s!"Bind exactly one ready committed unit of {quotedList ready}"
    else if assigned.length != 1 then refused "An ungrouped task list authorizes exactly one task."
    else
      let missing ← unmetAfter current boxes (assigned.headD "")
      if !missing.isEmpty then refused s!"{feature}:{assigned.headD ""} requires {", ".intercalate missing}"
    if Table.prose.contains workflow then
      let some artifact := (featureUnit (text (get inputs "work_unit"))).bind (·.artifact)
        | refused "An artifact assignment requires its exact path."
      let plan := (← shownAt cwd s!"{feature}/plan.md").getD ""
      let some extensions := firstAt extensionsAt plan.toList | refused s!"No artifact extensions in {feature}/plan.md"
      let artifacts ← match ← (artifactRange cwd current scope extensions).run with
        | .ok found => pure found
        | .error fields => refused (text (get (Json.mkObj fields) "reason"))
      let path := ((← indexRoot) : System.FilePath) / ".specify/workflows/bindings.json"
      let records ← if ← path.pathExists then IO.ofExcept (Json.parse (← IO.FS.readFile path)) else pure (Json.mkObj [])
      let (first, correction) ← artifactHead artifacts records feature scope
      if let some fix := correction then
        if get inputs "supersedes" != get fix "run_id" then
          refused "Use the reviewed correction of this exact completed artifact."
      if some artifact != first then refused "The artifact is not the first unfinished path of the assigned task."
    let revision := text (get inputs "plan_revision")
    if !step.isEmpty && stepName step != "await-plan" && !truthy (get inputs "replanning")
        && !revision.isEmpty
        && ["research-task", "research-plan"].contains workflow then
      let refusal ← planCheck cwd feature revision (scope.splitOn ",")
      if !refusal.isEmpty then refused s!"Reconcile {feature}:{scope} with its approved plan. {refusal}"
  match ← work.toBaseIO with
  | .ok _ => return
  | .error problem =>
    match invalidOf problem with
    | some reason => refused s!"Reconcile {feature} with its planning owner. {reason}"
    | none => throw problem

def decompositionUnit (parent : String) : IO (Option (String × String)) := do
  let directory ← runDirectory parent
  let bindingPath := directory / "binding.json"
  if !(← Stage.isFile bindingPath) then
    let state ← IO.ofExcept (Json.parse (← IO.FS.readFile (directory / "state.json")))
    let route := get (get (get (get state "step_results") "intake") "output") "choice"
    if truthy (get (get state "inputs") "task_ids") || taskRoutes.contains (text route) then
      refused "Bind the first unfinished committed unit before requesting decomposition."
    let report := directory / "too-large-unit.md"
    if (Orchestrator.strip (← Driver.readText report)).isEmpty then
      refused s!"Record the failed work unit and its evidence in {report} before requesting decomposition."
    return none
  let bound ← IO.ofExcept (Json.parse (← IO.FS.readFile bindingPath))
  let feature := text (← needed bound "feature")
  let ids := ",".intercalate (Reap.names (← needed bound "tasks"))
  if !featureNamed feature || !taskIds ids then refused "The bound unit has no valid feature and task identifiers."
  let report := directory / s!"too-large-{ids}.md"
  if (Orchestrator.strip (← Driver.readText report)).isEmpty then
    refused s!"Record the failed unit and its evidence in {report} before requesting decomposition."
  let path := feature ++ "/tasks.md"
  let committed ← shownAt (← here) path
  let working ← if ← Stage.isFile path then pure (some (← IO.FS.readFile path)) else pure none
  if working.isNone || working != committed then
    refused s!"Reconcile the local task list with the committed unit in {path}."
  requireLocalOrder "decompose" (Json.mkObj [("work_unit", .str s!"{feature}:{ids}")])
  return some (feature, ids)

def requireRunOrder (initial : Json) (replanning : Bool := false) : IO Unit := do
  let mut state := initial
  let mut visited : List String := []
  for _ in [0:10000] do
    if ["completed", "aborted"].contains (text (← needed state "status")) then return
    let run := text (← needed state "run_id")
    if visited.contains run then refused "Cyclic parent chain in the native assignment."
    visited := run :: visited
    let mut inputs ← runInputs run
    let workflow := text (← needed state "workflow_id")
    if replanning && workflow == "research-task" then
      inputs := inputs.mergeObj (Json.mkObj [("replanning", .bool true)])
    let step := text (get state "current_step_id")
    let parts := step.splitOn ":"
    let mut heldAt : Option String := none
    if workflow == "owner-sdd" then
      if parts.contains "await-decomposition" then return
      if let some bound ← Stage.boundRecord run then
        if Reap.has bound "workflow_run_id" then
          inputs := inputs.mergeObj (Json.mkObj [("structured_binding", bound), ("native_run", .str run)])
        let delivered := parts.any Stage.deliveringSteps.contains
        inputs := inputs.mergeObj (Json.mkObj [("feature_directory", ← needed bound "feature"),
          ("task_ids", .str (",".intercalate (Reap.names (← needed bound "tasks")))),
          ("returned", .str (text (get bound "returned"))), ("delivered", .bool delivered)])
      else if truthy (get inputs "decompositions") then return
      let units ← Stage.landedUnits run
      if let some last := units.getLast? then
        let mut landed : List String := []
        for unit in units do
          landed := landed ++ Reap.names (← needed unit "tasks")
        inputs := inputs.mergeObj (Json.mkObj [("landed", toJson landed)])
        let push := get (get (← Stage.stateOf run) "step_results") "git-push-execute"
        if truthy (get (get (get push "output") "data") "held") then
          heldAt := some (text (← needed last "sha"))
    if workflow == "decompose" && parts.contains "git-push-write-tasks" then return
    if workflow == "owner-sdd" && parts.contains "git-push-execute" then return
    requireLocalOrder workflow inputs step heldAt
    let parent := parentRun (inputs.mergeObj (Json.mkObj [("workflow", .str workflow),
      ("parent_run_id", get inputs "parent_run")]))
    if parent.isEmpty then return
    state ← IO.ofExcept (Json.parse (← IO.FS.readFile ((← runDirectory parent) / "state.json")))

def issueHead (repository : String) : IO Json := do
  let tree ← IO.Process.output { cmd := "timeout", args := #["60", "itree", "tree", repository, "--json"] }
  if tree.exitCode != 0 then
    let err := Orchestrator.strip tree.stderr
    let out := Orchestrator.strip tree.stdout
    invalid (if !err.isEmpty then err else if !out.isEmpty then out else "Unable to read the ordered issue tree")
  let directory ← IO.FS.createTempDir
  let request := Json.mkObj [("tree", ← IO.ofExcept (Json.parse tree.stdout)), ("repository", .str repository)]
  let result ← (Tasks.answer directory request).toBaseIO
  IO.FS.removeDirAll directory
  match result with
  | .ok found => return found
  | .error problem =>
    let reason := toString problem
    invalid (if reason.isEmpty then "Unable to validate issue order" else reason)

def quotedMap (fields : List (String × Json)) : String :=
  "{" ++ ", ".intercalate (fields.map fun (key, value) => s!"'{key}': '{Driver.said value}'") ++ "}"

def prerequisiteDisk (unit : String) : Bool :=
  match Stage.after "prerequisite:" unit with
  | some rest => (rest.splitOn ":vm-disk:").length > 1 && !unit.contains '\n'
  | none => false

def observedOwned (stated : Json) : Owned :=
  { issue := get stated "issue", repository := ".", feature := text (get stated "feature"),
    taskList := text (get stated "task_list"), order := Reap.names (get stated "order"),
    selected := Stage.filled (text (get stated "selected")) }

def projectReadiness (repository : String) (project : Json) (observed : Json := .null) : IO Json := do
  let missing := (entries (get project "observation_errors")).filter fun (key, _) =>
    ["chats", "lanes", "bindings"].contains key
  if !missing.isEmpty then
    return Json.mkObj [("state", .str "no_index"), ("repair", .str "observation"),
      ("reason", .str s!"Restore and read the original provider observations for {repository}: {quotedMap missing}")]
  let lanes ← needed project "lanes"
  let bindings ← needed project "bindings"
  if lanes.isNull || bindings.isNull then
    return Json.mkObj [("state", .str "no_index"),
      ("reason", .str s!"the snapshot has no lanes or no bindings of {repository}")]
  let listed ← if Reap.has observed "next" then
      pure { exitCode := 0, stdout := (get observed "next").compress, stderr := "" }
    else IO.Process.output { cmd := "timeout", args := #["60", "itree", "next", repository, "--json"] }
  if listed.exitCode != 0 then
    let parts := [Orchestrator.strip listed.stderr, Orchestrator.strip listed.stdout].filter (· != "")
    let reason := if parts.isEmpty then s!"itree next {repository} exited {listed.exitCode} without a diagnostic"
      else "\n".intercalate parts
    return Json.mkObj [("state", .str "tree_error"), ("reason", .str reason)]
  let issue ← IO.ofExcept (Json.parse listed.stdout)
  let expected ← if Reap.has observed "head" then pure (get observed "head") else issueHead repository
  let url := if truthy issue then get issue "html_url" else .null
  if url != expected then
    return Json.mkObj ([("state", Json.str "not_ready"), ("repair", Json.str "planning"),
      ("reason", Json.str (s!"Reconcile the first unfinished issue {Driver.said expected} with itree next {Driver.said url}. " ++
        "Inspect blockers, pending closing PRs and issue ownership."))]
      ++ (if truthy expected then [("issue", expected)] else []))
  if !truthy issue then
    let outstanding := (allEntries lanes).any fun (_, row) =>
      get row "workflow" != .str "disk-repair"
        && !(get row "workflow" == .str "systemic-investigation" && prerequisiteDisk (text (get row "work_unit")))
    if outstanding then
      return Json.mkObj [("state", .str "not_ready"), ("repair", .str "planning"),
        ("reason", .str "itree next names no open work unit but outstanding runs remain")]
    return Json.mkObj [("state", .str "not_ready"), ("reason", .str "itree next names no open work unit")]
  let belongs := fun (found : Json) => do
    return (← workIdentity (text (← needed found "html_url")))
      == s!"{repository.toLower}#{Driver.said (← needed found "number")}"
  if !(← belongs issue) then
    return Json.mkObj [("state", .str "tree_error"), ("reason", .str s!"The selected issue does not belong to {repository}")]
  if let .str problem := get observed "owned_error" then invalid problem
  let owning : Deciding Owned := if Reap.has observed "owned" then pure (observedOwned (get observed "owned"))
    else owningFeature repository issue
  let owned ← match ← owning.run with
    | .ok found => pure found
    | .error fields =>
      return Json.mkObj ([("state", Json.str "not_ready"), ("issue", url), ("repair", Json.str "planning")] ++ fields)
  if !(← belongs owned.issue) then
    return Json.mkObj [("state", .str "tree_error"),
      ("reason", .str s!"The governing authority does not belong to {repository}")]
  let link := get owned.issue "html_url"
  let head ← IO.mkRef (Json.mkObj [("issue", link), ("feature", .str owned.feature),
    ("task", .str (owned.selected.getD "")), ("artifact", .str ""), ("run_ids", .arr #[])])
  match ← (featureAction repository owned lanes bindings head observed).run with
  | .ok action =>
    return (Json.mkObj [("state", .str "ready"), ("issue", link), ("head", ← head.get)]).mergeObj action
  | .error fields =>
    if (fields.lookup "agent").isSome then
      return Json.mkObj ([("state", Json.str "not_ready")] ++ fields)
    let known ← head.get
    let repaired := if (rows (get known "run_ids")).isEmpty && (fields.lookup "refused").isNone then
      put fields planning else fields
    return Json.mkObj ([("state", Json.str "not_ready"), ("issue", link), ("head", known)] ++ repaired)

def readiness (repository : String) (project : Json) (observed : Json := .null) : IO Json := do
  match ← (projectReadiness repository project observed).toBaseIO with
  | .ok found => return found
  | .error problem =>
    let stated := toString problem
    let reason := ((Stage.after "\x01" stated).orElse fun _ => Stage.after "\x00" stated).getD stated
    return Json.mkObj [("state", .str "not_ready"), ("repair", .str "planning"), ("reason", .str s!"{repository}: {reason}")]

def saveAllocations (target : System.FilePath) (allocations : Json) : IO Unit := do
  let pending := target.withExtension "json.pending"
  IO.FS.writeFile pending (spaced 1 0 allocations ++ "\n")
  IO.FS.rename pending target

def beside (snapshot : String) : System.FilePath := (Stage.parentOf snapshot : System.FilePath) / "allocations.json"

def loadJson (path : System.FilePath) : IO Json := do IO.ofExcept (Json.parse (← IO.FS.readFile path))

def without (value : Json) (key : String) : Json :=
  Json.mkObj ((entries value).filter (·.1 != key))

def allocateCheck (snapshot repository : String) (observed : Json := .null) : IO Unit := do
  let entry := get (← loadJson (beside snapshot)) repository
  let project := (← loadJson snapshot).getObjVal? repository
  match project with
  | .ok found =>
    if !truthy entry then refused s!"No captured allocation and project for {repository}."
    if (← readiness repository found observed) != without entry "started" then
      refused s!"The governing order, assignment or availability changed for {repository}. Reconcile the current head."
  | .error _ => refused s!"No captured allocation and project for {repository}."

def allocateCycle (snapshot : String) : IO Unit := do
  let target := beside snapshot
  if ← target.pathExists then refused s!"{target} exists: this cycle has allocated its repositories."
  let projects := entries (← loadJson snapshot)
  let mut jobs : List (String × Task (Except IO.Error Json)) := []
  for (repository, project) in projects do
    jobs := jobs ++ [(repository, ← IO.asTask (readiness repository project) Task.Priority.dedicated)]
  let mut allocations : List (String × Json) := []
  for (repository, job) in jobs do
    allocations := allocations ++ [(repository, ← IO.ofExcept job.get)]
  saveAllocations target (Json.mkObj allocations)
  IO.print (← IO.FS.readFile target)

structure Head where
  runs : List Json
  unit : String × String × String
  deriving BEq

def startError (kind : String) (run : Json) (head : Head) (unit : String × String × String) : Option String :=
  if kind == "hand" then
    if head.runs.contains run then none else some "The chosen run does not own the current assignment."
  else if head.runs.isEmpty && head.unit == unit then none
  else some "The start does not match the first unfinished assignment."

theorem start_unowned {kind : String} {run : Json} {head : Head} {unit : String × String × String}
    (ok : startError kind run head unit = none) (fresh : (kind == "hand") = false) :
    head.runs = [] ∧ head.unit = unit := by
  simp only [startError, fresh] at ok
  split at ok
  · contradiction
  · split at ok
    · rename_i matched
      simpa [List.isEmpty_iff] using matched
    · contradiction

theorem hand_owned {run : Json} {head : Head} {unit : String × String × String}
    (ok : startError "hand" run head unit = none) : head.runs.contains run = true := by
  simp only [startError] at ok
  split at ok
  · split at ok
    · assumption
    · contradiction
  · simp_all

def allocateStart (snapshot repository holder : String) : IO Unit := do
  let target := beside snapshot
  let allocations ← loadJson target
  let entry ← match allocations.getObjVal? repository with
    | .ok found => pure found
    | .error _ => refused s!"{target} has no entry for {repository}."
  if get entry "state" != .str "ready" then
    refused s!"{repository} is {text (get entry "state")}: {Driver.said (get entry "reason")}"
  if Reap.has entry "started" then
    let feature := text (get entry "feature")
    let unit ← if feature.isEmpty then workIdentity (text (get entry "issue")) else pure feature
    refused s!"This cycle gave {unit} of {repository} to {Driver.said (get entry "started")}."
  if (Orchestrator.strip holder).isEmpty || Orchestrator.strip holder == "@CHAT@" then
    refused "Supply the actual holder for this allocation."
  allocateCheck snapshot repository
  let action ← needed entry "action"
  let head ← needed entry "head"
  let kind := text (get action "kind")
  let wanted := (text (get entry "feature"), text (get action "task"), text (get action "artifact"))
  let unit := (text (get head "feature"), text (get head "task"), text (get head "artifact"))
  let owned : Head := { runs := rows (get head "run_ids"), unit }
  if let some reason := startError kind (get action "run_id") owned wanted then refused reason
  let superseding := if Reap.has action "supersede" then ["--supersede", text (get action "supersede")] else []
  let command ← if kind == "hand" then
      pure ["speckit-flow", "next", text (get action "run_id"), "--holder", holder]
    else if kind == "issue" then
      pure (["speckit-flow", "start", "--workflow", "owner-sdd"] ++ superseding
        ++ (if superseding.isEmpty then ["--commission-first"] else [])
        ++ ["--holder", holder, ← workIdentity (text (get entry "issue"))])
    else if Table.prose.contains kind then
      pure (["speckit-flow", "start", "--workflow", kind] ++ superseding ++ ["--holder", holder,
        s!"{text (get entry "feature")}:{text (get action "task")}:{text (get action "artifact")}"])
    else do
      let feature := text (get entry "feature")
      let task := text (get action "task")
      let planner := kind == "statement"
      let role := if planner then "planner" else "task"
      let workflow := if planner then "research-plan" else "research-task"
      let unit := if planner then text (get action "work_unit") else s!"{feature}:{task}"
      let domain := text (get action "domain")
      let inputs := if planner then
          ["--lean-project", text (get action "lean_project"), "--statement-module", text (get action "statement_module"),
           "--proposition", text (get action "proposition")]
        else if Proof.domains.contains domain then
          ["--statement-run", text (get action "statement_run"), "--solution-module", text (get action "solution_module"),
           "--budget", Driver.said (get action "budget")]
        else []
      let allocation ← Review.authorize repository role unit feature domain (text (get action "authority")) task
        (text (get action "plan_revision"))
      pure (["speckit-flow", "start", "--workflow", workflow, "--feature", feature, "--tasks", task,
        "--plan-revision", text (get action "plan_revision"), "--domain", domain, "--authority", text (get action "authority"),
        "--allocation", allocation] ++ inputs ++ superseding ++ ["--holder", holder, unit])
  saveAllocations target (allocations.mergeObj (Json.mkObj [(repository,
    entry.mergeObj (Json.mkObj [("started", .str holder)]))]))
  let checkout := Stage.shell [text (get action "checkout")]
  IO.println s!"git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/{checkout} && {Stage.shell command}"

end OpenMath.Speckit
