import Std.Data.String.ToNat
import Proof
import Load
import WorkflowData
import Execution

open Lean System OpenMath.Wire

namespace OpenMath.Native

/-- The on-disk fields are shared with existing version 2 workflow runs. -/
inductive Status where
  | created | running | paused | failed | aborted | completed
  deriving FromJson, ToJson, Inhabited, BEq, DecidableEq, Repr

inductive Phase where
  | ready | children | blocked | done
  deriving FromJson, ToJson, Inhabited, BEq, DecidableEq, Repr

structure StepResult where
  type : String
  status : Status
  output : Json
  error : Option String := none
  integration : Json := .null
  model : Json := .null
  options : Json := Json.mkObj []
  input : Json := Json.mkObj []
  deriving FromJson, ToJson, Inhabited

structure Node where
  phase : Phase
  active : Bool := false
  result : Option StepResult := none
  outcome : Option Status := none
  error : Option String := none
  children : Array Json := #[]
  deriving Inhabited

instance : FromJson Node where
  fromJson? raw := do
    let fields ← raw.getObj?
    return {
      phase := ← raw.getObjValAs? Phase "phase"
      active := ← (fields.getD "active" (.bool false)).getBool?
      result := ← fromJson? (get raw "result")
      outcome := ← fromJson? (get raw "outcome")
      error := ← fromJson? (get raw "error")
      children := ← (fields.getD "children" (.arr #[])).getArr? }

def Node.write (n : Node) : Json :=
  Json.mkObj <| [("phase",toJson n.phase), ("active",toJson n.active)] ++
    n.result.toList.map (fun v => ("result",toJson v)) ++
    n.outcome.toList.flatMap (fun v => [("outcome",toJson v), ("error",toJson n.error)]) ++
    if n.children.isEmpty then [] else [("children",.arr n.children)]

structure Sequence where
  source : Option String := none
  nodes : Array Json
  deriving Inhabited

instance : FromJson Sequence where
  fromJson? raw := do return ⟨← fromJson? (get raw "source"), ← (get raw "nodes").getArr?⟩

def Sequence.write (s : Sequence) : Json :=
  Json.mkObj <| [("nodes",.arr s.nodes)] ++ s.source.toList.map (fun v => ("source",.str v))

def sequence (steps : List Json) (shared := false) : Sequence :=
  { source := if shared then none else some (toJson steps).compress
    nodes := Array.replicate steps.length (json% {"phase":"ready"}) }

structure Tree where
  version : Nat
  offset : Nat := 0
  initial : Json := Json.mkObj []
  sequence : Sequence
  deriving FromJson, Inhabited

instance : ToJson Tree where
  toJson t := json% {"version":$(t.version),"offset":$(t.offset),
    "initial":$(t.initial),"sequence":$(t.sequence.write)}

structure RunFile where
  run_id : String
  workflow_id : String
  status : Status
  workflow_dir : String
  created_at : String
  updated_at : String
  inputs : Json
  execution : Tree
  current_step_id : Option String := none
  current_step_index : Nat := 0
  step_results : Json := Json.mkObj []
  error : Option String := none
  installed_workflow_id : Option String := none
  installed_registry_root : Option String := none
  deriving FromJson, ToJson, Inhabited

def folder (id : String) : IO FilePath := do
  unless Stage.currentRun id do throw (IO.userError "Use an actual native workflow run ID.")
  Proof.runDirectory id

def read (id : String) : IO RunFile := do
  let data ← Driver.readJson ((← folder id) / "state.json")
  let file : RunFile ← IO.ofExcept (fromJson? data)
  if file.run_id != id || file.execution.version != 2 || file.execution.offset > file.current_step_index ||
      !file.inputs.getObj?.isOk || !file.step_results.getObj?.isOk || !file.execution.initial.getObj?.isOk then
    throw (IO.userError s!"Invalid workflow checkpoint for {id}")
  return file

def now : IO String := Driver.moment "+%Y-%m-%dT%H:%M:%S.%6N+00:00"

def replaceFile (path : FilePath) (body : String) : IO Unit := do
  let tmp := path.addExtension "tmp"
  IO.FS.writeFile tmp body
  IO.FS.rename tmp path

/-- Save the authoritative state last. A resume always takes inputs from that state. -/
def save (dir : FilePath) (file : RunFile) : IO RunFile := do
  let next := { file with updated_at := ← now }
  replaceFile (dir / "inputs.json") (json% {"inputs":$(next.inputs)}).compress
  replaceFile (dir / "state.json") (toJson next).compress
  return next

def logEvent (dir : FilePath) (event : String) (fields : List (String × Json) := []) : IO Unit := do
  let line := Json.mkObj <| [("timestamp",.str (← now)),("event",.str event)] ++ fields
  IO.FS.withFile (dir / "log.jsonl") .append fun stream => stream.putStrLn line.compress

def withRun {α : Type} (id : String) (act : FilePath → IO α) : IO α := do
  let dir ← folder id
  let lock ← IO.FS.Handle.mk (dir / "runner.lock") .append
  unless ← lock.tryLock do throw (IO.userError s!"Workflow {id} is already running")
  try act dir finally lock.unlock

def interrupt (id : String) : IO Unit := withRun id fun dir => do
  let file ← read id
  unless file.status == .running || file.status == .created do
    throw (IO.userError s!"Run {id} is no longer interrupted")
  discard <| save dir { file with status := .paused }
  logEvent dir "workflow_interrupted"

def definition (id : String) : IO Json := do
  let source := (← folder id) / "workflow.yml"
  document source

def body (step : Json) (result : StepResult) : List Json :=
  let key := if result.type == "do-while" then "steps"
    else if get result.output "condition_result" == .bool true then "then" else "else"
  rows (get step key)

structure Position where
  scope : List String := []
  loop : Option (String × Nat) := none
  deriving Inhabited

def Position.qualify (pos : Position) (name : String) : String :=
  match pos.loop with
  | none => name
  | some (parent,i) => s!"{parent}:{name}:{i}"

def Position.descend (pos : Position) (name kind : String) (i : Nat) : Position :=
  let scope := pos.scope ++ [name]
  if kind == "do-while" then
    ⟨scope ++ [toString i], if i == 0 then none else some (pos.qualify name, i)⟩
  else ⟨scope,none⟩

theorem repeated_occurrences {pos : Position} {loop : String} {i j : Nat}
    (same : (pos.descend loop "do-while" i).scope = (pos.descend loop "do-while" j).scope) :
    i = j := by
  simpa [Position.descend, Nat.repr_inj] using same

structure Active where
  id : String
  scope : List String
  result : Option StepResult

/-- Skip completed subtrees. Only the first unfinished occurrence owns a verdict. -/
def active : Nat → Position → List Json → Sequence → Except String (Option Active)
  | 0, _, _, _ => throw "Workflow nesting exceeds its definition"
  | fuel+1, pos, steps, seq => do
    unless seq.nodes.size == steps.length do throw "Workflow node count differs from its definition"
    for (step, raw) in steps.zip seq.nodes.toList do
      let node : Node ← fromJson? raw
      if node.phase == .done then continue
      let name := text (get step "id")
      if let some result := node.result then
        for (child, i) in node.children.toList.zipIdx do
          if let some found ← active fuel (pos.descend name result.type i) (body step result) (← fromJson? child) then
            return some found
      return some ⟨pos.qualify name,pos.scope,node.result⟩
    return none

def gate (file : RunFile) (steps : List Json) : Except String (Option Json) := do
  if ![Status.paused,.aborted].contains file.status then return none
  let some occurrence ← active ((toJson steps).compress.length + 1) {} (steps.drop file.execution.offset)
      file.execution.sequence | return none
  let some result := occurrence.result | return none
  if result.type != "gate" then return none
  let output := result.output
  return some <| Json.mkObj <| [
    ("step_id",.str occurrence.id),("message",get output "message"),
    ("options",get output "options"),("choice",get output "choice")] ++
    if occurrence.scope.isEmpty then [] else [("scope_path",toJson occurrence.scope)]

def payload (file : RunFile) (steps : List Json) (details := false) : Except String Json := do
  let mut result := json% {"run_id":$(file.run_id),"workflow_id":$(file.workflow_id),
    "current_step_id":$(file.current_step_id),"current_step_index":$(file.current_step_index),"status":$(file.status)}
  if let some pending ← gate file steps then result := result.setObjVal! "gate" pending
  if file.status == .failed || file.status == .aborted then
    if let some message := file.error then result := result.setObjVal! "error" (.str message)
  if details then
    let statuses := Json.mkObj ((entries file.step_results).map fun (k,v) => (k,get v "status"))
    result := result.mergeObj (json% {"created_at":$(file.created_at),"updated_at":$(file.updated_at),"steps":$statuses})
  return result

def status (id : String) : IO Json := do
  let file ← read id
  let steps ← if file.status == .paused || file.status == .aborted then
    pure (rows (get (← definition id) "steps")) else pure []
  IO.ofExcept (payload file steps true)

def listRuns : IO (List Json) := do
  if !(← Stage.runs.isDir) then return []
  let mut runs := #[]
  for entry in (← Stage.runs.readDir).qsort (fun a b => a.fileName < b.fileName) do
    if !Stage.currentRun entry.fileName then continue
    let path := entry.path / "state.json"
    if !(← Stage.isFile path) then continue
    let state ← Driver.readJson path
    if get state "run_id" != .str entry.fileName then throw (IO.userError s!"Workflow ID mismatch in {path}")
    runs := runs.push <| Json.mkObj (["run_id","workflow_id","status","updated_at"].map fun k => (k,get state k))
  return runs.toList

end OpenMath.Native
