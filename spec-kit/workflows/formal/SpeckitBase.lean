import Proof
import Occurrence
import Table

open Lean
open OpenMath.Wire
open OpenMath.Contract

namespace OpenMath.Speckit

open OpenMath.Proof (refused halt Native runState runDirectory)

def exhaustionSteps : List String := Table.exhaustion ++ ["analysis-not-complete-failure", "cycle-not-reconciled-failure"]

def implementation : List String := Table.guarded.map (·.1)

def investigationWorkflow : String := "systemic-investigation"

def retired : List String :=
  ["mathematical-research", "lean-formalization", "mathematical-computation", "qual-corpus", "lattice-records",
   "research-contract", "research-infrastructure"]

def shared (workflow : String) : Bool := Table.workflows.contains workflow

def definitions : IO System.FilePath := do
  match ← IO.getEnv "SPECKIT_DEFINITIONS" with
  | some stated => return stated
  | none => return ((← IO.appPath).parent >>= (·.parent) >>= (·.parent) >>= (·.parent) >>= (·.parent)).getD "."

def definitionFile (workflow : String) : IO System.FilePath := do
  return (← definitions) / (workflow ++ ".yml")

def checkedDefinition (workflow : String) : IO System.FilePath := do
  let source ← definitionFile workflow
  let manifest ← Driver.readJson ((← definitions) / "formal" / "manifest.json")
  let expected := get (get manifest "native") (workflow ++ ".yml")
  let found ← if ← Stage.isFile source then pure (Json.str (← Orchestrator.fileDigest source)) else pure .null
  if found == .null || found != expected then
    refused s!"{workflow} differs from its compiled Lean definition. Run just generate-workflows in ~/ai."
  return source

def engine (arguments : List String) (run : Option String := none) : IO Json := do
  let directory := (← IO.currentDir).toString
  let root := if (← IO.getEnv "SPECIFY_INIT_DIR").any (· != "") then #[("SPECIFY_INIT_DIR", some directory)] else #[]
  let env := root ++ (run.map fun named => ("SPECKIT_WORKFLOW_RUN_ID", some named)).toArray
  let child ← IO.Process.spawn { cmd := "specify", args := (["workflow"] ++ arguments ++ ["--json"]).toArray, env, stdin := .null, stdout := .piped, stderr := .inherit }
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let code ← child.wait
  let value ← match Json.parse (← IO.ofExcept out.get) with
    | .ok found => pure found
    | .error _ => refused s!"Spec Kit returned no valid JSON (exit {code})."
  if code != 0 && !Reap.has value "run_id" then halt code
  return value

def interruption : String :=
  "import sys\n" ++
  "from pathlib import Path\n" ++
  "from specify_cli.workflows.engine import RunState, RunStatus\n" ++
  "state = RunState.load(sys.argv[1], Path.cwd())\n" ++
  "state.status = RunStatus.PAUSED\n" ++
  "state.save()\n" ++
  "state.append_log({'event': 'workflow_interrupted'})\n"

def recordInterruption (run : String) : IO Unit := do
  let located ← IO.Process.output { cmd := "sh", args := #["-c", "command -v specify"] }
  let first := (Stage.lines (← IO.FS.readFile (Orchestrator.strip located.stdout))).headD ""
  let interpreter := (Stage.after "#!" first).getD first
  let child ← IO.Process.spawn { cmd := interpreter, args := #["-c", interruption, run] }
  let code ← child.wait
  if code != 0 then refused s!"Command '{interpreter} -c' returned non-zero exit status {code}."

partial def indented (depth : Nat) : Json → String
  | .arr items =>
    if items.isEmpty then "[]" else
    let pad := String.ofList (List.replicate (2 * (depth + 1)) ' ')
    let close := String.ofList (List.replicate (2 * depth) ' ')
    "[\n" ++ ",\n".intercalate (items.toList.map fun item => pad ++ indented (depth + 1) item) ++ "\n" ++ close ++ "]"
  | .obj fields =>
    if fields.isEmpty then "{}" else
    let pad := String.ofList (List.replicate (2 * (depth + 1)) ' ')
    let close := String.ofList (List.replicate (2 * depth) ' ')
    "{\n" ++ ",\n".intercalate (fields.toList.map fun (key, value) =>
      pad ++ (Json.str key).compress ++ ": " ++ indented (depth + 1) value) ++ "\n" ++ close ++ "}"
  | value => value.compress

def output (value : Json) : IO Unit := do
  IO.println (indented 0 value)
  if ["failed", "aborted"].contains (text (get value "status")) then halt 1

def current (run : String) : IO Json := do
  let state ← engine ["status", run]
  let workflow := text (get state "workflow_id")
  if !shared workflow && !retired.contains workflow then refused "Not a run of a shared workflow."
  return state

def runInputs (run : String) : IO Json := do
  let path : System.FilePath := ".specify/workflows/runs"
  let state ← IO.ofExcept (Json.parse (← IO.FS.readFile (path / run / "state.json")))
  match state.getObjVal? "inputs" with
  | .ok found => return found
  | .error _ => refused "'inputs'"

def slugged (value : String) : Bool :=
  match value.splitOn "/" with
  | [owner, name] =>
    let part := fun (piece : String) => !piece.isEmpty && piece.all fun (c : Char) => Stage.wordy c || c == '.' || c == '-'
    part owner && part name
  | _ => false

def issueOf (value : String) : Option (String × Nat) :=
  let bare := (Stage.after "https://github.com/" value).getD value
  let trimmed := if bare.endsWith "/" then String.ofList bare.toList.dropLast else bare
  let split := match trimmed.splitOn "/issues/" with
    | [slug, number] => some (slug, number)
    | _ => match trimmed.splitOn "#" with
      | [slug, number] => some (slug, number)
      | _ => none
  split.bind fun (slug, number) =>
    if slugged slug && !number.isEmpty && number.all Char.isDigit then number.toNat?.map fun count => (slug, count)
    else none

def workIdentity (stated : String) : IO String := do
  let value := Orchestrator.strip stated
  if value.isEmpty then refused "An owning work-unit identity is required."
  match issueOf value with
  | some (slug, number) => return s!"{slug.toLower}#{number}"
  | none => return value

def contractFailure (operation : String) (problem : String) : String :=
  s!"Operation contract {operation} failed: {problem}"

def oriented (receipt : String) : Json :=
  Json.mkObj [("receipt", .str receipt), ("layout_inspected", .bool true), ("governing_documents_read", .bool true),
    ("markdown_paths_scanned", .bool true), ("unfamiliar_files_opened", .bool true),
    ("relevant_documents_read", .bool true)]

def taskRoutes : List String := Stage.taskRoutes

def remoteNames : IO (List String) := do
  return Stage.outputLines (← IO.Process.output { cmd := "git", args := #["remote"] }).stdout

def pushSlug (name : String) : IO String := do
  return Stage.remoteSlug (← IO.Process.output { cmd := "git", args := #["remote", "get-url", "--push", name] }).stdout

def destinationRemote : IO (Option String) := do
  let remotes ← remoteNames
  let mut slugs : List (String × String) := []
  for name in remotes do
    slugs := slugs ++ [(name, ← pushSlug name)]
  let owned := (slugs.filter (·.2 == Stage.target)).map (·.1)
  if let [one] := owned then return some one
  if !owned.isEmpty then return none
  let configured ← IO.Process.output { cmd := "git", args := #["config", "--get", "--bool", "speckit.nativeGit"] }
  if Orchestrator.strip configured.stdout != "true" then return none
  match (slugs.filter fun pair => pair.2.startsWith "dzackgarza/").map (·.1) with
  | [one] => return some one
  | _ => return none

def currentBranch : IO String := do
  return Orchestrator.strip (← IO.Process.output { cmd := "git", args := #["symbolic-ref", "--short", "HEAD"] }).stdout

partial def graphHasNativeGitSteps : Json → Bool
  | .obj fields =>
    let value := Json.obj fields
    (get value "type" == .str "shell" && Stage.nativeSteps (text (get value "run")))
      || fields.toList.any fun pair => graphHasNativeGitSteps pair.2
  | .arr items => items.toList.any graphHasNativeGitSteps
  | _ => false

def definition (run : String) : IO Json := do
  match (← engine ["definition", run]).getObjVal? "definition" with
  | .ok found => return found
  | .error _ => refused "'definition'"

def runNativeMainApplies (run : String) : IO Bool := do
  if (← destinationRemote).isNone then return false
  let frozen := (← runDirectory run) / "workflow.yml"
  if ← Stage.isFile frozen then return Stage.nativeSteps (← IO.FS.readFile frozen)
  return graphHasNativeGitSteps (get (← definition run) "steps")

def workflowNativeMainApplies (workflow : String) : IO Bool := do
  if (← destinationRemote).isNone then return false
  return Stage.nativeSteps (← IO.FS.readFile (← definitionFile workflow))

def requireNativeMain (attempted : String) (applies : IO Bool) : IO Unit := do
  let branch ← currentBranch
  if branch == "main" then return
  if ← applies then
    let found := if branch.isEmpty then "detached HEAD" else branch
    refused s!"Refused {attempted}: native-main preflight requires HEAD on main (found {found})."

def sealedCommission (directory : System.FilePath) : IO (Option Json) := Stage.sealedCommission true directory

def stepTail (step : String) : String := (step.splitOn ":").getLastD ""

def intakeChoice (state : Json) : IO (Option String) := do
  match ← (runState (text (get state "run_id"))).toBaseIO with
  | .error _ => return none
  | .ok found =>
    match (found.steps.lookup "intake").map (·.output) with
    | some output => match get output "choice" with
      | .str choice => return some choice
      | _ => return none
    | none => return none

def guardedStep (workflow step : String) : Bool :=
  ((Table.guarded.lookup workflow).getD []).contains (stepTail step)

def isGuarded (workflow step : String) (state : Option Json := none) : IO Bool := do
  if !guardedStep workflow step then return false
  if workflow == "writing" then
    if let some record := state then
      if (← intakeChoice record) == some "review" then return false
  return true

theorem guarded_listed {workflow step : String} (ok : guardedStep workflow step = true) :
    stepTail step ∈ (Table.guarded.lookup workflow).getD [] := by
  simpa [guardedStep] using ok

def bindingOf (run : String) : IO Json := do
  let path := (← runDirectory run) / "binding.json"
  if ← Stage.isFile path then IO.ofExcept (Json.parse (← IO.FS.readFile path)) else return Json.mkObj []

def runCommissionContext (run : String) (state : Json) : IO Stage.Claim := do
  let inputs ← runInputs run
  let unit ← match get inputs "work_unit" with
    | .str value => pure value
    | _ => refused "'work_unit'"
  let identity ← workIdentity unit
  let binding ← bindingOf run
  let fallback := if identity.startsWith "specs/" then some ((identity.splitOn ":").headD "") else none
  let feature := (Stage.filled (text (get inputs "feature_directory"))).orElse fun _ =>
    (Stage.filled (text (get binding "feature"))).orElse fun _ => fallback
  let stated := Stage.listed (text (get inputs "task_ids"))
  let tasks := if stated.isEmpty then Stage.unitScope binding else stated
  return { workflow := text (get state "workflow_id"), identity, feature, tasks, run := some run }

def unitTasks (line : String) : Option (List String) :=
  (Stage.unitHeading line).map fun found => Stage.commas found.2

def featurePaths (feature : String) (tasks : List String) : IO (List String) := do
  let path := Stage.normal feature ++ "/tasks.md"
  if !(← Stage.isFile path) then return []
  let mut units : List (List String × List String) := []
  for line in Stage.lines (← IO.FS.readFile path) do
    if let some named := unitTasks line then
      units := units ++ [(named, [])]
    else if line.startsWith "Paths:" then
      if let some (named, paths) := units.getLast? then
        if paths.isEmpty then
          units := units.dropLast ++ [(named, (Stage.commas ((Stage.after "Paths:" line).getD "")).filter (· != ""))]
  if !tasks.isEmpty then
    if let some found := units.find? fun unit => Stage.sameSet unit.1 tasks then return found.2
  return (units.head?.map (·.2)).getD []

def occurrence (gate : Json) : String :=
  "/".intercalate (((rows (get gate "scope_path")).map Driver.said) ++ [text (get gate "step_id")])

def surface (first : String) : String :=
  if first.endsWith "/**" then String.ofList (first.toList.take (first.length - 3))
  else String.ofList (((first.splitOn "*").headD "").toList.reverse.dropWhile (· == '/')).reverse

def checkout : IO String := do Driver.resolved (← IO.currentDir).toString

def focused : Json := Json.mkObj [("seconds", toJson (60 : Nat)), ("source", .str "focused-default")]

def delegationContract (state : Json) (holder : String) (closed : Json) : IO Json := do
  let run := text (get state "run_id")
  let claim ← runCommissionContext run state
  let assignment := get (get closed "commission") "assignment"
  let feature := claim.feature.orElse fun _ => Stage.filled (text (get assignment "feature"))
  let binding ← bindingOf run
  let mut paths := Reap.names (get binding "paths")
  if paths.isEmpty then
    if let some directory := feature then
      paths ← featurePaths directory claim.tasks
      if paths.isEmpty then paths := [directory]
  let gate := get state "gate"
  let step := text (get state "current_step_id")
  let place := if truthy gate then occurrence gate else if step.isEmpty then "intake" else step
  if paths.isEmpty then
    refused (s!"Refused holder delegation for {run}: operation contract required (missing assigned paths, " ++
      s!"owner surface, exact advance, expected result, bound or result log for {claim.workflow}).")
  let first := paths.headD ""
  let stated := surface first
  let owner := if stated.isEmpty then feature.getD first else stated
  let options := Reap.names (get gate "options")
  let argv := if truthy gate then ["speckit-flow", "advance", run, place, "<one of gate.options>"]
    else ["speckit-flow", "resume", run]
  let expected := if options.isEmpty then "resumed" else "one of " ++ ", ".intercalate options
  let log := s!".specify/workflows/runs/{run}/state.json"
  let order := Json.mkObj [("kind", .str "initial-implementation"), ("work_type", .str claim.workflow), ("run", .str run),
    ("occurrence", .str place), ("holder", .str holder), ("checkout", .str (← checkout)),
    ("orientation", oriented s!".specify/workflows/runs/{run}/work.md"), ("owner_surface", .str owner),
    ("assigned_paths", toJson paths),
    ("advance", Json.mkObj [("argv", toJson argv), ("expected_result", .str expected), ("result_log", .str log),
      ("bound", focused)]),
    ("commission_sha256", get closed "sha256"),
    ("recovery", Json.mkObj [("kind", .str "next"), ("run", .str run)])]
  match check operation order with
  | .ok found => return found
  | .error problem =>
    refused s!"Refused holder delegation for {run}: operation contract required: {contractFailure "contract" problem}"

def correctiveContract (run : String) (state closed : Json) : IO Unit := do
  let path := (← runDirectory run) / "operation-contract.json"
  if !(← Stage.isFile path) || get state "status" != .str "failed" then return
  let tail := stepTail (text (get state "current_step_id"))
  if !(tail.startsWith "git-commit-" || tail.startsWith "git-push-") then return
  let existing ← match ← (Occurrence.kept path).toBaseIO with
    | .ok saved => pure (get saved "contract")
    | .error _ => return
  if get existing "kind" == .str "corrective-implementation" then return
  let failure := s!".specify/workflows/runs/{run}/state.json"
  let order := existing.mergeObj (Json.mkObj [("kind", .str "corrective-implementation"), ("checkout", .str (← checkout)),
    ("orientation", oriented failure),
    ("advance", Json.mkObj [("argv", toJson ["speckit-flow", "resume", run]), ("expected_result", .str "resumed"),
      ("result_log", .str failure), ("bound", focused)]),
    ("commission_sha256", get closed "sha256"),
    ("recovery", Json.mkObj [("kind", .str "resume"), ("run", .str run)]), ("prior_failure", .str failure)])
  let checked ← match check operation order with
    | .ok found => pure found
    | .error problem => refused (contractFailure "persist" problem)
  Investigation.store path (Json.mkObj [("contract", checked), ("sha256", .str (← Investigation.stamp checked))])

partial def gates (steps : Json) : List Json :=
  (rows steps).flatMap fun step =>
    (if get step "type" == .str "gate" then [step] else [])
      ++ (["steps", "then", "else", "default"].flatMap fun key => gates (get step key))
      ++ ((entries (get step "cases")).flatMap fun pair => gates pair.2)

def connector : String := "chat-on-steroids"

partial def ancestorNamed (pid : Nat) (name : String) : IO Bool := do
  if pid == 0 then return false
  let stat ← IO.FS.readFile s!"/proc/{pid}/stat"
  let inner := "(".intercalate ((stat.splitOn "(").drop 1)
  let pieces := inner.splitOn ")"
  let command := ")".intercalate pieces.dropLast
  if command == name then return true
  let fields := (Driver.squeezed (Orchestrator.strip (pieces.getLastD ""))).splitOn " "
  ancestorNamed ((fields.getD 1 "0").toNat?.getD 0) name

def connectorHosted : IO Bool := do
  if !(← Stage.isFile "package.json") then return false
  let package ← IO.ofExcept (Json.parse (← IO.FS.readFile "package.json"))
  if get package "name" != .str connector then return false
  let groups := (Orchestrator.strip (← IO.FS.readFile "/proc/self/cgroup")).splitOn "/"
  if groups.contains (connector ++ ".service") then return true
  ancestorNamed (← IO.Process.getPID).toNat (String.ofList (connector.toList.take 15))

def variableName (name : String) : Bool :=
  match name.toList with
  | first :: rest =>
    let letter := fun (c : Char) => c.toNat < 128 && (c.isAlpha || c == '_')
    letter first && rest.all fun c => letter c || c.isDigit
  | [] => false

def supervise (run : String) (arguments : List String) : IO UInt32 := do
  let stamp := Orchestrator.strip (← IO.Process.output { cmd := "date", args := #["-u", "+%Y%m%dT%H%M%S"] }).stdout
    ++ "-" ++ toString (← IO.Process.getPID)
  let directory := (← runDirectory run) / "service"
  IO.FS.createDirAll directory
  let out := directory / (stamp ++ ".out")
  let err := directory / (stamp ++ ".err")
  let status := directory / (stamp ++ ".status")
  IO.FS.writeFile out ""
  IO.FS.writeFile err ""
  let names := (Stage.outputLines (← IO.Process.output { cmd := "sh", args := #["-c", "env -0 | tr '\\0' '\\n' | cut -d= -f1"] }).stdout).filter variableName
  let command := ["/bin/sh", "-c", "\"$@\"; code=$?; echo \"$code\" > \"$0\"; exit \"$code\"", status.toString,
    (← IO.appPath).toString, "speckit"] ++ arguments
  let service ← IO.Process.spawn { cmd := "systemd-run", args := (["--user", "--quiet", "--collect", "--wait",
      s!"--unit=speckit-flow-{run}-{stamp}", s!"--working-directory={← IO.currentDir}",
      s!"--property=StandardOutput=file:{out}", s!"--property=StandardError=file:{err}"]
    ++ names.map (fun name => "--setenv=" ++ name) ++ ["--"] ++ command.map fun part => part.replace "$" "$$").toArray }
  let code ← service.wait
  IO.print (← IO.FS.readFile out)
  IO.eprint (← IO.FS.readFile err)
  return code

end OpenMath.Speckit
