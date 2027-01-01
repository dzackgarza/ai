import WorkflowStep
import WorkflowCatalog

open Lean OpenMath.Wire

namespace OpenMath.Native

/-- The runtime and the proof model use the same decoded program. -/
structure Program where
  workflow : String
  steps : List Json
  code : Code
  deriving Inhabited

def commands : Code → List Code
  | .skip => []
  | .seq first rest => first :: commands rest
  | step => [step]

def Program.ofWorkflow (workflow : Workflow) : Program :=
  ⟨workflow.id, Instruction.documents workflow.course, workflow.code⟩

theorem command_coverage (steps : List Instruction) :
    (commands (Instruction.block steps)).length = (Instruction.documents steps).length := by
  induction steps with
  | nil => rfl
  | cons step more ih => simp [Instruction.block, Instruction.documents, commands, ih]

/-- Reuse the elaborated instructions whenever the frozen document is current.
    Older snapshots retain their own control flow and are decoded by the model's loader. -/
def compile (graph : Json) : Except String Program := do
  let name := text (get (get graph "workflow") "id")
  if let some (_,w) := Generate.catalog.find? (·.2.id == name) then
    if graph == w.document then return Program.ofWorkflow w
  let [(workflow,code)] ← OpenMath.load (.arr #[graph]) | throw "Expected one shared workflow"
  return ⟨workflow, rows (get graph "steps"),code⟩

def childProgram (code : Code) (result : StepResult) : Code :=
  match code with
  | .branch _ _ yes no => if get result.output "condition_result" == .bool true then yes else no
  | .loop _ _ _ loop => loop
  | _ => .skip

def repeatLoop (code : Code) (visits : Nat) (env : Env) : Bool :=
  match code with
  | .loop _ guard more _ => visits < more + 1 && guard.eval env
  | _ => false

theorem bounded_repeat {name : String} {guard : Guard} {more visits : Nat}
    {code : Code} {env : Env} (again : repeatLoop (.loop name guard more code) visits env) :
    visits < more + 1 ∧ guard.eval env = true := by
  simpa [repeatLoop] using again

def verdictKeys : Code → List Json → List String
  | .seq head tail, step :: rest =>
    let here := match head with
    | .gate .. => [text (get step "verdict_input")]
    | .branch _ _ a b =>
      verdictKeys a (rows (get step "then")) ++ verdictKeys b (rows (get step "else"))
    | .loop _ _ _ body => verdictKeys body (rows (get step "steps"))
    | _ => []
    here ++ verdictKeys tail rest
  | _, _ => []

def verifySource (seq : Sequence) (steps : List Json) (shared : Bool) : IO Unit := do
  unless seq.nodes.size == steps.length do throw (IO.userError "Workflow step count changed")
  if shared then
    if seq.source.isSome then throw (IO.userError "Unexpected source override in a loop iteration")
    return
  let some source := seq.source | throw (IO.userError "Workflow step source missing")
  if source == (toJson steps).compress then return
  let saved ← IO.Process.run {cmd := "yq",args := #["-o=json","-I=0","."]} (some source)
  unless (← IO.ofExcept (Json.parse saved)) == toJson steps do
    throw (IO.userError "Execution sequence differs from the frozen definition")

def Node.valid (node : Node) (step : Json) : Bool :=
  match node.phase, node.result with
  | .ready, none => node.outcome.isNone && node.children.isEmpty
  | .ready, _ | _, none => false
  | phase, some result =>
    result.type == text (get step "type") && result.output.getObj?.isOk &&
    match phase with
    | .done => !node.active && node.outcome == some .completed && result.status == .completed
    | .blocked => node.children.isEmpty && [Status.failed,.paused].contains result.status &&
        node.outcome == some result.status
    | .children => !node.children.isEmpty && result.status == .completed
    | .ready => false

/-- Validate every saved continuation before shell commands can have effects.
    A later iteration shares its first iteration's source. -/
def verifySequence : Nat → List Json → Sequence → Bool → IO Bool
  | 0, _, _, _ => throw (IO.userError "Execution exceeds the workflow nesting bound")
  | fuel+1, steps, seq, shared => do
    verifySource seq steps shared
    let mut done := true
    for (step, raw) in steps.zip seq.nodes.toList do
      let node : Node ← IO.ofExcept (fromJson? raw)
      let name := text (get step "id")
      unless node.valid step && (done || node.phase == .ready) do
        throw (IO.userError s!"Invalid workflow continuation at {name}")
      if node.phase != .done then done := false
      let some result := node.result | continue
      let nested := body step result
      let limit := if result.type == "do-while" then (get step "max_iterations").getNat?.toOption.getD 0 else 1
      if node.children.size > limit || node.children.isEmpty != nested.isEmpty then
        throw (IO.userError s!"Invalid workflow branch at {name}")
      let mut finished := true
      for (child,i) in node.children.toList.zipIdx do
        unless finished do throw (IO.userError s!"Unfinished earlier iteration of {name}")
        finished ← verifySequence fuel nested (← IO.ofExcept (fromJson? child)) (i != 0)
      if node.phase == .done && !finished then
        throw (IO.userError s!"Completed step {name} has unfinished children")
    return done

def verify (program : Program) (file : RunFile) : IO Unit := do
  if program.workflow != file.workflow_id || file.current_step_index >= program.steps.length ||
      file.execution.offset > file.current_step_index then
    throw (IO.userError "Run position or identity differs from the frozen workflow")
  discard <| verifySequence (program.code.ids.length + 1)
    (program.steps.drop file.execution.offset) file.execution.sequence false

def inspect (args : List String) : IO Json := do
  if let some root := (← IO.getEnv "SPECIFY_INIT_DIR").bind Stage.filled then
    IO.Process.setCurrentDir (← IO.FS.realPath root)
  if !(← Stage.runs.isDir) then
    let repo ← IO.Process.output {cmd := "git", args := #["rev-parse","--show-toplevel"]}
    if repo.exitCode == 0 then IO.Process.setCurrentDir repo.stdout.trimAscii.toString
  match args.filter (· != "--json") with
  | ["status"] =>
    let runs ← listRuns
    return json% {"runs":$runs}
  | ["status",id] => status id
  | ["definition",id] =>
    let graph ← definition id
    return json% {"run_id":$id,"definition":$graph,"workflow_scopes":[]}
  | ["verify",id] =>
    let file ← read id
    let program ← IO.ofExcept (compile (← definition id))
    verify program file
    return json% {"run_id":$id,"workflow_id":$(file.workflow_id),"valid":true}
  | _ => throw (IO.userError "Use speckit workflow status [RUN_ID], definition RUN_ID or verify RUN_ID")

structure EndState where
  status : Status := .completed
  error : Option String := none
  deriving Inhabited

def Node.finish (result : StepResult) : Node :=
  { phase := if result.status = .completed then .done else .blocked
    result := some result, outcome := some result.status, error := result.error }

def Node.settle (node : Node) (stop : EndState) : Node :=
  {node with active := false, outcome := some stop.status, error := stop.error
             phase := if stop.status = .completed then .done else .children}

theorem resume_child {node : Node} {stop : EndState} (unfinished : stop.status ≠ .completed) :
    (node.settle stop).phase = .children ∧ (node.settle stop).result = node.result ∧
    (node.settle stop).children = node.children := by
  simp [Node.settle, unfinished]

theorem leaf_completed {result : StepResult} :
    (Node.finish result).phase = .done ↔ result.status = .completed := by
  simp [Node.finish]

end OpenMath.Native
