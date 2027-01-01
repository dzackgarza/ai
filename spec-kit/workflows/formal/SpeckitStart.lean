import SpeckitAllocate
import Successor

open Lean
open OpenMath.Wire
open OpenMath.Contract

namespace OpenMath.Speckit

open OpenMath.Proof (refused halt runDirectory)

def receiptOutcomes : List String := ["received", "reviewed"]

def dashes : String := String.ofList ['-', '-']

def otherCopies (run : String) : IO (List String) := do
  let root ← indexRoot
  let index := (root : System.FilePath) / ".specify/workflows/lanes.json"
  let known ← if ← Stage.isFile index then pure ((entries (← loadJson index)).map (·.1)) else pure []
  let own ← Driver.resolved ((← runDirectory run) / "state.json").toString
  let mut found : List String := []
  for checkout in Stage.unique (known ++ ["."]) do
    let copy ← Driver.resolved s!"{root}/{checkout}/.specify/workflows/runs/{run}/state.json"
    if (← Stage.isFile copy) && copy != own then
      found := found ++ [s!"{checkout} ({text (← needed (← loadJson copy) "status")})"]
  return sortedNames found

def modified (path : System.FilePath) : IO (Int × Nat) := do
  if ← Stage.isFile path then stamped path else return (0, 0)

def receiptAdvance (run : String) (state : Json) : IO (String × String) := do
  let gate := get state "gate"
  let step := stepTail (text (get gate "step_id"))
  if get state "status" != .str "paused" || !step.startsWith "await-" || !step.endsWith "-review" then
    refused (s!"Run {run} is {text (get state "status")} at {Driver.said (get state "current_step_id")}; " ++
      "receive takes a run paused at its review gate.")
  let copies ← otherCopies run
  if !copies.isEmpty then
    refused (s!"Run {run} also has state in {", ".intercalate copies}; a run lives in one checkout, " ++
      "so reconcile the copies before receiving its review.")
  let outcomes := (Reap.names (get gate "options")).filter receiptOutcomes.contains
  let [outcome] := outcomes
    | refused s!"The gate {text (get gate "step_id")} of run {run} has no single receipt outcome among {Driver.said (get gate "options")}."
  let prepare := "prepare-" ++ (Stage.after "await-" step).getD step
  let results ← needed (← loadJson ((← runDirectory run) / "state.json")) "step_results"
  let mut best : Option (String × (Int × Nat)) := none
  for (key, result) in entries results do
    if stepTail key == prepare && get result "status" == .str "completed" then
      let directory := text (← needed (← needed (← needed result "output") "data") "directory")
      let time ← modified ((directory : System.FilePath) / "request.json")
      if best.all fun known => !later known.2 time || known.2 == time then
        if best.all fun known => known.2 != time then best := some (directory, time)
  let some (directory, _) := best
    | refused s!"Run {run} has no completed {prepare} step for its gate {text (get gate "step_id")}."
  if !(← Stage.isFile ((directory : System.FilePath) / "receipt.json")) then
    refused (s!"{directory}/receipt.json does not exist: the review of {directory} has not issued its receipt. " ++
      s!"Start it with speckit-flow start {dashes}workflow review {dashes}request {directory} review:{directory}")
  return (occurrence gate, outcome)

def workContext (run : String) : IO Json := do
  let directory ← runDirectory run
  let mut missing : List String := []
  for name in ["request", "work"] do
    let path := directory / (name ++ ".md")
    let filled ← if ← Stage.isFile path then pure ((← path.metadata).byteSize != 0) else pure false
    if !filled then missing := missing ++ [name]
  return Json.mkObj [("workspace", .str (← checkout)), ("run_directory", .str directory.toString),
    ("definition", .str (directory / "workflow.yml").toString), ("state", .str (directory / "state.json").toString),
    ("request", .str (directory / "request.md").toString), ("work", .str (directory / "work.md").toString),
    ("missing", toJson missing)]

def requireWorkContext (run current outcome : String) : IO Unit := do
  let context ← workContext run
  let missing := Reap.names (get context "missing")
  if !missing.isEmpty then
    refused ("Record the original request and durable work context before advancing: "
      ++ ", ".intercalate (missing.map fun name => text (get context name)))
  let request ← IO.FS.readFile (text (get context "request"))
  let work := Stage.lines (← IO.FS.readFile (text (get context "work")))
  if (Orchestrator.strip request).isEmpty || work.take 2 != [s!"Occurrence: {current}", s!"Outcome: {outcome}"]
      || (Orchestrator.strip ("\n".intercalate (work.drop 2))).isEmpty then
    refused (s!"Update {text (get context "work")} with the current occurrence, outcome, " ++
      "actual evidence and concrete next action before advancing.")

def bindingKeys : List String :=
  ["feature_directory", "task_ids", "plan_revision", "domain", "plan_authority", "lean_project", "statement_module",
   "proposition", "statement_run", "solution_module", "parent_run"]

def stopOf (run : String) (state inputs : Json) : IO Successor.Stop := do
  let directory ← runDirectory run
  let repeats := directory / "failed-resumes"
  let resumes ← if ← Stage.isFile repeats then counted repeats else pure 0
  let blocks := truthy (get inputs "block_reason") || (← Stage.isFile (directory / "block"))
  let changed := (← stamped (directory / "state.json")).1
  let blocked ← if blocks then pure (some ((← Reap.clock) / 1000 - changed)) else pure none
  let exhaustion := exhaustionSteps.contains (text (get state "current_step_id"))
  return { status := text (get state "status"), exhaustion, resumes, handed := ← handovers directory, blocked }

def turnOf (run : String) (state inputs : Json) : IO Turn.State := do
  let workflow := text (get state "workflow_id")
  let status := match text (get state "status") with
    | "paused" => if truthy (get state "gate") then .asked else .stopped
    | "failed" => .failed
    | "completed" => .completed
    | "aborted" => .aborted
    | _ => .begun
  let blocked ← match status with
    | .asked => pure (truthy (get inputs "block_reason"))
    | .failed => Stage.isFile ((← runDirectory run) / "block")
    | _ => pure false
  return {
    status, blocked,
    blockable := workflow != "openmath-orchestrator" && (status == .failed || Reap.has inputs "block_reason"),
    retired := ← retiredGraph state inputs,
    spent := Successor.path (← stopOf run state inputs) == .supersede
  }

def bindingOptions : List (String × String) :=
  [("feature_directory", "feature"), ("task_ids", "tasks"), ("plan_revision", "plan-revision"), ("domain", "domain"),
   ("plan_authority", "authority"), ("allocation", "allocation"), ("lean_project", "lean-project"),
   ("statement_module", "statement-module"), ("proposition", "proposition"), ("statement_run", "statement-run"),
   ("solution_module", "solution-module"), ("parent_run", "parent"), ("request", "request"), ("attempt_budget", "budget")]

def turnCommand (run place workflow : String) (inputs : Json) : Turn.Act → String × List String
  | .advance => ("advance_command", ["speckit-flow", "advance", run, place, "<one of gate.options>"])
  | .resume => ("resume_command", ["speckit-flow", "resume", run])
  | .block => ("block_command",
      ["speckit-flow", "block", run, place, "<specific unmet external dependency and evidence>"])
  | .unblock => ("unblock_command", ["speckit-flow", "unblock", run, place, "<resolution evidence>"])
  | .succeed =>
    let bound := if workflow == "owner-sdd" then [] else bindingOptions.flatMap fun (key, name) =>
      if (text (get inputs key)).isEmpty then [] else [dashes ++ name, text (get inputs key)]
    let successor := if retired.contains workflow then "<authorized successor workflow>" else workflow
    ("successor_command", ["speckit-flow", "start", dashes ++ "workflow", successor, dashes ++ "supersede", run]
      ++ bound ++ [((text (get inputs "work_unit")).splitOn "@").headD ""])

def byClerk (run : String) : String :=
  "The clerk files the request and a reviewer that you neither start nor brief judges it; run the command of the gate. "
    ++ s!"{Clerk.reads} The command waits for both verdicts and prints them. If your harness stops it first, run it again: "
    ++ s!"it waits for the same request. Then go on with speckit-flow next {run}. A review needs no driver and no sudo."

def bySession (run : String) : String :=
  s!"At this gate run speckit-flow reviewer {run} {dashes}writer MODEL < PROMPT in the authoritative checkout. "
    ++ "Supply the fixed prompt and evidence paths from Reviewer invocation in ~/ai/spec-kit/workflows/README.md. "
    ++ "Retain the complete independent report. If no reviewer finishes, keep the gate open."

def reviewsOf (run workflow step : String) (taken : Bool) : List (String × Json) :=
  let clerk := (Table.clerkReviews.lookup workflow).getD []
  let session := (Table.sessionReviews.lookup workflow).getD []
  let ahead := if !taken || (clerk ++ session).isEmpty then [] else
    [("review_gates", Json.mkObj ((if session.isEmpty then [] else
        [("you_start_the_reviewer", Json.mkObj [("gates", toJson session), ("rule", .str (bySession run))])])
      ++ (if clerk.isEmpty then [] else
        [("the_clerk_has_it_reviewed", Json.mkObj [("gates", toJson clerk), ("rule", .str (byClerk run))])])))]
  let here := if session.contains step then [("reviewer", Json.str (bySession run))]
    else if clerk.contains step then [("reviewer", Json.str (byClerk run))] else []
  ahead ++ here

/-- Only an admitted execution gate may start a worker. Inspection is read-only. -/
def taskWorker (run action : String) : IO String := do
  let program := (← definitions) / "clerk" / "task_worker.py"
  let child ← IO.Process.output {
    cmd := "/usr/bin/python3",
    args := #["-I", program.toString, action, run] }
  if child.exitCode != 0 then refused s!"Worker unavailable for {run}: {child.stderr.trimAscii}"
  return child.stdout.trimAscii.toString

def enterExecution (state : Json) : IO Unit := do
  unless get state "workflow_id" == .str "owner-sdd" && get state "status" == .str "paused" &&
      ((text (get state "current_step_id")).splitOn ":").contains "execute" do return
  let run := text (← needed state "run_id")
  let file := (← runDirectory run) / "binding.json"
  unless ← Stage.isFile file do
    let inputs ← runInputs run
    let feature := text (get inputs "feature_directory")
    let tasks := Stage.listed (text (get inputs "task_ids"))
    if feature.isEmpty || tasks.isEmpty then return
    let path ← Stage.featurePlan feature
    let source ← Stage.quietly ["show", "HEAD:" ++ path]
    if source.exitCode != 0 then return
    let raw := source.stdout
    if !(raw.contains "token_budget" || raw.contains "Token budget") then return
    let some unit := (← IO.ofExcept (Stage.planned raw)).find? (fun u => u.tasks == tasks) | return
    if unit.limits.isEmpty then return
    let child ← IO.Process.output {
      cmd := (← IO.appPath).toString,
      args := #["stage", "bind", run, "", ""] }
    if child.exitCode != 0 then refused child.stderr
  if ← Stage.isFile file then
    let unit ← loadJson file
    if Reap.has (get unit "budget") "token_limits" then discard <| taskWorker run "start"

def describe (initial : Json) (context : Bool := false) (holder : String := "") : IO Json := do
  let mut state := initial
  let run := text (← needed state "run_id")
  let workflow := text (get state "workflow_id")
  let mut contract : Option Json := none
  let directory ← runDirectory run
  if !holder.isEmpty then
    requireRunOrder state
    let attempted := "speckit-flow next " ++ run ++ " " ++ Stage.shell ["--holder"] ++ " " ++ holder
    requireNativeMain attempted (runNativeMainApplies run)
    let gate := get state "gate"
    let guarded ← do
      if ← isGuarded workflow (text (get gate "step_id")) (some state) then pure true
      else pure (get state "status" == .str "failed" && guardedStep workflow (text (get state "current_step_id")))
    if implementation.contains workflow && guarded then
      let claim ← runCommissionContext run state
      let closed ← Stage.requireCommission true claim attempted
      let mut order ← delegationContract state holder closed
      let path := directory / "operation-contract.json"
      let mut digest : Option String := none
      if ← Stage.isFile path then
        let existing ← Occurrence.kept path
        let kept := get existing "contract"
        if ["run", "occurrence", "holder", "commission_sha256"].all fun field => get kept field == get order field then
          order := kept
          digest := some (text (get existing "sha256"))
      let stamp ← match digest with
        | some known => pure known
        | none => do
          let made ← Investigation.stamp order
          Investigation.store path (Json.mkObj [("contract", order), ("sha256", .str made)])
          pure made
      contract := some (Json.mkObj [("sha256", .str stamp), ("locator", .str path.toString), ("contract", order)])
    IO.FS.writeFile (directory / "holder") (holder ++ "\n")
    IO.FS.writeFile (directory / "handed") s!"{(← handovers directory) + 1}\n"
    let mut assignment := assignmentLine holder
    if let some info := contract then
      assignment := assignment ++ s!" Operation contract {text (get info "locator")} sha256:{text (get info "sha256")}."
    state := state.mergeObj (Json.mkObj [("assignment", .str assignment)])
  let mut gate := get state "gate"
  let inputs ← runInputs run
  let bound := bindingKeys.filterMap fun key =>
    match inputs.getObjVal? key with
    | .ok value => if workflow != "owner-sdd" || truthy value then some (key, value) else none
    | .error _ => none
  state := state.mergeObj (Json.mkObj [("work_unit", ← needed inputs "work_unit"), ("binding", Json.mkObj bound)])
  let predecessor := text (get inputs "supersedes")
  if !predecessor.isEmpty then state := state.mergeObj (Json.mkObj [("supersedes", .str predecessor)])
  let mut resume ← workContext run
  if !predecessor.isEmpty then resume := resume.mergeObj (Json.mkObj [("predecessor", ← workContext predecessor)])
  if context && !(Reap.names (get resume "missing")).contains "work" then
    resume := resume.mergeObj (Json.mkObj [("current_work", .str (← IO.FS.readFile (text (get resume "work"))))])
  state := state.mergeObj (Json.mkObj [("resume_context", resume)])
  if ← Stage.isFile (directory / "binding.json") then
    let unit ← loadJson (directory / "binding.json")
    state := state.mergeObj (Json.mkObj [("bound_unit", Stage.workerBinding unit)])
    let budget := get unit "budget"
    if Reap.has budget "token_limits" then
      state := state.setObjVal! "worker" (.str (← taskWorker run "status"))
    if truthy budget then
      let now ← Reap.clock
      let used := Json.num ⟨Stage.Clock.tenths ((Stage.Clock.read budget).used now), 1⟩
      state := state.mergeObj (Json.mkObj (("used_hours", used) :: (← OpenMath.Speckit.idleSince budget)))
      if let some trailer := Stage.budgetTrailer budget now then
        state := state.mergeObj (Json.mkObj [("budget_trailer", .str trailer)])
      let limit ← needed budget "hours"
      if Stage.Clock.totalMillis budget now > Stage.Clock.millis limit 3600000 then
        let earlier := if Reap.has budget "earlier_hours" then [("earlier_hours", get budget "earlier_hours")] else []
        state := state.mergeObj (Json.mkObj [("over_budget", Json.mkObj ([
          ("used_hours", used), ("budget_hours", limit), ("result", .str "task_too_large")] ++ earlier))])
  let status := text (← needed state "status")
  if status == "failed" then
    let failed := get (← needed (← loadJson (directory / "state.json")) "step_results") (text (get state "current_step_id"))
    if get failed "type" == .str "shell" && (get failed "output").getObj?.toOption.isSome then
      state := state.mergeObj (Json.mkObj [("failure_output", get failed "output")])
  let reason := text (get inputs "block_reason")
  let mut execution := if status == "paused" then (if truthy gate then "ready" else "engine_paused") else status
  if !reason.isEmpty && status == "paused" && truthy gate then
    execution := "blocked_dependency"
    state := state.mergeObj (Json.mkObj [("block", Json.mkObj [("reason", .str reason)])])
  let turn ← turnOf run state inputs
  let place := if turn.status == .asked then occurrence gate else text (get state "current_step_id")
  if ← Stage.isFile (Stage.unpublishedRecord run) then
    if let .ok kept := Json.parse (← IO.FS.readFile (Stage.unpublishedRecord run)) then
      state := state.mergeObj (Json.mkObj [("unpublished_unit", kept)])
  let commands := (Turn.offers turn).map (turnCommand run place workflow inputs)
  state := state.mergeObj (Json.mkObj (commands.map fun (name, words) => (name, toJson words)))
  if let some (_, words) := commands.head? then
    state := state.mergeObj (Json.mkObj [("next_command", toJson words)])
  if turn.retired then return state.mergeObj (Json.mkObj [("execution_state", .str "retired_workflow")])
  state := state.mergeObj (Json.mkObj [("execution_state", .str execution)])
  if status == "paused" && truthy gate then
    state := state.mergeObj (Json.mkObj ([("occurrence_id", .str place)]
      ++ reviewsOf run workflow (stepName (text (get gate "step_id"))) (!holder.isEmpty)))
    if get gate "step_id" == .str "clarify" then
      gate := gate.mergeObj (Json.mkObj [("message", .str (text (← needed gate "message") ++
        " Resolve ambiguity autonomously, with your best judgement, from existing evidence; do not invoke interactive questioning."))])
      state := state.mergeObj (Json.mkObj [("gate", gate)])
  if let some info := contract then
    state := state.mergeObj (Json.mkObj [("operation_contract", info)])
  else if holder.isEmpty then
    let path := directory / "operation-contract.json"
    if ← Stage.isFile path then
      if let .ok saved ← (Occurrence.kept path).toBaseIO then
        state := state.mergeObj (Json.mkObj [("operation_contract",
          saved.mergeObj (Json.mkObj [("locator", .str path.toString)]))])
  return state

structure Shape where
  options : List String := []
  flags : List String := []
  least : Nat := 0
  most : Nat := 0

structure Args where
  command : String
  flags : List String := []
  options : List (String × String) := []
  positionals : List String := []

def Args.option (args : Args) (name : String) : Option String := args.options.reverse.lookup name

def Args.every (args : Args) (name : String) : List String := (args.options.filter (·.1 == name)).map (·.2)

def Args.flag (args : Args) (name : String) : Bool := args.flags.contains name

def Args.position (args : Args) (index : Nat) : String := args.positionals.getD index ""

def checkpoint : List String := ["path", "message"]

def proofCommands : List String := Proof.actions.map (·.1)

def shapes : List (String × Shape) :=
  [("start", { options := ["workflow", "supersede", "feature", "tasks", "plan-revision", "domain", "authority", "allocation",
      "lean-project", "statement-module", "proposition", "statement-run", "solution-module", "parent", "budget", "request",
      "param", "holder"], flags := ["commission-first"], least := 1, most := 1 }),
   ("list", { flags := ["all"] }), ("lanes", { most := 0 }), ("reclaim", { most := 0 }),
   ("allocate", { options := ["lanes", "holder"], flags := ["check"], most := 1 }),
   ("assign", { options := ["busy"], least := 1, most := 1 }),
   ("next", { options := ["holder"], least := 1, most := 1 }),
   ("receive", { least := 1, most := 1 }),
   ("advance", { options := ["plan-revision", "authority", "allocation", "decomposition"] ++ checkpoint, least := 3, most := 3 }),
   ("review", { least := 1, most := 1 }),
   ("reviewer", { options := ["writer"], flags := ["availability"], most := 1 }),
   ("publish-review", { least := 1, most := 1 }), ("file", { least := 1, most := 1 }),
   ("block", { least := 3, most := 3 }), ("unblock", { least := 3, most := 3 }),
   ("bind", { options := ["feature", "tasks"], least := 1, most := 1 }),
   ("resume", { options := ["plan-revision", "authority", "allocation"] ++ checkpoint, least := 1, most := 1 }),
   ("check-proof", { options := ["report"], flags := ["attempt"], least := 1, most := 1 }),
   ("attempt", { least := 1, most := 1 }), ("check-reduction", { least := 1, most := 1 }),
   ("construction-assignment", { least := 1, most := 1 }), ("prepare-statement", { least := 1, most := 1 })]
  ++ proofCommands.map fun name => (name, { least := 1, most := 1 })


def usage (problem : String) : IO α := do
  IO.eprintln ("usage: speckit-flow {" ++ ",".intercalate (shapes.map (·.1)) ++ "} ...")
  IO.eprintln s!"speckit-flow: error: {problem}"
  halt 2

def parse (shape : Shape) (words : List String) (initial : Args) : Except String Args := do
  let mut args := initial
  let mut pending : Option String := none
  let mut literal := false
  for word in words do
    if let some name := pending then
      args := { args with options := args.options ++ [(name, word)] }
      pending := none
    else if literal || !word.startsWith dashes then
      args := { args with positionals := args.positionals ++ [word] }
    else if word == dashes then literal := true
    else
      let stated := (String.ofList (word.toList.drop 2)).splitOn "="
      let name := stated.headD ""
      if shape.flags.contains name && stated.length == 1 then args := { args with flags := args.flags ++ [name] }
      else if shape.options.contains name then
        if stated.length == 1 then pending := some name
        else args := { args with options := args.options ++ [(name, "=".intercalate (stated.drop 1))] }
      else throw s!"unrecognized arguments: {word}"
  if let some name := pending then throw s!"argument {dashes}{name}: expected one argument"
  if args.positionals.length < shape.least then throw "the following arguments are required"
  if args.positionals.length > shape.most then
    throw s!"unrecognized arguments: {" ".intercalate (args.positionals.drop shape.most)}"
  return args

def stage (arguments : List String) : IO UInt32 := do
  let child ← IO.Process.spawn { cmd := (← IO.appPath).toString, args := ("stage" :: arguments).toArray }
  child.wait

def workflowParameters (workflow : String) (values : List String) : IO (List (String × String)) := do
  let fields := entries (get (← IO.ofExcept (Json.parse Table.parameters)) workflow)
  let mut supplied : List (String × String) := []
  for raw in values do
    let parts := raw.splitOn "="
    let key := parts.headD ""
    if parts.length < 2 || (fields.lookup key).isNone || (supplied.lookup key).isSome then
      refused s!"Expected a declared, unique {dashes}param NAME=VALUE for {workflow} (got {key})."
    supplied := supplied ++ [(key, "=".intercalate (parts.drop 1))]
  for (key, spec) in fields do
    let value := (supplied.lookup key).getD (text (get spec "default"))
    if (supplied.lookup key).isNone then supplied := supplied ++ [(key, value)]
    if truthy (get spec "required") && (Orchestrator.strip value).isEmpty then
      refused s!"{workflow} requires {dashes}param {key}=VALUE."
    if Reap.has spec "enum" && !(Reap.names (get spec "enum")).contains value then
      refused s!"Invalid {key} for {workflow}. Choose from {quotedList (Reap.names (get spec "enum"))}."
  return supplied

def owns (row : Json) (identity : String) : IO Bool := do
  return (← workIdentity (text (← needed (← runInputs (text (get row "run_id"))) "work_unit"))) == identity

def stopped (row : Json) : Bool := ["completed", "aborted"].contains (text (get row "status"))

def refuseActive (identity : String) (found : List Json) (detail : String) : IO α := do
  let ids := ", ".intercalate (found.map fun row => s!"{text (get row "run_id")} ({text (get row "workflow_id")})")
  refused s!"An existing native run owns {identity}: {ids}. {detail}"

def recoverDetail : String :=
  "Recover it with speckit-flow next RUN_ID; do not restart it under another workflow."

def differs (recorded : Json) (binding : List (String × String)) (skip : List String := []) : Bool :=
  binding.any fun (key, value) => !skip.contains key && get recorded key != .str value

def claimFor (workflow identity : String) (feature tasks : Option String) (run : Option String) : Stage.Claim :=
  { workflow, identity,
    feature := (feature.bind Stage.filled).orElse fun _ =>
      if identity.startsWith "specs/" then some ((identity.splitOn ":").headD "") else none,
    tasks := ((tasks.bind Stage.filled).map fun stated => stated.splitOn ",").getD [], run }

def relativePath (value : String) : Bool :=
  !value.isEmpty && !value.startsWith "/" && (value.splitOn "/").all fun part => part != "" && part != "." && part != ".."

def followed (successors : List (String × String)) (run : String) : String := Id.run do
  let mut target := run
  for _ in successors do
    match successors.lookup target with
    | some next => target := next
    | none => break
  return target

def ownedRemote (workflow : String) : IO (Option String) := do
  if !Owners.owning.contains workflow then return none
  match ← Stage.destination.toBaseIO with
  | .ok (some remote) => return some (← Stage.git ["remote", "get-url", "--push", remote])
  | _ => return none

def introduced (state : Json) (workflow holder : String) : IO Json := do
  enterExecution state
  let shown ← describe state true holder
  return shown.mergeObj (Json.mkObj (reviewsOf (text (← needed state "run_id")) workflow "" true))

def disown (workflow run : String) : IO Unit := do
  if let some url ← ownedRemote workflow then Owners.drop url run

def begun (claim : Stage.Claim) (replaces : List String) (arguments : List String) : IO Json := do
  let some url ← ownedRemote claim.workflow | engine arguments
  let run ← Owners.fresh
  Owners.admit url (Owners.entry claim.workflow claim.identity claim.feature claim.tasks run (← Owners.clock)) replaces
  match ← (engine arguments (some run)).toBaseIO with
  | .ok state =>
    if stopped state then Owners.drop url run
    return state
  | .error problem =>
    if !(← ((".specify/workflows/runs" : System.FilePath) / run / "state.json").pathExists) then Owners.drop url run
    throw problem

def start (args : Args) (sharedRuns : List Json) (successors : List (String × String)) : IO Unit := do
  let mut workflow := (args.option "workflow").getD "owner-sdd"
  let mut feature := args.option "feature"
  let mut tasks := args.option "tasks"
  let mut supersede := args.option "supersede"
  let holder := (args.option "holder").getD ""
  let revision := args.option "plan-revision"
  let domain := args.option "domain"
  let authority := args.option "authority"
  let statementRun := args.option "statement-run"
  let solution := args.option "solution-module"
  let parent := args.option "parent"
  let request := args.option "request"
  let budget := args.option "budget"
  let mut identity ← workIdentity (args.position 0)
  if workflow == "owner-sdd" then
    if let some { feature := named, tasks := listed, artifact := none } := featureUnit identity then
      if featureNamed named then
        if ((feature.bind Stage.filled).getD named, (tasks.bind Stage.filled).getD listed) != (named, listed) then
          refused "Use the exact task scope of the native assignment."
        feature := some named
        tasks := some listed
  let mut binding : List (String × String) := [("feature_directory", feature), ("task_ids", tasks),
    ("plan_revision", revision), ("domain", domain), ("plan_authority", authority),
    ("allocation", args.option "allocation"), ("lean_project", args.option "lean-project"),
    ("statement_module", args.option "statement-module"), ("proposition", args.option "proposition"),
    ("statement_run", statementRun), ("solution_module", solution), ("parent_run", parent), ("request", request),
    ("attempt_budget", budget)].filterMap fun (key, value) => value.map fun found => (key, found)
  let keys := binding.map (·.1)
  let mathematical := domain.any Proof.domains.contains
  let present := fun (value : Option String) => (value.bind Stage.filled).isSome
  if workflow == "research-task" then
    let mut required := ["feature_directory", "task_ids", "plan_revision", "domain", "plan_authority", "allocation"]
    let mut proof := Json.null
    if mathematical then
      required := required ++ ["statement_run", "solution_module", "attempt_budget"]
      if !present statementRun || !present solution then
        refused ("Mathematical proof requires " ++ dashes ++ "statement-run for a completed statement workflow and "
          ++ dashes ++ "solution-module.")
      proof ← match check Proof.proofAssignment (Json.mkObj [("solution_module", .str (solution.getD "")),
          ("budget", (budget.map Json.str).getD .null)]) with
        | .ok found => pure found
        | .error _ => refused ("Mathematical proof requires " ++ dashes ++ "solution-module and " ++ dashes ++ "budget from 1 to 20.")
    if !Stage.sameSet keys required || (Orchestrator.strip (authority.getD "")).isEmpty then
      refused ("Bind the assigned task with " ++ ", ".intercalate (["feature", "tasks", "plan-revision", "domain"].map (dashes ++ ·))
        ++ s!", {dashes}authority and {dashes}allocation.")
    let listed := (tasks.getD "").splitOn ","
    if !taskIds (tasks.getD "") then refused "Use exact ordered Spec Kit task IDs."
    if (Stage.unique listed).length != listed.length then refused "Assigned task IDs must be distinct."
    if !Stage.hex40 (revision.getD "") then refused "Use the actual approved planning commit SHA."
    if !relativePath (feature.getD "") then refused "Use a repository-relative native feature directory."
    identity := s!"{feature.getD ""}:{tasks.getD ""}"
    if mathematical then
      let stated := Json.mkObj (("work_unit", Json.str identity) :: (Proof.assignmentInputs.filter (· != "work_unit")).map
        fun key => (key, Json.str ((binding.lookup key).getD "")))
      let assignment ← match check Proof.mathAssignment stated with
        | .ok found => pure found
        | .error problem => refused problem
      discard <| Proof.statementOutput (statementRun.getD "") assignment proof
  else if workflow == "owner-sdd" && !binding.isEmpty then
    if !Stage.sameSet keys ["feature_directory", "task_ids"] || !featureNamed (feature.getD "") || !taskIds (tasks.getD "") then
      refused s!"Bind one planned owner-sdd unit with {dashes}feature and {dashes}tasks."
    identity := s!"{feature.getD ""}:{tasks.getD ""}"
  else if workflow == "research-plan" then
    let mut required := ["feature_directory", "domain", "plan_authority", "allocation"]
    if mathematical then
      required := required ++ ["task_ids", "plan_revision", "lean_project", "statement_module", "proposition"]
      if !(["lean_project", "statement_module", "proposition", "task_ids", "plan_revision"].all fun key =>
          present (binding.lookup key)) then
        refused ("Mathematical statement work requires " ++ ", ".intercalate
          (["tasks", "plan-revision", "lean-project", "statement-module"].map (dashes ++ ·)) ++ s!" and {dashes}proposition.")
    if !Stage.sameSet keys required || (Orchestrator.strip (authority.getD "")).isEmpty then
      refused ("Bind an authorized planning assignment with " ++ ", ".intercalate
        (["feature", "domain", "authority"].map (dashes ++ ·)) ++ s!" and {dashes}allocation.")
    if !relativePath (feature.getD "") then refused "Use a repository-relative native feature directory."
    if mathematical then
      let stated := Json.mkObj (("work_unit", Json.str identity) :: binding.map fun (key, value) => (key, Json.str value))
      let supplied ← match check Proof.statementDefinition stated with
        | .ok found => pure found
        | .error problem => refused problem
      discard <| Proof.leanProject (text (get supplied "lean_project"))
  else if workflow == "decompose" then
    if !Stage.sameSet (keys.filter (· != "task_ids")) ["parent_run", "feature_directory"] then
      refused s!"Bind the decomposition with {dashes}parent, {dashes}feature and, for a unit of a task list, {dashes}tasks."
    if tasks.any fun stated => !taskIds stated then refused "Use exact ordered Spec Kit task IDs."
    let waiting ← current (parent.getD "")
    if get waiting "workflow_id" != .str "owner-sdd" || get waiting "status" != .str "paused"
        || !((text (get (get waiting "gate") "step_id")).splitOn ":").contains "await-decomposition" then
      refused "A decomposition belongs to an owner-sdd run that waits at await-decomposition."
    match ← decompositionUnit (parent.getD "") with
    | none =>
      if tasks.isSome || !featureNamed (feature.getD "") then
        refused ("The waiting run has no task list. Name only the new feature directory that receives it: "
          ++ s!"{dashes}feature specs/NAME, without {dashes}tasks.")
      let path := (feature.getD "") ++ "/plan.json"
      if (← System.FilePath.pathExists path) || (← shownAt (← here) path).isSome then
        refused s!"{path} exists. The decomposition of a run without a task list creates a new task list."
    | some unit =>
      if unit != (feature.getD "", tasks.getD "") || tasks.isNone then
        refused "A decomposition must retain the waiting owner's exact unit."
    identity := s!"decompose:{parent.getD ""}:{(tasks.bind Stage.filled).getD "unit"}"
  else if workflow == "review" then
    let record := ((request.getD "") : System.FilePath) / "request.json"
    if keys != ["request"] || !(← Stage.isFile record) then
      refused s!"Bind a review with {dashes}request REVIEW_DIRECTORY, the directory that holds request.json."
    identity := s!"{identity}@{← Orchestrator.fileDigest record}"
  else if !binding.isEmpty then
    refused "Feature/task binding options belong to the research planning/execution and decomposition workflows."
  requireLocalOrder workflow (Json.mkObj ((binding.map fun (key, value) => (key, Json.str value))
    ++ [("work_unit", .str identity), ("supersedes", (supersede.map Json.str).getD .null)]))
  let parameters ← workflowParameters workflow (args.every "param")
  if parameters.any fun (key, _) => keys.contains key then refused "A public parameter duplicates a bound input."
  binding := (binding.filter fun (key, _) => (parameters.lookup key).isNone) ++ parameters
  let nativeInputs := binding.flatMap fun (key, value) => ["--input", s!"{key}={value}"]
  let active := sharedRuns.filter fun row => (successors.lookup (text (get row "run_id"))).isNone
  if args.flag "commission-first" then
    if workflow != "owner-sdd" || !binding.isEmpty || supersede.isSome || holder.isEmpty then
      refused s!"{dashes}commission-first requires a fresh owner-sdd allocation with a holder."
    let admitted := (← Stage.findMatching true { workflow, identity, feature := none, tasks := [], run := none }).closed
    for row in active do
      if !stopped row && (admitted.isNone || get row "workflow_id" != .str investigationWorkflow) then
        if ← owns row identity then refused "An open run now owns this allocation. Use its current lane and holder."
    if admitted.isNone then workflow := investigationWorkflow
  let wanted := (tasks.getD "").splitOn ","
  if workflow == "research-task" then
    let own ← checkout
    for root in ← worktrees do
      if (← Driver.resolved root) == own then continue
      let mut states : List Json := []
      for record in ← runRecords ((root : System.FilePath) / ".specify/workflows/runs") do
        states := states ++ [← loadJson record]
      let replaced := states.map fun state => text (get (get state "inputs") "supersedes")
      for other in states do
        let assigned := get other "inputs"
        if get other "workflow_id" == .str "research-task" && !stopped other
            && !replaced.contains (text (get other "run_id")) && some (text (get assigned "feature_directory")) == feature
            && ((text (get assigned "task_ids")).splitOn ",").any wanted.contains then
          refused s!"An overlapping assigned task already has native run {text (get other "run_id")} in {root}."
    for row in active do
      if some (text (get row "run_id")) == supersede || stopped row then continue
      let existing ← runInputs (text (get row "run_id"))
      if get row "workflow_id" == .str "research-task" && some (text (get existing "feature_directory")) == feature
          && get existing "work_unit" != .str identity && ((text (get existing "task_ids")).splitOn ",").any wanted.contains then
        refused "An overlapping assigned task already has a native run."
  if workflow == "openmath-orchestrator" then
    let cycles := active.filter fun row => get row "workflow_id" == .str "openmath-orchestrator" && !stopped row
      && some (text (get row "run_id")) != supersede
    if cycles.length > 1 then
      refused ("Open cycles " ++ ", ".intercalate (cycles.map fun row => text (get row "run_id"))
        ++ " drive one fleet; complete all but one.")
    if let some cycle := cycles.head? then
      supersede := some (text (get cycle "run_id"))
      identity ← workIdentity (text (← needed (← runInputs (text (get cycle "run_id"))) "work_unit"))
  let attempted := "speckit-flow start " ++ dashes ++ s!"workflow {workflow} {identity}"
  let claim := fun (run : Option String) => claimFor workflow identity feature tasks run
  if let some old := supersede then
    let predecessor ← current old
    let previous ← runInputs old
    let before := text (get predecessor "workflow_id")
    let status := text (get predecessor "status")
    let lapse := Successor.refusal old (Successor.path (← stopOf old predecessor previous))
    if (Table.prose ++ ["owner-sdd", "decompose"]).contains workflow then
      if (← workIdentity (text (← needed previous "work_unit"))) != identity then
        refused "Use the predecessor's original work-unit identity."
      let recorded ← loadJson ((← runDirectory old) / "state.json")
      let results := get recorded "step_results"
      let data := get (get (get results "git-commit-write-tasks") "output") "data"
      let unpublished := workflow == "decompose" && before == "decompose" && status == "completed"
        && get (get (get results "plan-decomposition") "output") "choice" == .str "decomposed"
        && (get data "commit").isNull && !Reap.has data "skipped"
      let unselected := Table.prose.contains before && Table.prose.contains workflow && before != workflow
        && status == "paused" && get predecessor "current_step_id" == .str "intake"
        && (entries results).all fun (key, _) => key == "intake"
      let mut correction := false
      if Table.prose.contains workflow && status == "completed" && before == workflow then
        if let some { feature := named, tasks := listed, artifact := some _ } := featureUnit identity then
          let closed ← Stage.requireCommission true
            { workflow, identity, feature := some named, tasks := listed.splitOn ",", run := none } s!"correct completed {old}"
          correction ← authorizesCorrection (← needed closed "commission") workflow identity old
      if !unpublished && !unselected && !correction then
        if before != workflow then refused s!"Run {old} belongs to {before}. Its successor uses the same workflow."
        if let some reason := lapse then refused reason
    else if !["research-task", "research-plan", "openmath-orchestrator", "disk-repair"].contains workflow then
      if before != workflow then refused s!"Run {old} belongs to {before}. Its successor uses the same workflow."
      if (← workIdentity (text (← needed previous "work_unit"))) != identity then
        refused "Use the predecessor's original work-unit identity."
      if let some reason := lapse then refused reason
    if workflow == "openmath-orchestrator" then
      if (← workIdentity (text (← needed previous "work_unit"))) != identity then
        refused "Use the predecessor's original cycle identity."
    let formerly := Proof.domains.contains (text (get previous "domain"))
    if before == "research-plan" && formerly then
      if workflow != "research-plan" || get previous "work_unit" != .str identity || differs previous binding ["allocation"]
          || (lapse.isSome && !(← legacyStatement predecessor previous)) then
        refused "A statement successor requires the original retired or lapsed producer and its unchanged assignment."
    if before == "research-task" then
      let same := fun (key : String) => get previous key == ((binding.lookup key).map Json.str).getD .null
      if formerly then
        if workflow != "research-task" || domain != some (text (get previous "domain")) then
          refused "A mathematical proof run cannot return to statement planning or change domain."
        let unsettled := status == "failed" && get predecessor "current_step_id" == .str "proposition-not-settled-failure"
        if !(← retiredMathematicalTask predecessor) && !unsettled then
          if let some reason := lapse then refused reason
        let sameTask := same "feature_directory" && same "task_ids"
        if unsettled && !(sameTask && !same "plan_revision") then
          refused "An unsettled proposition gets another proof run only for the same task on a new approved plan revision."
        if !unsettled && !(sameTask && same "plan_revision") then
          refused "Retiring the old mathematical route does not change its assigned task or approved revision."
      else if workflow == "research-task" && same "feature_directory" && same "task_ids" then
        let terminal := status == "failed" && get predecessor "current_step_id" == .str "task-not-complete-failure"
        let reopened := status == "completed" && !same "plan_revision"
        if !terminal && !reopened then
          if let some reason := lapse then refused reason
    if (successors.lookup old).isSome then
      let target := followed successors old
      let existing ← current target
      if get existing "workflow_id" != .str workflow || differs (← runInputs target) binding then
        refused "A different successor already owns this work unit."
      if implementation.contains workflow then discard <| Stage.requireCommission true (claim (some target)) attempted
      output (← describe existing true holder)
      return
    if !["paused", "failed", "completed", "aborted"].contains status then
      refused "The predecessor must be stopped before reassignment."
    for row in active do
      if get row "run_id" != .str old && get row "workflow_id" != .str investigationWorkflow && !stopped row then
        if ← owns row identity then refused "A second live run owns this work unit; reconcile it first."
    if implementation.contains workflow then discard <| Stage.requireCommission true (claim none) attempted
    requireNativeMain attempted (workflowNativeMainApplies workflow)
    let state ← begun (claim none) [old] (["run", (← checkedDefinition workflow).toString, "--input", s!"work_unit={identity}",
      "--input", s!"supersedes={old}"] ++ nativeInputs)
    output (← introduced state workflow holder)
    return
  let mut sameIdentity : List Json := []
  for row in active do
    if !stopped row then
      if ← owns row identity then sameIdentity := sameIdentity ++ [row]
  let named := fun (row : Json) => text (get row "workflow_id")
  let others := sameIdentity.filter fun row => named row != workflow
  let investigations := sameIdentity.filter fun row => named row == investigationWorkflow
  let implementations := sameIdentity.filter fun row => implementation.contains (named row)
  if workflow == investigationWorkflow then
    let unrelated := sameIdentity.filter fun row => !implementation.contains (named row) && named row != investigationWorkflow
    if implementations.length > 1 then
      refuseActive identity implementations ("Competing implementation owners already hold this work unit; "
        ++ "reconcile them before starting its investigation.")
    if !unrelated.isEmpty then refuseActive identity unrelated recoverDetail
  else if implementation.contains workflow then
    if investigations.length > 1 then
      refuseActive identity investigations ("Duplicate systemic investigations already hold this work unit; "
        ++ "reconcile them before implementation.")
    let competing := others.filter fun row => !investigations.contains row
    if !competing.isEmpty then refuseActive identity competing recoverDetail
  else if !others.isEmpty then refuseActive identity others recoverDetail
  let mut found : List Json := []
  for row in active do
    if named row == workflow then
      if ← owns row identity then found := found ++ [row]
  let unfinished := found.filter fun row => !stopped row
  if !unfinished.isEmpty || workflow == investigationWorkflow then
    found := unfinished
    let mut continuing : List Json := []
    for row in unfinished do
      if get row "status" != .str "failed" then continuing := continuing ++ [row]
      else if !exhaustionSteps.contains (text (get (← current (text (get row "run_id"))) "current_step_id")) then
        continuing := continuing ++ [row]
    if !continuing.isEmpty then found := continuing
  if found.length > 1 then
    refused "Multiple existing runs for this work unit; inspect their evidence and select the authoritative run ID."
  let known := found.head?.map fun row => text (get row "run_id")
  if implementation.contains workflow then discard <| Stage.requireCommission true (claim known) attempted
  if let some existing := known then
    if ← legacyStatement (← current existing) (← runInputs existing) then
      refused s!"Statement run {existing} is retired. Supersede it under its original assignment."
    if ← retiredMathematicalTask (← current existing) then
      refused (s!"Mathematical run {existing} is retired. Use {dashes}supersede with the same assignment "
        ++ "and a completed statement workflow.")
    if differs (← runInputs existing) binding then
      refused s!"Existing run {existing} has a different binding. Resume it at its actual native stage."
    let live ← current existing
    enterExecution live
    output (← describe live true holder)
    return
  requireNativeMain attempted (workflowNativeMainApplies workflow)
  if workflow == "owner-sdd" && !binding.isEmpty then
    let unit ← workIdentity (args.position 0)
    let issue := (← Stage.derivedIssue unit feature).getD unit
    if (← stage ["admit-unit", issue, feature.getD "", tasks.getD ""]) != 0 then halt 1
  if workflow == "statement-construction" then discard <| Proof.constructionAssignment identity
  let state ← begun (claim none) [] (["run", (← checkedDefinition workflow).toString,
    "--input", s!"work_unit={identity}"] ++ nativeInputs)
  output (← introduced state workflow holder)

end OpenMath.Speckit
