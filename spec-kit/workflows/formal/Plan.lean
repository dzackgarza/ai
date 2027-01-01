import Lean.Data.Json
import Tasks

open Lean

namespace OpenMath.Stage

structure Hours where
  mantissa : Nat
  exponent : Nat
  deriving BEq, Repr

def Hours.json (hours : Hours) : Json := .num ⟨Int.ofNat hours.mantissa, hours.exponent⟩

instance : FromJson Hours where
  fromJson? json := do
    let number ← json.getNum?
    if number.mantissa ≤ 0 then throw "budget_hours must be positive"
    return ⟨number.mantissa.toNat, number.exponent⟩

instance : ToJson Hours := ⟨Hours.json⟩
instance : ToString Hours := ⟨fun hours => hours.json.compress⟩

#guard ((fromJson? (α := Hours) (.num ⟨5, 1⟩)).toOption.map Hours.json) == some (.num ⟨5, 1⟩)
#guard (fromJson? (α := Hours) (.num ⟨-5, 1⟩)).toOption.isNone
#guard (fromJson? (α := Hours) (.num 0)).toOption.isNone

end OpenMath.Stage

namespace OpenMath.Plan

structure CrossRepoRef where
  issue : String
  task : String
  deriving BEq, DecidableEq, Repr

inductive Prereq where
  | localTask (id : String)
  | crossRepo (ref : CrossRepoRef)
  deriving BEq, DecidableEq, Repr

instance : FromJson Prereq where
  fromJson? j :=
    match j with
    | .str s => .ok (.localTask s)
    | .obj _ => do
      let issue ← j.getObjValAs? String "issue"
      let task ← j.getObjValAs? String "task"
      return .crossRepo ⟨issue, task⟩
    | _ => .error "Prerequisite must be a local task ID string or {\"issue\", \"task\"} object"

instance : ToJson Prereq where
  toJson
    | .localTask s => .str s
    | .crossRepo ref => Json.mkObj [("issue", .str ref.issue), ("task", .str ref.task)]

structure Requirement where
  id : String
  statement : String
  acceptance : String
  deriving BEq, Repr, FromJson, ToJson

structure Milestone where
  id : String
  title : String
  deliverable : String
  inspect : String
  acceptance_cmd : String
  budget_hours : Stage.Hours
  deriving BEq, Repr, FromJson, ToJson

structure UnitDef where
  id : String
  milestone_id : String
  paths : List String
  budget_hours : Stage.Hours
  agent_class : String := "standard"
  task_ids : List String
  deriving BEq, Repr

instance : FromJson UnitDef where
  fromJson? j := do
    let id ← j.getObjValAs? String "id"
    let milestone_id ← j.getObjValAs? String "milestone_id"
    let paths ← j.getObjValAs? (List String) "paths"
    let budget_hours ← j.getObjValAs? Stage.Hours "budget_hours"
    let agent_class := (j.getObjValAs? String "agent_class").toOption.getD "standard"
    let task_ids ← j.getObjValAs? (List String) "task_ids"
    return { id, milestone_id, paths, budget_hours, agent_class, task_ids }

instance : ToJson UnitDef where
  toJson u := Json.mkObj [
    ("id", .str u.id),
    ("milestone_id", .str u.milestone_id),
    ("paths", toJson u.paths),
    ("budget_hours", toJson u.budget_hours),
    ("agent_class", .str u.agent_class),
    ("task_ids", toJson u.task_ids)
  ]

structure TaskDef where
  id : String
  description : String
  prerequisites : List Prereq
  requirements : List String
  acceptance : String
  expected_evidence : String
  token_budget : Option Nat := none
  deriving BEq, Repr, FromJson, ToJson

structure PlanDocument where
  schema_version : String
  feature : String
  title : String
  issue : Option String := none
  workflow : String
  requirements : List Requirement
  milestones : List Milestone
  units : List UnitDef
  tasks : List TaskDef
  deriving BEq, Repr

instance : FromJson PlanDocument where
  fromJson? j := do
    let schema_version ← j.getObjValAs? String "schema_version"
    let feature ← j.getObjValAs? String "feature"
    let title ← j.getObjValAs? String "title"
    let issue :=
      match j.getObjVal? "issue" with
      | .ok (.str s) => some s
      | _ => none
    let workflow ← j.getObjValAs? String "workflow"
    let requirements ← j.getObjValAs? (List Requirement) "requirements"
    let milestones ← j.getObjValAs? (List Milestone) "milestones"
    let units ← j.getObjValAs? (List UnitDef) "units"
    let tasks ← (← j.getObjValAs? (List Json) "tasks").mapM fun raw => do
      let task ← fromJson? (α := TaskDef) raw
      if (raw.getObjVal? "token_budget").isOk && task.token_budget.getD 0 == 0 then
        throw s!"{task.id} requires a positive integer token_budget"
      return task
    return { schema_version, feature, title, issue, workflow, requirements, milestones, units, tasks }

def uniqueIds (kind : String) (ids : List String) : Except String Unit := do
  let mut seen : List String := []
  for id in ids do
    if seen.contains id then
      throw s!"Duplicate {kind} id: {id}"
    seen := id :: seen

def taskEdges (plan : PlanDocument) : List (String × String) :=
  plan.tasks.flatMap fun t =>
    t.prerequisites.filterMap fun
      | .localTask dep => some (dep, t.id)
      | .crossRepo _ => none

def unitOf (plan : PlanDocument) (tid : String) : Option String :=
  (plan.units.find? fun u => u.task_ids.contains tid).map (·.id)

def unitEdges (plan : PlanDocument) : List (String × String) :=
  (taskEdges plan).filterMap fun (dep, cur) =>
    match unitOf plan dep, unitOf plan cur with
    | some du, some cu => if du != cu then some (du, cu) else none
    | _, _ => none

def validate (plan : PlanDocument) : Except String Unit := do
  unless plan.schema_version == "speckit.plan.v1" do
    throw s!"Unsupported schema_version: {plan.schema_version}"
  uniqueIds "requirement" (plan.requirements.map (·.id))
  uniqueIds "milestone" (plan.milestones.map (·.id))
  uniqueIds "unit" (plan.units.map (·.id))
  uniqueIds "task" (plan.tasks.map (·.id))
  let reqIds := plan.requirements.map (·.id)
  let msIds := plan.milestones.map (·.id)
  let taskIds := plan.tasks.map (·.id)
  let mut assigned : List String := []
  for u in plan.units do
    unless msIds.contains u.milestone_id do
      throw s!"Unit {u.id} references unknown milestone {u.milestone_id}"
    if u.task_ids.isEmpty then
      throw s!"Unit {u.id} has no tasks"
    for tid in u.task_ids do
      unless taskIds.contains tid do
        throw s!"Unit {u.id} references unknown task {tid}"
      if assigned.contains tid then
        throw s!"Task {tid} belongs to multiple units"
      assigned := tid :: assigned
  for tid in taskIds do
    unless assigned.contains tid do
      throw s!"Task {tid} is not assigned to any unit"
  for t in plan.tasks do
    if !reqIds.isEmpty then
      for r in t.requirements do
        unless reqIds.contains r do
          throw s!"Task {t.id} references unknown requirement {r}"
    for p in t.prerequisites do
      match p with
      | .localTask dep =>
        unless taskIds.contains dep do
          throw s!"Task {t.id} references missing prerequisite {dep}"
      | .crossRepo _ => pure ()
  Tasks.sorted "Task" taskIds (taskEdges plan)
  Tasks.sorted "Unit" (plan.units.map (·.id)) (unitEdges plan)

theorem validate_task_acyclic (plan : PlanDocument)
    (ok : Tasks.sorted "Task" (plan.tasks.map (·.id)) (taskEdges plan) = .ok ()) (node : String) :
    ¬ Tasks.Path (taskEdges plan) node node :=
  Tasks.sorted_acyclic ok node

theorem validate_unit_acyclic (plan : PlanDocument)
    (ok : Tasks.sorted "Unit" (plan.units.map (·.id)) (unitEdges plan) = .ok ()) (node : String) :
    ¬ Tasks.Path (unitEdges plan) node node :=
  Tasks.sorted_acyclic ok node

def formatPrereq : Prereq → String
  | .localTask s => s
  | .crossRepo r => s!"{r.issue}:{r.task}"

def renderDot (plan : PlanDocument) : String :=
  let nodes := plan.tasks.map fun t => s!"  {(Json.str t.id).compress};"
  let edges := plan.tasks.flatMap fun t =>
    t.prerequisites.map fun p =>
      s!"  {(Json.str (formatPrereq p)).compress} -> {(Json.str t.id).compress};"
  s!"digraph {(Json.str plan.feature).compress} \{\n" ++
    "\n".intercalate (nodes ++ edges) ++ "\n}\n"

def renderMarkdown (plan : PlanDocument) : String :=
  let header := [
    "<!-- GENERATED FROM plan.json — DO NOT EDIT -->",
    "",
    s!"# {plan.title}" ++ match plan.issue with | some i => s!" ({i})" | none => "",
    ""
  ]
  let body := plan.milestones.flatMap fun m =>
    let mHead := [
      s!"## Milestone {m.id}: {m.title}",
      s!"- **Deliverable:** {m.deliverable}",
      s!"- **Inspect:** `{m.inspect}`",
      s!"- **Acceptance:** `{m.acceptance_cmd}`",
      ""
    ]
    let mUnits := (plan.units.filter (·.milestone_id == m.id)).flatMap fun u =>
      let uHead := [s!"### {u.id} ({", ".intercalate u.task_ids}) — {u.budget_hours}h"]
      let uTasks := u.task_ids.filterMap fun tid =>
        (plan.tasks.find? (·.id == tid)).map fun t => s!"- [ ] {t.id} {t.description}"
      uHead ++ uTasks ++ [""]
    mHead ++ mUnits
  "\n".intercalate (header ++ body) ++ "\n"

def loadFile (path : System.FilePath) : IO PlanDocument := do
  let raw ← IO.FS.readFile path
  let json ← IO.ofExcept (Json.parse raw)
  let plan ← IO.ofExcept (fromJson? (α := PlanDocument) json)
  let _ ← IO.ofExcept (validate plan)
  return plan

def parseText (raw : String) : Except String PlanDocument := do
  let json ← Json.parse raw
  let plan ← fromJson? (α := PlanDocument) json
  validate plan
  return plan

/-- The ready units of a feature. With a holder, the list includes the units that rest on that holder's own
deliveries, which the store admits for it before their review is accepted. -/
def queryReadyUnits (repo feature : String) (holder : Option String := none) : IO (Option (List (List String))) := do
  let out ← (IO.Process.output {
    cmd := "speckit",
    args := #["ready", "--repo", repo, "--feature", feature] ++ (holder.map fun name => #["--holder", name]).getD #[]
  }).toBaseIO
  match out with
  | .error _ => return none
  | .ok proc =>
    if proc.exitCode != 0 then return none
    match Json.parse proc.stdout with
    | .ok (.arr items) =>
      let units := items.toList.filterMap fun item =>
        (item.getObjValAs? (List String) "task_ids").toOption
      return some units
    | _ => return none

def queryTaskStates (repo feature : String) : IO (Option (List (String × Bool))) := do
  let out ← (IO.Process.output {
    cmd := "speckit",
    args := #["task-states", repo, feature]
  }).toBaseIO
  match out with
  | .error _ => return none
  | .ok proc =>
    if proc.exitCode != 0 then return none
    match Json.parse proc.stdout with
    | .ok (.obj map) =>
      let pairs := map.toList.map fun (tid, val) =>
        (tid, (val.getObjValAs? String "status").toOption == some "completed")
      return some pairs
    | _ => return none

def syncVerdict (repo runId subjectSha model outcome reportRef : String) (commits : List String) : IO Unit := do
  if commits.isEmpty || subjectSha.isEmpty then return ()
  let mapped := if outcome == "aligned" then "accepted" else "needs_changes"
  let result ← (IO.Process.output {
    cmd := "speckit",
    args := #["verdict", runId, "--native-repo", repo, "--subject-sha", subjectSha, "--model", model,
      "--outcome", mapped, "--report-ref", reportRef, "--signed-by", "clerk",
      "--reviewed-commits", ",".intercalate commits]
  }).toBaseIO
  match result with
  | .error problem => IO.eprintln s!"{reportRef} is signed but workflow indexing failed: {problem}"
  | .ok proc =>
    unless proc.exitCode == 0 do
      IO.eprintln s!"{reportRef} is signed but workflow indexing failed: {proc.stderr}"

def openTaskIds (repo feature planJson : String) : IO (Option (List String)) := do
  match parseText planJson with
  | .error _ => return none
  | .ok plan =>
    match ← queryTaskStates repo feature with
    | none => throw (IO.userError s!"Cannot read task states for {repo}/{feature}")
    | some states =>
      return some ((plan.tasks.map (·.id)).filter fun tid => states.lookup tid != some true)

def unitIdForTasks (plan : PlanDocument) (taskIds : List String) : Option String :=
  (plan.units.find? fun u => u.task_ids == taskIds).map (·.id)

def bindUnitInStore (repo feature unitId holder : String) (binding : Option Json := none) : IO (Option String) := do
  if repo.isEmpty || feature.isEmpty || unitId.isEmpty then return none
  let out ← (IO.Process.output {
    cmd := "speckit",
    args := #["bind", repo, feature, unitId, "--holder", holder] ++
      (match binding with | some record => #["--binding", record.compress] | none => #[])
  }).toBaseIO
  match out with
  | .error _ => return none
  | .ok proc =>
    if proc.exitCode != 0 then return none
    match Json.parse proc.stdout with
    | .ok j => return (j.getObjValAs? String "run_id").toOption
    | _ => return none

def completeRunInStore (workflowRunId sha : String) : IO Unit := do
  if workflowRunId.isEmpty || sha.isEmpty then return ()
  let proc ← IO.Process.output { cmd := "speckit", args := #["complete", workflowRunId, "--sha", sha] }
  unless proc.exitCode == 0 do
    throw (IO.userError s!"Cannot complete lease {workflowRunId}: {proc.stderr}")

def queryActiveRuns (repo : String) : IO (List Json) := do
  if repo.isEmpty then return []
  let out ← (IO.Process.output {
    cmd := "speckit",
    args := #["status", "--repo", repo]
  }).toBaseIO
  match out with
  | .error _ => return []
  | .ok proc =>
    if proc.exitCode != 0 then return []
    match Json.parse proc.stdout with
    | .ok (.arr features) =>
      return features.toList.flatMap fun feat =>
        match feat.getObjVal? "active_runs" with
        | .ok (.arr runs) =>
          let fname := (feat.getObjValAs? String "feature").toOption.getD ""
          runs.toList.map fun r =>
            Json.mkObj [
              ("run_id", (r.getObjVal? "run_id").toOption.getD .null),
              ("workflow", .str "owner-sdd"),
              ("work_unit", .str s!"specs/{fname}"),
              ("feature", .str s!"specs/{fname}"),
              ("unit", (r.getObjVal? "unit_id").toOption.getD .null),
              ("holder", (r.getObjVal? "holder").toOption.getD .null),
              ("binding", (r.getObjVal? "binding").toOption.getD .null),
              ("status", .str "running"),
              ("state", .str "active"),
              ("source", .str "workflow.runs")
            ]
        | _ => []
    | _ => return []

def planJsonToGraphJson (repo feature path planJson : String) (holder : Option String := none) : IO (Option Json) := do
  match parseText planJson with
  | .error _ => return none
  | .ok plan =>
    let some offered ← queryReadyUnits repo feature holder
      | throw (IO.userError s!"Cannot read ready units for {repo}/{feature}")
    let some unfinished ← openTaskIds repo feature planJson
      | throw (IO.userError s!"Cannot read tasks for {repo}/{feature}")
    let mut ready : List Json := []
    let mut waiting : List String := []
    for u in plan.units do
      if offered.contains u.task_ids then
        ready := ready ++ [Json.mkObj [
          ("unit", .str u.id), ("tasks", toJson u.task_ids), ("paths", toJson u.paths)]]
      else if u.task_ids.any unfinished.contains then
        waiting := waiting ++ [s!"{path} unit {u.id} is leased or has unmet prerequisites"]
    let byIssue := match plan.issue, ready.head? with
      | some iss, some first =>
        Json.mkObj [(iss.toLower, first.mergeObj (Json.mkObj [("feature", .str s!"specs/{plan.feature}")]))]
      | _, _ => Json.mkObj []
    return some (Json.mkObj [
      ("ready", .arr ready.toArray),
      ("waiting", toJson waiting),
      ("ready_by_issue", byIssue)
    ])

def main (args : List String) : IO UInt32 := do
  match args with
  | ["validate", path] =>
    match ← (loadFile path).toBaseIO with
    | .ok plan =>
      let summary := Json.mkObj [
        ("valid", .bool true),
        ("feature", .str plan.feature),
        ("milestones", toJson plan.milestones.length),
        ("units", toJson plan.units.length),
        ("tasks", toJson plan.tasks.length)
      ]
      IO.println summary.compress
      return 0
    | .error err =>
      IO.eprintln err
      return 1
  | ["render", path] =>
    match ← (loadFile path).toBaseIO with
    | .ok plan =>
      IO.print (renderMarkdown plan)
      return 0
    | .error err =>
      IO.eprintln err
      return 1
  | ["render", "--dot", path] =>
    match ← (loadFile path).toBaseIO with
    | .ok plan =>
      IO.print (renderDot plan)
      return 0
    | .error err =>
      IO.eprintln err
      return 1
  | _ =>
    IO.eprintln "usage: flow plan validate PATH | flow plan render [--dot] PATH"
    return 2

end OpenMath.Plan
