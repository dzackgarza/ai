import Lean.Data.Json
import TaskOrder
import PlanSearch

open Lean

namespace OpenMath.Stage

structure Hours where
  mantissa : Nat
  exponent : Nat
  deriving BEq, Repr

def Hours.json (hours : Hours) : Json := .num ⟨Int.ofNat hours.mantissa, hours.exponent⟩

def Hours.millis (h : Hours) : Nat := h.mantissa * 3600000 / 10 ^ h.exponent

instance : FromJson Hours where
  fromJson? json := do
    let number ← json.getNum?
    if number.mantissa ≤ 0 then throw "budget_hours must be positive"
    return ⟨number.mantissa.toNat, number.exponent⟩

instance : ToJson Hours := ⟨Hours.json⟩
instance : ToString Hours := ⟨fun hours => hours.json.compress⟩

theorem Hours.positive {n : JsonNumber} {h : Hours} (ok : fromJson? (.num n) = .ok h) :
    0 < n.mantissa := by
  apply Int.lt_of_not_ge
  intro bad
  have refused : (fromJson? (.num n) : Except String Hours) = .error "budget_hours must be positive" := by
    change (if n.mantissa ≤ 0 then Except.error "budget_hours must be positive" else Except.ok (Hours.mk n.mantissa.toNat n.exponent)) = _
    simp [bad]
  rw [refused] at ok
  contradiction

end OpenMath.Stage

namespace OpenMath.Plan

open Wire

structure CrossRepoRef where
  issue : String
  task : String
  deriving DecidableEq, Repr

inductive Prereq where
  | localTask (id : String)
  | crossRepo (ref : CrossRepoRef)
  deriving DecidableEq, Repr

instance : FromJson Prereq where
  fromJson? j :=
    match j with
    | .str s => .ok (.localTask s)
    | .obj _ => do
      unless exactFields j ["issue","task"] [] do throw "Invalid prerequisite entry"
      let issue ← j.getObjValAs? String "issue"
      let task ← j.getObjValAs? String "task"
      unless issueRef issue && taskId task do throw s!"Invalid cross-repo prerequisite {issue}:{task}"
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
  focused_preparation : Option String := none
  deriving BEq, Repr

instance : FromJson UnitDef where
  fromJson? j := do
    let id ← j.getObjValAs? String "id"
    let milestone_id ← j.getObjValAs? String "milestone_id"
    let paths ← j.getObjValAs? (List String) "paths"
    let budget_hours ← j.getObjValAs? Stage.Hours "budget_hours"
    let agent_class ← if (j.getObjVal? "agent_class").isOk then
      j.getObjValAs? String "agent_class" else pure "standard"
    let focused_preparation ← if (j.getObjVal? "focused_preparation").isOk then
      some <$> j.getObjValAs? String "focused_preparation" else pure none
    let task_ids ← j.getObjValAs? (List String) "task_ids"
    return { id, milestone_id, paths, budget_hours, agent_class, task_ids, focused_preparation }

instance : ToJson UnitDef where
  toJson u := Json.mkObj ([
    ("id", .str u.id),
    ("milestone_id", .str u.milestone_id),
    ("paths", toJson u.paths),
    ("budget_hours", toJson u.budget_hours),
    ("agent_class", .str u.agent_class),
    ("task_ids", toJson u.task_ids)
  ] ++ u.focused_preparation.toList.map fun p => ("focused_preparation", .str p))

structure Command where
  command : String
  expected : List String
  deriving BEq, Repr, FromJson, ToJson

structure ArtifactSet where
  workflow : String
  paths : List String
  deriving BEq, Repr, FromJson, ToJson

structure TaskRef where
  feature : String
  task : String
  deriving BEq, Repr, FromJson, ToJson

/-- A fixed source fragment and its explicit proof gap. The gap is empty for an exact file. -/
structure Template where
  path : String
  content : String
  gap : String
  deriving BEq, Repr, FromJson, ToJson

structure Brief where
  kind : String
  title : String
  statement : String
  sources : List String
  hints : List String
  templates : List Template
  deriving BEq, Repr, FromJson, ToJson

def Brief.validate (b : Brief) (u : UnitDef) : Except String Unit := do
  unless ["proof","repair","review","definition"].contains b.kind && !blank b.statement &&
      !blank b.title && !b.title.contains '\n' && !b.title.contains '\r' do
    throw "Give a brief with a kind, a single-line title and the statement"
  if u.task_ids.length != 1 || u.paths.isEmpty then throw "A brief belongs to one task with declared paths"
  if (b.sources ++ b.hints).any blank then throw "Empty source or hint in unit brief"
  uniquePaths b.templates
  for t in b.templates do
    unless u.paths.contains t.path && !blank t.content &&
        (t.gap.isEmpty || (!blank t.gap && t.content.contains t.gap)) do
      throw s!"Expected a declared template path and a valid proof gap for {t.path}"
  if b.kind == "proof" && !b.templates.any (!·.gap.isEmpty) then
    throw "A proof unit requires a fixed source template with a gap"
where
  uniquePaths (templates : List Template) : Except String Unit := do
    let names := templates.map (·.path)
    unless names.eraseDups == names do throw "Duplicate template path"

structure TaskDef where
  id : String
  description : String
  prerequisites : List Prereq
  requirements : List String
  acceptance : String
  expected_evidence : String
  token_budget : Option Nat := none
  checks : Option (List (List Command)) := none
  artifacts : Option ArtifactSet := none
  brief : Option Brief := none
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
  formalization_search : Option Search := none
  execution_order : Option (List TaskRef) := none
  deriving BEq, Repr

instance : FromJson PlanDocument where
  fromJson? j := do
    unless exactFields j ["schema_version","feature","title","workflow","requirements","milestones","units","tasks"]
        ["issue","formalization_search","execution_order"] do
      throw "Invalid plan fields. Keep completion and lease state outside the plan"
    for r in rows (get j "requirements") do
      unless exactFields r ["id","statement","acceptance"] [] do throw "Invalid requirement fields"
    for m in rows (get j "milestones") do
      unless exactFields m ["id","title","deliverable","inspect","acceptance_cmd","budget_hours"] [] do
        throw "Invalid milestone fields"
    for u in rows (get j "units") do
      unless exactFields u ["id","milestone_id","paths","budget_hours","task_ids"]
          ["agent_class","focused_preparation"] do throw "Invalid unit fields"
    if (j.getObjVal? "execution_order").isOk then
      unless (get j "execution_order").getArr?.isOk &&
          (rows (get j "execution_order")).all (fun t => exactFields t ["feature","task"] []) do
        throw "Expected execution_order entries with feature and task"
    let schema_version ← j.getObjValAs? String "schema_version"
    let feature ← j.getObjValAs? String "feature"
    let title ← j.getObjValAs? String "title"
    let issue ← fromJson? (α := Option String) (get j "issue")
    let formalization_search ← if (j.getObjVal? "formalization_search").isOk then do
      let raw := get j "formalization_search"
      unless exactFields raw ["sources", "records"] [] do
        throw "formalization_search holds exactly the lists sources and records"
      some <$> fromJson? (α := Search) raw
    else pure none
    let execution_order ← fromJson? (α := Option (List TaskRef)) (get j "execution_order")
    let workflow ← j.getObjValAs? String "workflow"
    let requirements ← j.getObjValAs? (List Requirement) "requirements"
    let milestones ← j.getObjValAs? (List Milestone) "milestones"
    let units ← j.getObjValAs? (List UnitDef) "units"
    let tasks ← (← j.getObjValAs? (List Json) "tasks").mapM fun raw => do
      unless exactFields raw ["id","description","prerequisites","requirements","acceptance","expected_evidence"]
          ["token_budget","checks","artifacts","brief"] do throw "Invalid task fields"
      if (raw.getObjVal? "checks").isOk then
        let blocks := rows (get raw "checks")
        if blocks.isEmpty || blocks.any (fun block =>
            (rows block).any (fun d => !exactFields d ["command","expected"] [])) then
          throw "Expected explicit commands and output in checks"
      if (raw.getObjVal? "artifacts").isOk && !exactFields (get raw "artifacts") ["workflow","paths"] [] then
        throw "Expected an artifact workflow and paths"
      if (raw.getObjVal? "brief").isOk then
        let brief := get raw "brief"
        unless exactFields brief ["kind","title","statement","sources","hints","templates"] [] &&
            (rows (get brief "templates")).all (fun f => exactFields f ["path","content","gap"] []) do
          throw "Invalid unit brief or source template"
      let task ← fromJson? (α := TaskDef) raw
      if (raw.getObjVal? "token_budget").isOk && task.token_budget.getD 0 == 0 then
        throw s!"{task.id} requires a positive integer token_budget"
      return task
    return { schema_version, feature, title, issue, workflow, requirements, milestones, units, tasks, formalization_search, execution_order }

def PlanDocument.search (p : PlanDocument) := p.formalization_search.getD ⟨[], []⟩

def taskJson (t : TaskDef) : Json :=
  Json.mkObj ((entries (toJson t)).filter fun (_, v) => v != .null)

instance : ToJson PlanDocument where
  toJson p := Json.mkObj ([
    ("schema_version", .str p.schema_version), ("feature", .str p.feature), ("title", .str p.title),
    ("issue", toJson p.issue), ("workflow", .str p.workflow), ("requirements", toJson p.requirements),
    ("milestones", toJson p.milestones), ("units", toJson p.units),
    ("tasks", toJson (p.tasks.map taskJson))] ++
    (p.formalization_search.toList.map fun q => ("formalization_search", toJson q)) ++
    p.execution_order.toList.map fun order => ("execution_order", toJson order))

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
  if [plan.title, plan.feature, plan.workflow].contains "" ||
      [".", ".."].contains plan.feature || plan.feature.contains '/' || plan.feature.contains ':' then
    throw "Expected a feature directory name, title and workflow"
  unless plan.issue.all issueRef do throw "Invalid issue reference"
  if plan.milestones.isEmpty || plan.units.isEmpty || plan.tasks.isEmpty then
    throw "Plan must define at least one milestone, unit and task"
  for r in plan.requirements do
    if [r.id, r.statement, r.acceptance].contains "" then throw "Empty requirement field"
  for m in plan.milestones do
    if [m.id, m.title, m.deliverable, m.inspect, m.acceptance_cmd].contains "" then
      throw "Empty milestone field"
  plan.search.validate (plan.tasks.map (·.id))
  uniqueIds "requirement" (plan.requirements.map (·.id))
  uniqueIds "milestone" (plan.milestones.map (·.id))
  uniqueIds "unit" (plan.units.map (·.id))
  uniqueIds "task" (plan.tasks.map (·.id))
  let reqIds := plan.requirements.map (·.id)
  let msIds := plan.milestones.map (·.id)
  let taskIds := plan.tasks.map (·.id)
  if let some order := plan.execution_order then
    if order.isEmpty || order.eraseDups != order then throw "Expected a nonempty distinct execution_order"
    for ref in order do
      if ["", ".", ".."].contains ref.feature || ref.feature.contains '/' || ref.feature.contains ':' ||
          !taskId ref.task || (ref.feature == plan.feature && !taskIds.contains ref.task) then
        throw s!"Invalid execution_order member {ref.feature}:{ref.task}"
  let mut assigned : List String := []
  for u in plan.units do
    if u.id.isEmpty || u.paths.contains "" then throw "Empty unit id or path"
    unless ["standard","open-standard","open-high","weaker","frontier"].contains u.agent_class do
      throw s!"Invalid agent_class: {u.agent_class}"
    if let some prep := u.focused_preparation then
      unless prep.startsWith "just " && !(prep.contains '\n' || prep.contains '\r') &&
          ((prep.drop 5).toString.toList.head?.any fun c => !space c && c != '-' && c != '=') do
        throw "Focused preparation must name a just recipe on one line"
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
    unless taskId t.id do throw s!"Invalid task id: {t.id}"
    if [t.description, t.acceptance, t.expected_evidence].contains "" then
      throw s!"Empty task field for {t.id}"
    if let some brief := t.brief then
      let some unit := plan.units.find? (·.task_ids.contains t.id) | throw s!"Missing unit for {t.id}"
      brief.validate unit
      unless t.checks.isSome do throw s!"The unit brief of {t.id} needs explicit commands"
    for block in t.checks.getD [] do
      if block.isEmpty || block.any (fun d => d.command.trimAscii.isEmpty || d.command.contains '\x00') then
        throw s!"Acceptance checks for {t.id} require nonempty commands"
    if let some a := t.artifacts then
      if a.workflow.isEmpty || a.paths.isEmpty || a.paths.eraseDups != a.paths ||
          a.paths.any (fun path => path.isEmpty || path.startsWith "/" ||
            (path.splitOn "/").any (fun part => ["", ".", "..", ".git"].contains part)) then
        throw s!"Expected distinct repository-relative artifact paths and a workflow for {t.id}"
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

def UnitDef.binding (u : UnitDef) : Json :=
  Json.mkObj ([("unit", .str u.id), ("tasks", toJson u.task_ids), ("paths", toJson u.paths)] ++
    u.focused_preparation.toList.map fun recipe => ("preparation", .str recipe))

def PlanDocument.orderedTasks (p : PlanDocument) : List TaskDef :=
  let index := Std.HashMap.ofList (p.tasks.map fun t => (t.id, t))
  p.units.flatMap fun u => u.task_ids.filterMap (index[·]?)

def PlanDocument.agentFor (p : PlanDocument) (id : String) : Option String :=
  (p.units.find? (·.task_ids.contains id)).map (·.agent_class)

def statusOf (states : Json) (id : String) :=
  (get states id).getObjValAs? String "status" |>.toOption.getD "open"

def failedAttempt (states : Json) (id : String) : String :=
  let row := get (get states id) "failed_run"
  if row == .null then "" else s!" {field row "run_id"} at {field row "lease_expires_at"}"

def renderDot (plan : PlanDocument) (states : Json := .null) : String := Id.run do
  let mut lines := [s!"digraph {(toJson plan.feature).compress} \{", "  rankdir=LR;",
    "  node [shape=box, style=filled];"]
  for t in plan.tasks do
    let color := match statusOf states t.id with
      | "completed" => "#c8e6c9"
      | "in_progress" => "#fff9c4"
      | "blocked" | "failed" => "#ffcdd2"
      | _ => "#eceff1"
    let label := if statusOf states t.id == "failed" then
      " label=" ++ (toJson (t.id ++ " failed" ++ failedAttempt states t.id)).compress else ""
    lines := lines ++ [s!"  \"{t.id}\" [fillcolor=\"{color}\"{label}];"]
  for t in plan.tasks do
    for p in t.prerequisites do
      let src := (toJson (formatPrereq p)).compress
      if let .crossRepo _ := p then
        lines := lines ++ [s!"  {src} [shape=ellipse, style=dashed];"]
      lines := lines ++ [s!"  {src} -> \"{t.id}\";"]
  return "\n".intercalate (lines ++ ["}", ""])

def renderMermaid (plan : PlanDocument) (states : Json) : String := Id.run do
  let mut lines := ["flowchart TD"]
  for t in plan.tasks do
    let st := statusOf states t.id
    let mark := if st == "completed" then "done" else st ++ failedAttempt states t.id
    lines := lines ++ [s!"  {t.id}[\"{t.id} ({mark})\"]"]
  let mut external : List String := []
  for t in plan.tasks do
    for p in t.prerequisites do
      let key := formatPrereq p
      let mut source := key
      if let .crossRepo _ := p then
        source := s!"EXT_{external.idxOf key + 1}"
        unless external.contains key do
          external := external ++ [key]
          lines := lines ++ [s!"  {source}([\"{key.replace "\"" "&quot;"}\"])"]
      lines := lines ++ [s!"  {source} --> {t.id}"]
  return "\n".intercalate lines ++ "\n"

def taskLines (states : Json) (t : TaskDef) : List String :=
  let status := statusOf states t.id
  let commit := field (get states t.id) "commit"
  let source := if commit.isEmpty then failedAttempt states t.id else s!" ({commit})"
  let deps := t.prerequisites.map formatPrereq
  [s!"#### {t.id} · {status}{source}", "", t.description, "", s!"Acceptance: {t.acceptance}",
    s!"Evidence: {t.expected_evidence}", s!"Requirements: {", ".intercalate t.requirements}"] ++
    (if deps.isEmpty then [] else [s!"Requires: {", ".intercalate deps}"]) ++ [""]

def renderMarkdown (plan : PlanDocument) (states : Json := .null) : String := Id.run do
  let link := match plan.issue with
    | some i => s!" [{i}](https://github.com/{i.replace "#" "/issues/"})"
    | none => ""
  let mut lines := #[s!"# {plan.title}{link}", "<!-- GENERATED FROM plan.json — DO NOT EDIT -->",
    "", s!"- **Feature:** `{plan.feature}`", s!"- **Workflow:** `{plan.workflow}`", ""]
  let tasks := Std.HashMap.ofList (plan.tasks.map fun t => (t.id, t))
  for m in plan.milestones do
    lines := lines ++ #[s!"## Milestone {m.id}: {m.title}", s!"Deliverable: {m.deliverable}",
      s!"Inspect: {m.inspect}", s!"Acceptance: {m.acceptance_cmd}", ""]
    for u in plan.units.filter (·.milestone_id == m.id) do
      lines := lines.push s!"### Unit {u.id}: {", ".intercalate u.task_ids}"
      unless u.paths.isEmpty do lines := lines.push s!"Paths: {", ".intercalate u.paths}"
      lines := lines.push s!"Budget: {u.budget_hours}h"
      let members := u.task_ids.filterMap (tasks[·]?)
      for t in members do
        if let some limit := t.token_budget then
          let q := if members.length > 1 then s!" ({t.id})" else ""
          lines := lines.push s!"Token budget{q}: {limit}"
      if let some prep := u.focused_preparation then
        lines := lines.push s!"Focused preparation: {prep}"
      lines := lines.push s!"Agent: {u.agent_class}"
      for t in members do lines := lines ++ (taskLines states t).toArray
  return "\n".intercalate lines.toList ++ "\n"

def renderWorkstreams (status : List Json) : String :=
  let names (xs : List String) := if xs.isEmpty then "-" else ", ".intercalate xs
  let header := ["<!-- GENERATED FROM workflow database — DO NOT EDIT -->", "", "# Workstreams", "",
    "| Repo | Feature | Issue | Progress | Ready units | Active runs |",
    "| --- | --- | --- | --- | --- | --- |"]
  let body := status.map fun r =>
    let issue := (get r "issue").getStr?.toOption.getD "-"
    let active := (rows (get r "active_runs")).map fun run =>
      s!"{field run "unit_id"} ({field run "holder"})"
    let failures := (rows (get r "failed_runs")).map fun run =>
      s!"failed {field run "unit_id"} ({field run "run_id"} at {field run "lease_expires_at"})"
    let progress := s!"{(get r "completed").compress}/{(get r "total").compress}" ++
      (if failures.isEmpty then "" else ", " ++ names failures)
    s!"| `{field r "repo"}` | `{field r "feature"}` | {issue} | {progress} | " ++
      s!"{names (texts r "ready_units")} | {names active} |"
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

def unitIdForTasks (plan : PlanDocument) (taskIds : List String) : Option String :=
  (plan.units.find? fun u => u.task_ids == taskIds).map (·.id)

end OpenMath.Plan
