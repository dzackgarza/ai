import SpeckitStart
import Plan
import Intake
import Contribution
import Supervised
import Observe
import ReviewClients

open Lean
open OpenMath.Wire
open OpenMath.Contract

namespace OpenMath.Speckit

open OpenMath.Proof (refused halt runDirectory)

def working : List String :=
  ["execute", "scout", "execute-task", "transfer", "write", "develop-subject", "implement", "prepare-focused",
   "git-commit-execute", "git-push-execute"]

def set (fields : List (String × String)) (key value : String) : List (String × String) :=
  if (fields.lookup key).isSome then fields.map fun (name, old) => (name, if name == key then value else old)
  else fields ++ [(key, value)]

def flushIds (source : String) (open_ : Bool) : List String :=
  (source.splitOn "\n").filterMap fun line =>
    (Tasks.taskLine line).bind fun found =>
      if found.lead == 0 && (!open_ || found.mark == ' ') then some found.id else none

def completion (listed mine owned : List String) : String :=
  if (listed.filter fun task => mine.contains task && !owned.contains task).isEmpty then "executed" else "task_done"

theorem executed_complete {listed mine owned : List String} (done : completion listed mine owned = "executed")
    {task : String} (open_ : task ∈ listed) (assigned : task ∈ mine) : task ∈ owned := by
  unfold completion at done
  split at done
  · rename_i none_
    simp only [List.isEmpty_iff, List.filter_eq_nil_iff, Bool.and_eq_true, List.contains_iff_mem,
      Bool.not_eq_true', not_and, Bool.not_eq_false] at none_
    simpa using none_ task open_ assigned
  · simp at done

def continues (run result : String) (state : Json) : Bool :=
  get state "workflow_id" == .str "decompose" && get state "status" == .str "completed"
    && get (get state "inputs") "parent_run" == .str run
    && get (get (get (get state "step_results") "plan-decomposition") "output") "choice" == .str result

theorem continuation_bound {run result : String} {state : Json} (ok : continues run result state = true) :
    (get state "status" == .str "completed") = true ∧ (get (get state "inputs") "parent_run" == .str run) = true := by
  simp only [continues, Bool.and_eq_true] at ok
  exact ⟨ok.1.1.2, ok.1.2⟩

def consumeDecomposition (run chosen result : String) (saved : Json) (initial : List (String × String)) :
    IO (List (String × String)) := do
  let mut inputs := initial
  let consumed := (text (← needed saved "decompositions")).splitOn "," |>.filter (· != "")
  if chosen.isEmpty || consumed.contains chosen then
    refused s!"Name the completed decomposition run of this unit with {dashes}decomposition."
  let decomposition ← loadJson ((← runDirectory chosen) / "state.json")
  let given ← needed decomposition "inputs"
  let results ← needed decomposition "step_results"
  if !continues run result decomposition then
    refused "Implementation continues only on a completed decomposition run of this run with the same result."
  let stated := text (get given "task_ids")
  let directory := text (← needed given "feature_directory")
  let bindingPath := (← runDirectory run) / "binding.json"
  if ← Stage.isFile bindingPath then
    let unit ← loadJson bindingPath
    if directory != text (get unit "feature") || stated.splitOn "," != Reap.names (get unit "tasks") then
      refused (s!"Decomposition {chosen} is of {directory} {stated}, not the stopped unit "
        ++ s!"{text (get unit "feature")} {",".intercalate (Reap.names (get unit "tasks"))}.")
  else if !stated.isEmpty then
    refused s!"Decomposition {chosen} is of {stated}, not the whole work unit of {run}."
  let mut replacements : List String := []
  if result == "decomposed" then
    let published := get (get (get results "git-commit-write-tasks") "output") "data"
    let split := if Reap.has published "skipped" then get published "split" else published
    replacements := Reap.names (get split "replacements")
    if replacements.isEmpty || (!Reap.has published "skipped" && !truthy (get published "commit")) then
      let scope := if stated.isEmpty then "" else s!" {dashes}tasks {stated}"
      refused (s!"Decomposition {chosen} completed without publishing its reviewed split. Start its successor: "
        ++ s!"speckit-flow start {dashes}workflow decompose {dashes}supersede {chosen} {dashes}parent {run} "
        ++ s!"{dashes}feature {directory}{scope} decompose")
    if !Reap.has published "skipped" then
      let commit := text (get published "commit")
      if !(← Proof.passes "." "git" ["merge-base", "--is-ancestor", commit, "HEAD"]) then
        refused s!"The split commit {commit} of {chosen} is not in HEAD."
  inputs := set inputs "decompositions" (",".intercalate (consumed ++ [chosen]))
  if truthy (get saved "task_ids") && result == "decomposed" then
    let bound ← loadJson bindingPath
    let owned := Reap.names (← needed bound "tasks")
    let path := s!"{text (← needed saved "feature_directory")}/tasks.md"
    let before ← Proof.capture "." "git" ["show", s!"{text (← needed bound "base_sha")}:{path}"]
    let after ← Proof.capture "." "git" ["show", s!"HEAD:{path}"]
    let old := flushIds before false
    let current := flushIds after false
    let replaced := current.filter fun task => !old.contains task
    if replaced.isEmpty || owned.any current.contains then
      refused "The reviewed replacement units have not replaced the bound tasks."
    if replaced != replacements then
      refused (s!"HEAD replaces {",".intercalate owned} with {",".intercalate replaced}; decomposition {chosen} "
        ++ s!"published {",".intercalate replacements}.")
    let scope := (((text (get saved "task_ids")).splitOn ",").filter fun task => !owned.contains task) ++ replaced
    inputs := set inputs "task_ids" (",".intercalate (current.filter scope.contains))
  else if result == "decomposed" then
    inputs := set inputs "feature_directory" directory
    inputs := set inputs "task_ids" (",".intercalate replacements)
  return inputs

def step (args : Args) (successors : List (String × String)) : IO Unit := do
  let run := args.position 0
  let holder := (args.option "holder").getD ""
  if (successors.lookup run).isSome then
    let target := followed successors run
    if args.command != "next" then refused s!"Run {run} was superseded. Continue {target}."
    output (← describe (← current target) true holder)
    return
  let mut state ← current run
  if args.command == "next" then
    output (← describe state true holder)
    return
  let releasesUnit := get state "workflow_id" == .str "owner-sdd" && (args.option "plan-revision").isSome
    && (args.command == "advance" && ((text (get state "current_step_id")).splitOn ":").contains "execute"
      || args.command == "resume" && ((text (get state "current_step_id")).splitOn ":").contains "git-commit-execute")
  if ["receive", "resume", "advance", "unblock"].contains args.command && !releasesUnit then
    requireRunOrder state (returnsToPlan args.command (text (get state "current_step_id")) (args.position 2))
  let mut command := args.command
  let mut place := args.position 1
  let mut result := args.position 2
  let revised := args.option "plan-revision"
  let authority := args.option "authority"
  let allocation := args.option "allocation"
  let decomposition := args.option "decomposition"
  let paths := args.every "path"
  let message := args.option "message"
  if command == "receive" then
    let (found, outcome) ← receiptAdvance run state
    command := "advance"
    place := found
    result := outcome
  if command == "resume" then requireNativeMain s!"speckit-flow resume {run}" (runNativeMainApplies run)
  let workflow := text (get state "workflow_id")
  if ["advance", "resume"].contains command && implementation.contains workflow then
    let claim ← runCommissionContext run state
    let guarded ← isGuarded workflow (text (get (get state "gate") "step_id")) (some state)
    if command == "advance" && guarded then
      discard <| Stage.requireCommission true claim s!"speckit-flow advance {run} {place} {result}"
    else if command == "resume" then
      let now := text (get state "current_step_id")
      if guarded || guardedStep workflow now || (now.splitOn ":").any working.contains then
        let closed ← Stage.requireCommission true claim s!"speckit-flow resume {run}"
        correctiveContract run state closed
  if (← IO.getEnv "SPECKIT_IMPLEMENTATION_ONLY") == some "1" then
    let parts := (text (get state "current_step_id")).splitOn ":"
    let given := !paths.isEmpty && (message.bind Stage.filled).isSome
    let bare := paths.isEmpty && (message.bind Stage.filled).isNone
    let status := text (get state "status")
    let allowed := workflow == "owner-sdd" && (
      (command == "advance" && status == "paused" && parts.contains "execute"
        && ["task_done", "executed"].contains result && given)
      || (command == "resume" && status == "failed"
        && ((parts.contains "git-commit-execute" && given) || (parts.contains "git-push-execute" && bare))))
    if !allowed then
      refused ("This implementation worker may submit its task or retry its commit/push only. "
        ++ "Report other gates or host-tool failures to the driver.")
  let bound ← runInputs run
  let turn ← turnOf run state bound
  let act : Turn.Act := match command with
    | "resume" => .resume
    | "block" => .block
    | "unblock" => .unblock
    | _ => .advance
  if let .error refusal := Turn.decide act turn then
    refused (← match refusal with
      | .retired => pure ((← retirement state bound).getD "This run is retired. Start its authorized successor.")
      | .blocked => pure (if act == .block then "This stage is already blocked; resolve that blocker first."
          else "This stage is blocked. Record the actual resolution with speckit-flow unblock before it goes on.")
      | .notBlocked => pure "An existing blocker and specific resolution evidence are required."
      | .noBlocker => pure (if workflow == "openmath-orchestrator" then
            "A cycle has no blocker of its own. Record the blocker on the lane's run, in its checkout, and advance the cycle."
          else "This run predates explicit blocker state; retain its pending stage and record the blocker at its owner.")
      | .gateWaits => pure "Only a failed or interrupted engine step may be resumed without a stage verdict."
      | .noGate | .noStage | .canContinue =>
        pure "Stale or invalid stage occurrence. Read speckit-flow next again.")
  let directory ← runDirectory run
  let failedBlock := directory / "block"
  if ["block", "unblock"].contains command && get state "status" == .str "failed" then
    if place != text (get state "current_step_id") then
      refused s!"Name the failed step: {Driver.said (get state "current_step_id")}"
    let stated := Orchestrator.strip result
    if command == "block" then
      if stated.isEmpty then refused "Specific blocking evidence is required."
      IO.FS.writeFile failedBlock (stated ++ "\n")
    else
      if stated.isEmpty then
        refused "An existing blocker and specific resolution evidence are required."
      IO.FS.writeFile (directory / "block-resolved") ((← IO.FS.readFile failedBlock) ++ stated ++ "\n")
      IO.FS.removeFile failedBlock
    Stage.Clock.observe run command
    IO.println (indented 0 (← describe state))
    return
  if command == "resume" && (revised.isSome || authority.isSome) then
    if !releasesUnit || get state "status" != .str "failed" then
      refused "A resume takes a planning revision only when the commit of a bound unit failed."
    Stage.recordRelease run (← Stage.releaseUnit run (revised.getD "") (authority.getD ""))
  if command == "resume" && allocation.isSome && (get state "status" != .str "failed"
      || !Reap.has (← runInputs run) "allocation") then
    refused "A resume takes an allocation only when a step of an assigned run failed."
  if turn.status == .begun then
    recordInterruption run
    state ← current run
    if truthy (get state "gate") then return ← output (← describe state true)
  let saved ← runInputs run
  let stageGates := gates (← needed (← definition run) "steps")
  let mut inputs : List (String × String) := []
  for gate in stageGates do
    inputs := set inputs (text (← needed gate "verdict_input")) ""
  if command == "resume" && allocation.isSome then inputs := set inputs "allocation" (allocation.getD "")
  let status := text (get state "status")
  let gate := get state "gate"
  if ["advance", "block", "unblock"].contains command then
    if occurrence gate != place then
      refused "Stale or invalid stage occurrence. Read speckit-flow next again."
    let pending := text (get gate "step_id")
    let [found] := stageGates.filter fun stage =>
        get stage "id" == .str pending || (pending.splitOn ":").contains (text (get stage "id"))
      | refused "Cannot resolve the pending native gate uniquely."
    let verdict := text (get found "verdict_input")
    let id := text (get found "id")
    if command == "advance" then
      if id == "execute" && workflow == "owner-sdd" then
        if ← Stage.isFile (directory / "binding.json") then
          let bound ← loadJson (directory / "binding.json")
          if Reap.has (get bound "budget") "token_limits" then
            let worker ← taskWorker run "status"
            if worker == "running" then refused "The implementation worker is still active."
            if ["task_done", "executed"].contains result && worker != "finished" then
              refused "The implementation is incomplete. Preserve the outstanding acceptance and return the task for planning."
      if Contribution.gates.contains id then
        if result == "findings_applied" then
          refused s!"A corrected contribution takes a new review: speckit-flow review {run}."
        if result == "aligned" then Contribution.require run
      if let some kind := Contribution.kindAt id then
        if kind.gate == id then Contribution.requireDocuments run kind result else Contribution.requireClosed run kind
      Supervised.require run result state gate
      if id == "write-tasks" && result == "written" then Contribution.requireDivision run
      if workflow == "owner-sdd" && result != "reject" &&
          (id == "intake" || (id == "authorization" && result == "implement")) then
        let path := directory / "intake.json"
        if !(← Stage.isFile path) then refused s!"Record the intake observations in {path}."
        let facts ← match ← (Intake.readFacts path (truthy (get saved "task_ids"))).toBaseIO with
          | .ok found => pure found
          | .error problem => refused s!"{path}: {problem}"
        let some expected := if id == "intake" then some (Intake.route facts).name else facts.intent.authorization
          | refused "The recorded observations do not authorize implementation."
        if result != expected then refused s!"The recorded observations select {expected}, not {result}."
      if id == "execute" && workflow == "owner-sdd" && result == "task_too_large" then
        discard <| decompositionUnit run
      let native ← Stage.stateOf run
      let releasing := id == "execute" && workflow == "owner-sdd" && Stage.hasTaskList native && revised.isSome
      if releasing && (!["executed", "task_done"].contains result || allocation.isSome) then
        refused ("Only the await-plan and execute gates take a planning revision. At execute it goes with "
          ++ "executed or task_done, with --authority and without --allocation.")
      let release ← if releasing then
          pure (some (← Stage.releaseUnit run (revised.getD "") (authority.getD "")))
        else pure none
      if id == "execute" && workflow == "owner-sdd" && result == "executed" && !truthy (get saved "task_ids") then
        if let some reason ← Observe.unfinished run native then refused reason
      if id == "execute" && workflow == "owner-sdd" && truthy (get saved "task_ids")
          && ["executed", "task_done"].contains result then
        let bindingPath := directory / "binding.json"
        let finished ← if releasing || !paths.isEmpty then pure false else Stage.returnedUnchanged run native
        let (feature, owned) ← if releasing || finished then do
            let path ← if ← Stage.isFile bindingPath then
                pure (text (← needed (← loadJson bindingPath) "feature") ++ "/tasks.md")
              else Stage.taskList run native none
            pure (Stage.parentOf path, ([] : List String))
          else do
            if !(← Stage.isFile bindingPath) then
              let path ← Stage.taskList run native none
              refused (s!"Run {run} has no bound unit. Bind an assigned unit: speckit-flow bind {run}. "
                ++ Stage.returnedRoute run path)
            let bound ← loadJson bindingPath
            pure (text (← needed bound "feature"), Reap.names (← needed bound "tasks"))
        let mine := (text (get saved "task_ids")).splitOn ","
        let planOut ← IO.Process.output { cmd := "git", args := #["show", s!"HEAD:{feature}/plan.json"] }
        let slug := (← Stage.originSlug).getD ""
        let featureSlug := (feature.splitOn "/").getLastD feature
        let openIds ← if planOut.exitCode == 0 && !slug.isEmpty then do
            match ← OpenMath.Plan.openTaskIds slug featureSlug planOut.stdout with
            | some ids => pure ids
            | none => pure (flushIds (← Proof.capture "." "git" ["show", s!"HEAD:{feature}/tasks.md"]) true)
          else
            pure (flushIds (← Proof.capture "." "git" ["show", s!"HEAD:{feature}/tasks.md"]) true)
        let expected := completion openIds mine owned
        if result != expected then refused s!"Use {expected}: this run owns only {text (get saved "task_ids")}."
      if let some event := release then Stage.recordRelease run event
      if id == "await-plan" && result == "revised" then
        if !Stage.hex40 (revised.getD "") || (Orchestrator.strip (authority.getD "")).isEmpty
            || (allocation.getD "").isEmpty then
          refused "The corrected approved plan revision, authority and allocation are required at await-plan."
        inputs := set inputs "plan_revision" (revised.getD "")
        inputs := set inputs "plan_authority" (authority.getD "")
        inputs := set inputs "allocation" (allocation.getD "")
      else if !releasing && (revised.isSome || authority.isSome || allocation.isSome) then
        refused "Only the await-plan and execute gates take a planning revision."
      if id == "await-decomposition" && result != "reject" then
        inputs ← consumeDecomposition run (decomposition.getD "") result saved inputs
      else if decomposition.isSome then
        refused "Only the await-decomposition gate consumes a decomposition run."
    let stated := Orchestrator.strip result
    if command == "block" then
      if stated.isEmpty then refused "Specific blocking evidence is required."
      if get saved "resume_context" == .str "work.md" then requireWorkContext run place "blocked"
      inputs := set (set (set inputs "block_reason" stated) "block_resolution" "") verdict "reject"
    else if command == "unblock" then
      if stated.isEmpty then
        refused "An existing blocker and specific resolution evidence are required."
      inputs := set (set inputs "block_reason" "") "block_resolution" stated
    else
      let options := Reap.names (get gate "options")
      if !options.contains result then refused s!"Invalid result; expected one of {quotedList options}."
      if get saved "resume_context" == .str "work.md" && result != "reject" then requireWorkContext run place result
      inputs := set inputs verdict result
  if !paths.isEmpty || message.isSome then
    if paths.isEmpty || !(message.bind Stage.filled).isSome then
      refused s!"Use {dashes}path FILE (repeatable) together with {dashes}message."
    if command == "advance" && !["task_done", "executed"].contains result then
      refused "Checkpoint paths require a task completion verdict."
    let code ← stage (["stage-unit", run, message.getD ""] ++ paths)
    if code != 0 then halt code
  let options := fun (fields : List (String × String)) => fields.flatMap fun (name, value) => ["--input", s!"{name}={value}"]
  let failedAt := if status == "failed" then some (get state "current_step_id") else none
  let mut resumed ← engine (["resume", run] ++ options inputs)
  if command == "block" || command == "unblock" then Stage.Clock.observe run command
  let repeats := directory / "failed-resumes"
  if failedAt.isSome && get resumed "status" == .str "failed" && some (get resumed "current_step_id") == failedAt then
    let count ← if ← Stage.isFile repeats then pure ((← counted repeats) + 1) else pure 1
    IO.FS.writeFile repeats s!"{count}\n"
  else if ← Stage.isFile repeats then IO.FS.removeFile repeats
  if ((text (get (get resumed "gate") "step_id")).splitOn ":").contains "unit-landed" then
    let passed := set (inputs.map fun (name, _) => (name, "")) "unit_landed_result" "next_unit"
    resumed ← engine (["resume", run] ++ options passed)
  if stopped resumed then disown workflow run
  enterExecution resumed
  output (← describe resumed true)

def drive (args : Args) : IO Unit := do
  let runs := rows (← needed (← engine ["status"]) "runs")
  let sharedRuns := runs.filter fun row =>
    shared (text (get row "workflow_id")) || retired.contains (text (get row "workflow_id"))
  let mut successors : List (String × String) := []
  for row in sharedRuns do
    let run := text (get row "run_id")
    let predecessor := text (get (← runInputs run) "supersedes")
    if !predecessor.isEmpty then
      if (successors.lookup predecessor).isSome then
        refused "Competing successors; reconcile the actual work-unit owner."
      successors := successors ++ [(predecessor, run)]
  if args.command == "list" then
    let mut summaries : List Json := []
    for row in sharedRuns do
      let run := text (get row "run_id")
      let replaced := successors.lookup run
      if !args.flag "all" && (get row "status" == .str "completed" || replaced.isSome) then continue
      let mut summary ← describe (← current run)
      if let some next := replaced then
        summary := Json.mkObj (((entries summary).filter fun (key, _) =>
          !key.endsWith "_command")
          ++ [("execution_state", .str "superseded"), ("successor_run_id", .str next)])
      summaries := summaries ++ [row.mergeObj summary]
    output (Json.mkObj [("runs", .arr summaries.toArray)])
    return
  if args.command == "start" then return ← start args sharedRuns successors
  step args successors

def checkouts (root : String) : IO (List String) := do
  let mut found : List String := []
  for top in Stage.unique (root :: (← worktrees (some root))) do
    let listed ← IO.Process.output { cmd := "find", args := #[top, "-name", ".git", "-prune", "-o", "-type", "d",
      "-path", "*/.specify/workflows/runs", "-print"] }
    for path in Stage.outputLines listed.stdout do
      found := found ++ [Stage.parentOf (Stage.parentOf (Stage.parentOf path))]
  return sortedNames found

def answer (name : String) (data : Json) : IO Json := do
  let field := fun (key : String) => text (get data key)
  match name with
  | "readiness" => readiness (field "repository") (get data "project") (get data "observed")
  | "allocate-check" => do
    allocateCheck (field "snapshot") (field "repository") (get data "observed")
    return .null
  | "require-local-order" => do
    requireLocalOrder (field "workflow") (get data "inputs") (field "step")
    return .null
  | "assignment-error" =>
    return .str (← assignmentError (field "feature") (Reap.names (get data "tasks")) (field "current")
      (fun path => pure (match get (get data "documents") path with
        | .str found => some found
        | _ => none)) (truthy (get data "completed")))
  | "correction-exact" =>
    return .bool (correctionExact (get data "commission") (field "workflow") (field "unit") (field "predecessor"))
  | "artifact-head" => do
    let (artifact, correction) ← artifactHead (Reap.names (get data "artifacts")) (get data "bindings")
      (field "feature") (field "task")
    return .arr #[(artifact.map Json.str).getD .null, correction.getD .null]
  | "decomposition-unit" => do
    match ← decompositionUnit (field "parent") with
    | some (feature, tasks) => return toJson [feature, tasks]
    | none => return .null
  | "research-binding" => researchBinding (get data "state")
  | "mathematical-action" => do
    let runs := (rows (get data "open_runs")).map fun pair => (text (pair.getArrVal? 0 |>.toOption.getD .null),
      pair.getArrVal? 1 |>.toOption.getD .null)
    match ← (mathematicalAction (field "feature") (field "task") (field "revision") (field "domain") (field "authority")
        runs (rows (get data "refusals")) (get data "bindings") (get data "accepted")).run with
    | .ok action => return Json.mkObj [("action", action)]
    | .error fields => return Json.mkObj [("stop", Json.mkObj fields)]
  | "construction-assignment" => Proof.constructionAssignment (field "unit")
  | "rejected-self-reference" =>
    return .bool (Proof.rejectedSelfReference (get data "child") (entries (get data "parents")))
  | "held" => return .str (← held (field "worktree"))
  | "require-native-main" => do
    requireNativeMain (field "attempted") (pure (truthy (get data "applies")))
    return .null
  | "check-reduction" =>
    Proof.checkReduction (field "project") (field "solution_module") (field "proposition")
      (← IO.ofExcept (check Proof.decomposition (get data "decomposition"))) (field "directory") (field "revision")
  | other => refused s!"Unknown reading {other}"

def checkoutAssignment (feature : String) : IO (List String) := do
  let proc ← IO.Process.output { cmd := "speckit", args := #["next", feature] }
  if proc.exitCode != 0 then refused proc.stderr
  let work ← IO.ofExcept (Json.parse proc.stdout)
  if truthy (get work "shallow") then refused "Full history is required to select a unit."
  let [plan] := rows (get work "features") | refused "Select exactly one feature."
  if get plan "workflow" != .str "owner-sdd" then
    refused "Use the declared workflow for this feature."
  let inspect := rows (get plan "inspect")
  let touched := inspect.filter fun item => !(rows (get item "edits")).isEmpty
  let [unit] := (if touched.isEmpty then inspect else touched)
    | refused "No unique unfinished unit. Inspect speckit-flow next for the feature."
  if !(rows (get unit "unmet")).isEmpty then
    refused s!"Unresolved prerequisites for {text (get unit "unit")}: {(get unit "unmet").compress}"
  let actual ← Stage.git ["rev-parse", "HEAD"]
  if get work "head" != .str actual then refused "The checkout moved during task selection."
  let tasks := ",".intercalate (Reap.names (get unit "tasks"))
  let path := text (get plan "feature")
  return ["start", "--feature", path, "--tasks", tasks, path ++ ":" ++ tasks]

def dispatch (arguments : List String) : IO Unit := do
  let arguments ← match arguments with
    | ["resume", feature] => do
      if !feature.startsWith "specs/" then pure arguments else
        if let some root := (← IO.getEnv "SPECIFY_INIT_DIR").bind Stage.filled then
          IO.Process.setCurrentDir (← IO.FS.realPath root)
        checkoutAssignment feature
    | _ => pure arguments
  if let "next" :: targets := arguments then
    if targets.isEmpty || targets.head?.any (·.startsWith "specs/") then
      if let some root := (← IO.getEnv "SPECIFY_INIT_DIR").bind Stage.filled then
        IO.Process.setCurrentDir (← IO.FS.realPath root)
      let child ← IO.Process.spawn { cmd := "speckit", args := arguments.toArray }
      let code ← child.wait
      if code != 0 then halt code
      return
  if let "planning" :: rest := arguments then
    let (page, rest) := match rest with
      | "spec" :: more => (some Planning.Evidence.Page.spec, more)
      | "tasks" :: more => (some Planning.Evidence.Page.tasks, more)
      | _ => (none, rest)
    let action :: run :: extra := rest | usage "planning show RUN | answer RUN | revise RUN QUESTION"
    unless Product.valid run do refused "Name the run by its ID."
    IO.Process.setCurrentDir (System.FilePath.mk (← Stage.git ["rev-parse", "--show-toplevel"]).trimAscii.toString)
    let state ← Stage.stateOf run
    let claim ← Stage.runContext run state
    let files ← Contribution.filesOf run "plan" claim.feature
    if let some stage := page then
      IO.println (← Planning.Evidence.inspect stage run files (action :: extra))
      return
    IO.println (← Planning.inspect run files (action :: extra) (text (Stage.route state)))
    return
  if let "product" :: rest := arguments then
    let code ← Product.main rest
    if code != 0 then halt code
    return
  if let ["read", name] := arguments then
    let data ← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd))
    IO.println (← answer name data).compress
    return
  let command :: rest := arguments | usage "the following arguments are required: command"
  if command == "-h" || command == dashes ++ "help" then
    IO.println ("usage: speckit-flow {" ++ ",".intercalate (shapes.map (·.1)) ++ "} ...")
    IO.println "speckit-flow next [specs/FEATURE] reads the committed plan, task commits and working tree."
    IO.println "speckit-flow resume specs/FEATURE submits the selected unit to native owner-sdd admission."
    IO.println "Drive a shared native Spec Kit workflow in the current agent; the workflow owns all transitions."
    return
  let some shape := shapes.lookup command | usage s!"argument command: invalid choice: '{command}'"
  let args ← match parse shape rest { command } with
    | .ok found => pure found
    | .error problem => usage problem
  if let some workflow := args.option "workflow" then
    if !shared workflow then usage s!"argument {dashes}workflow: invalid choice: '{workflow}'"
  if let some root := (← IO.getEnv "SPECIFY_INIT_DIR").bind Stage.filled then
    IO.Process.setCurrentDir (← IO.FS.realPath root)
  if command == "review" then
    IO.println (indented 0 (← Contribution.review (args.position 0)))
    return
  if command == "reviewer" then
    let run := args.position 0
    if args.flag "availability" != run.isEmpty then
      usage s!"Use speckit-flow reviewer {dashes}availability or speckit-flow reviewer RUN_ID < PROMPT."
    let mut place := ""
    if !run.isEmpty then
      if !Stage.currentRun run then refused "Use an actual native workflow run ID."
      let state ← current run
      let gate := get state "gate"
      let steps := (Table.sessionReviews.lookup (text (get state "workflow_id"))).getD []
      if get state "status" != .str "paused" || !steps.contains (stepName (text (get gate "step_id"))) then
        refused "This run is not waiting for a session reviewer. Use the command of its gate."
      place := occurrence gate
    halt (← ReviewClients.session ((← definitions) / "clerk") run place (args.every "writer"))
  if command == "publish-review" then
    Contribution.publishDefinition (args.position 0)
    return
  let project : System.FilePath := ".specify"
  if !["lanes", "reclaim", "allocate"].contains command then
    if !(← project.isDir) then refused "Run from the root of an initialized Spec Kit project."
    if (← project.symlinkMetadata).type == .symlink then refused "Run from the root of an initialized Spec Kit project."
  let run := args.position 0
  if ["advance", "resume"].contains command then
    if ← Stage.isFile ((← runDirectory run) / "state.json") then
      if ← connectorHosted then halt (← supervise run arguments)
  if command == "allocate" then
    let some snapshot := args.option "lanes" | usage s!"the following arguments are required: {dashes}lanes"
    let repository := args.positionals.head?
    let holder := args.option "holder"
    if args.flag "check" && (repository.isNone || holder.isSome) then
      usage s!"{dashes}check takes a repository and no holder."
    if !args.flag "check" && repository.isNone != holder.isNone then
      usage s!"allocate takes a repository and {dashes}holder together, or neither."
    let handle ← IO.FS.Handle.mk snapshot .read
    handle.lock
    match args.flag "check", repository with
    | true, some name => allocateCheck snapshot name
    | false, some name => allocateStart snapshot name (holder.getD "")
    | _, none => allocateCycle snapshot
    handle.unlock
    return
  if command == "assign" then halt (← stage ("assign" :: run :: args.every "busy"))
  if command == "file" then
    IO.println (indented 0 (← Supervised.file run))
    return
  if command == "bind" then
    let state ← loadJson ((← runDirectory run) / "state.json")
    let feature := args.option "feature"
    let tasks := args.option "tasks"
    if implementation.contains (text (get state "workflow_id")) then
      let claim ← runCommissionContext run state
      let stated := Stage.listed (text (get (← runInputs run) "task_ids"))
      let named := (feature.bind Stage.filled).orElse fun _ => claim.feature
      let wanted := ((tasks.bind Stage.filled).map fun listed => listed.splitOn ",").getD stated
      discard <| Stage.requireCommission true { claim with feature := named, tasks := wanted } s!"speckit-flow bind {run}"
    let bind := do
      let code ← stage ["bind", run, feature.getD "", tasks.getD ""]
      if code == 0 then enterExecution state
      pure code
    if (tasks.bind Stage.filled).isSome then
      locked false none do halt (← bind)
    halt (← bind)
  if command == "check-proof" then
    let some report := args.option "report" | usage s!"the following arguments are required: {dashes}report"
    return ← Proof.checkProof run report (args.flag "attempt")
  if command == "lanes" then
    let root ← indexRoot
    let index ← privateFile root (← commonDirectory) "lanes.json"
    if !(← Stage.isFile index) then IO.FS.writeFile index "{}\n"
    for directory in ← checkouts root do
      IO.Process.setCurrentDir directory
      locked false none (pure ())
    IO.print (← IO.FS.readFile index)
    return
  if command == "reclaim" then
    IO.println (spaced 1 0 (← reclaim))
    return
  if command == "attempt" then
    IO.println (dumps (← Proof.countAttempt (← Proof.runState run)))
    return
  if command == "check-reduction" then return ← Proof.checkedReduction run
  if command == "prepare-statement" then
    IO.println (← Proof.preparedStatement ((← definitions) / "lean-statement") (← Proof.runState run)).compress
    return
  if command == "construction-assignment" then
    IO.println (← Proof.constructionAssignment run).compress
    return
  if let some action := Proof.actions.lookup command then
    IO.println (← action (← Proof.runState run)).compress
    return
  let workflow := (args.option "workflow").getD "owner-sdd"
  let starting := command == "start"
  let chosen := fun (name : String) => args.option name
  let stated : Start := {
    workflow := workflow
    unit := run
    feature := chosen "feature"
    tasks := chosen "tasks"
    revision := chosen "plan-revision"
    domain := chosen "domain"
    authority := chosen "authority"
    supersede := chosen "supersede"
    statement := chosen "statement-run" }
  locked (starting && (refusable ++ ["owner-sdd", "decompose"]).contains workflow)
    (if starting then some stated else none) (drive args)

def main (arguments : List String) : IO UInt32 := do
  match ← (dispatch arguments).toBaseIO with
  | .ok _ => return 0
  | .error problem =>
    let stated := toString problem
    if let some code := Stage.after "\x00" stated then return (code.toNat?.getD 1).toUInt32
    IO.eprintln ((Stage.after "\x01" stated).getD stated)
    return 1

end OpenMath.Speckit
