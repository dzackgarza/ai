import WorkflowCheckpoint

open Lean System OpenMath.Wire

namespace OpenMath.Native

structure Session where
  dir : FilePath
  view : IO.Ref View

def Session.checkpoint (s : Session) (seq : Sequence) : IO Unit := do
  let ctx ← s.view.get
  let file ← save s.dir {ctx.file with execution := {ctx.file.execution with sequence := seq}}
  s.view.set {ctx with file}

def Session.event (s : Session) (step event key : String) (value : Json) : IO Unit :=
  logEvent s.dir event [("step_id",.str step),(key,value)]

def Session.begin (s : Session) (pos : Position) (name : String) (i : Nat) : IO Unit :=
  s.view.modify fun ctx =>
    let file := ctx.file
    let index := if pos.scope.isEmpty then file.execution.offset + i else file.current_step_index
    {ctx with file := {file with current_step_index := index, current_step_id := some (pos.qualify name)}}

/-- Restore a finished subtree's projections without access to the shell. -/
def replay : Nat → Position → List Json → Sequence → View → Except String View
  | 0, _, _, _, _ => throw "Workflow nesting exceeds its definition"
  | fuel+1, pos, steps, seq, ctx => do
    let mut ctx := ctx
    for (step, raw) in steps.zip seq.nodes.toList do
      let node : Node ← fromJson? raw
      let name := text (get step "id")
      let some result := node.result | throw s!"Missing result of {name}"
      unless node.phase == .done do throw s!"Unfinished step {name} cannot be replayed"
      ctx := ctx.record pos name result
      for (child,i) in node.children.toList.zipIdx do
        ctx ← replay fuel (pos.descend name result.type i) (body step result) (← fromJson? child) ctx
    return ctx

def Session.enter (s : Session) (pos : Position) (i : Nat) (step : Json) (code : Code)
    (node : Node) (put : Node → Sequence) : IO Node := do
  let name := text (get step "id")
  let id := pos.qualify name
  s.begin pos name i
  s.checkpoint (put {node with active := true})
  if node.phase == .children then
    let some result := node.result | throw (IO.userError s!"Missing branch result at {id}")
    s.view.modify (·.record pos name result)
    return {node with active := true}
  s.event id "step_started" "type" (get step "type")
  let before ← s.view.get
  let (result,ctx) ← try stepResult before step code
    catch e =>
      let failed : StepResult := {
        type := text (get step "type"), status := .failed, output := Json.mkObj [], error := some e.toString }
      pure (failed,before)
  s.view.set (ctx.record pos name result)
  let nested := if result.status == .completed then body step result else []
  let next := if nested.isEmpty then Node.finish result
    else {phase := Phase.children, active := true, result := some result, children := #[(sequence nested).write]}
  s.checkpoint (put next)
  s.event id "step_completed" "status" (toJson result.status)
  if result.status == .failed then s.event id "step_failed" "error" (toJson result.error)
  return next

def Session.iterate (s : Session) (keys : List String) (nested : List Json)
    (node : Node) (put : Node → Sequence) : IO Node := do
  s.view.modify fun ctx => keys.foldl View.clear ctx
  let next := {node with children := node.children.push (sequence nested true).write}
  s.checkpoint (put next)
  return next

/-- The zipper rebuilds the root for each durable transition. The recursion
    descends through the compiled syntax and each loop has its own bound. -/
def execute (s : Session) :
    Nat → Position → List Json → List Code → Sequence → (Sequence → Sequence) → IO (Sequence × EndState)
  | 0, _, _, _, _, _ => throw (IO.userError "Workflow nesting exceeds its definition")
  | fuel+1, pos, steps, actions, start, restore => do
    let mut seq := start
    unless steps.length == actions.length && seq.nodes.size == steps.length do
      throw (IO.userError "Execution has a different number of steps from its program")
    for ((step,action),i) in (steps.zip actions).zipIdx do
      let node : Node ← IO.ofExcept (fromJson? seq.nodes[i]!)
      if node.phase == .done then
        let done := {nodes := #[seq.nodes[i]!] : Sequence}
        s.view.set (← IO.ofExcept (replay (fuel+1) pos [step] done (← s.view.get)))
        continue
      let write := fun (node : Node) => {seq with nodes := seq.nodes.set! i node.write}
      let put := restore ∘ write
      let mut node ← s.enter pos i step action node put
      let name := text (get step "id")
      let some result := node.result | throw (IO.userError s!"No result at {name}")
      if node.phase == .blocked then return (write node,⟨result.status,result.error⟩)
      if node.phase == .children then
        let nested := body step result
        let childCode := childProgram action result
        let limit := match action with
          | .loop _ _ more _ => more + 1
          | _ => 1
        let mut stop := { : EndState }
        for j in [:limit] do
          if j == node.children.size then
            if !repeatLoop action j (← s.view.get).env then break
            node ← s.iterate (verdictKeys childCode nested) nested node put
          let child ← IO.ofExcept (fromJson? node.children[j]!)
          let update := fun (value : Sequence) =>
            {node with children := node.children.set! j value.write}
          let (finished,outcome) ← execute s fuel (pos.descend name result.type j) nested
            (commands childCode) child (put ∘ update)
          node := update finished
          stop := outcome
          if stop.status != .completed then break
        node := node.settle stop
        s.checkpoint (put node)
        if stop.status != .completed then return (write node,stop)
      seq := write node
    return (seq,{})

def run (dir : FilePath) (program : Program) (file : RunFile) : IO Json := do
  let running ← save dir {file with status := .running, error := none}
  let session := {dir, view := ← IO.mkRef ⟨running,file.execution.initial⟩ : Session}
  let offset := file.execution.offset
  let steps := program.steps.drop offset
  let depth := program.code.ids.length + 1
  let (_,stop) ← execute session depth {} steps ((commands program.code).drop offset)
    file.execution.sequence id
  let last := (← session.view.get).file
  let current ← IO.ofExcept (active depth {} steps last.execution.sequence)
  let saved ← save dir {last with
    status := stop.status, error := stop.error, current_step_id := (current.map (·.id)).orElse (fun _ => last.current_step_id)}
  logEvent dir "workflow_finished" [("status",toJson saved.status)]
  IO.ofExcept (payload saved program.steps)

def resume (id : String) (inputs : Inputs) : IO Json := withRun id fun dir => do
  let file ← read id
  unless [Status.paused,.failed].contains file.status do
    throw (IO.userError s!"Cannot resume run {id} with status {(toJson file.status).compress}")
  let graph ← definition id
  let program ← IO.ofExcept (compile graph)
  verify program file
  let bound ← IO.ofExcept (resolve graph file.inputs inputs)
  run dir program {file with inputs := bound}

def start (source : FilePath) (graph : Json) (inputs : Inputs) (requested : Option String := none) : IO Json := do
  let program ← IO.ofExcept (compile graph)
  let bound ← IO.ofExcept (resolve graph (Json.mkObj []) inputs)
  let id ← match requested <|> ((← IO.getEnv "SPECKIT_WORKFLOW_RUN_ID").bind Stage.filled) with
    | some id => pure id
    | none => Owners.fresh
  let dir ← folder id
  IO.FS.createDirAll dir
  withRun id fun dir => do
    if ← (dir / "state.json").pathExists then throw (IO.userError s!"Run {id} already exists")
    let stamp ← now
    let parent := (← IO.FS.realPath source).parent.getD "."
    let tree := {version := 2, sequence := sequence program.steps : Tree}
    let file := {run_id := id, workflow_id := program.workflow, status := Status.created,
                 workflow_dir := parent.toString, inputs := bound, execution := tree,
                 created_at := stamp, updated_at := stamp : RunFile}
    replaceFile (dir / "workflow.yml") (graph.compress ++ "\n")
    run dir program file

end OpenMath.Native
