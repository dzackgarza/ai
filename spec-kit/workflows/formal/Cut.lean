import OpenUnits
import Feature

open Lean OpenMath.Wire OpenMath.Plan

namespace OpenMath.Cut

structure Definition where
  name : String
  type : String
  value : String
  deriving FromJson, ToJson

structure Statement where
  name : String
  proposition : String
  module : String
  task : String
  unit : String
  title : String
  agent_class : String
  budget_hours : Stage.Hours
  requirements : List String
  prerequisites : List Prereq
  hints : List String
  sources : List String
  deriving FromJson, ToJson

structure Request where
  schema_version : String
  feature : String
  milestone_id : String
  scope : String
  imports : List String
  shared_module : String
  definitions : List Definition
  statements : List Statement
  formalization_search : Search
  deriving FromJson, ToJson

def identifier (s : String) : Bool :=
  s.toList.head?.any (fun c => c.isAlpha || c == '_') &&
    s.all (fun c => c.isAlphanum || c == '_' || c == '\'')

def qualified (s : String) := (s.splitOn ".").all identifier

def path (mod : String) := mod.replace "." "/" ++ ".lean"

def Request.parse (raw : Json) : Except String Request := do
  let r : Request ← fromJson? raw
  unless r.schema_version == "speckit.cut.v1" && Feature.safe r.feature && qualified r.scope &&
      r.imports.all qualified && !r.statements.isEmpty &&
      exactFields raw ["schema_version","feature","milestone_id","scope","imports","shared_module",
        "definitions","statements","formalization_search"] [] do
    throw "Expected a speckit.cut.v1 feature, scope, imports, definitions, statements and search record"
  unless r.definitions.isEmpty && r.shared_module.isEmpty ||
      (!r.definitions.isEmpty && qualified r.shared_module) do
    throw "Give a shared_module exactly when there are shared definitions"
  unless (rows (get raw "definitions")).all (fun d => exactFields d ["name","type","value"] []) &&
      (rows (get raw "statements")).all (fun s => exactFields s ["name","proposition","module",
        "task","unit","title","agent_class","budget_hours","requirements","prerequisites","hints","sources"] []) do
    throw "Unexpected declaration fields"
  uniqueIds "declaration" (r.definitions.map (·.name) ++ r.statements.map (·.name))
  uniqueIds "module" (r.shared_module :: r.statements.map (·.module))
  uniqueIds "task" (r.statements.map (·.task))
  uniqueIds "unit" (r.statements.map (·.unit))
  for d in r.definitions do
    unless identifier d.name && !blank d.type && !blank d.value do
      throw "Shared definitions require a name, type and a fixed value"
  for s in r.statements do
    unless identifier s.name && qualified s.module && taskId s.task && !blank s.proposition &&
        OpenUnits.openAgent s.agent_class do throw s!"Invalid statement {s.name}"
  r.formalization_search.validate (r.statements.map (·.task))
  return r

def imports (modules : List String) : String :=
  String.join (modules.eraseDups.map fun mod => "import " ++ mod ++ "\n")

def inScope (r : Request) (body : String) : String :=
  s!"\nnamespace {r.scope}\n\n{body}\n\nend {r.scope}\n"

def definitions (r : Request) : String :=
  "\n\n".intercalate (r.definitions.map fun d => s!"def {d.name} : {d.type} := {d.value}")

/-- An earlier proof is a local parameter. Elaboration reports which parameters each
proposition actually uses. This file never asserts or exports a proposed theorem. -/
def query (r : Request) (chosen : List Statement) : String :=
  let goal := fun (s : Statement) => "speckit_goal_" ++ s.task
  let terms := chosen.map fun s =>
    s!"def {goal s} : Prop := {s.proposition}\nvariable ({s.name} : {s.proposition})"
  let observe := chosen.map fun s =>
    "  inspect `" ++ r.scope ++ "." ++ goal s ++ " `" ++ r.scope ++ "." ++ s.name ++
      " " ++ (toJson s.task).compress
  imports ("Lean" :: r.imports) ++
    inScope r ("\n\n".intercalate (definitions r :: terms)) ++
    "\nrun_cmd do\n" ++
    "  let env ← Lean.getEnv\n" ++
    "  let rec args : Lean.Expr → List String\n" ++
    "    | .forallE n _ rest _ => n.toString :: args rest\n" ++
    "    | _ => []\n" ++
    "  let inspect (goal proposed : Lean.Name) (task : String) : Lean.Elab.Command.CommandElabM Unit := do\n" ++
    "    if env.contains proposed then throwError \"Declaration already exists: {proposed}\"\n" ++
    "    let some info := env.find? goal | throwError \"Unknown proposition: {goal}\"\n" ++
    "    Lean.logInfo (Lean.Json.mkObj [(\"task\",.str task),(\"arguments\",Lean.toJson (args info.type))]).compress\n" ++
    "\n".intercalate observe ++ "\n"

structure Used where
  task : String
  arguments : List String
  deriving FromJson

def elaborate (root : Root) (source : String) : IO (List Used) := do
  let child ← IO.Process.spawn {
    cmd := "lake", args := #["env","lean","--json","--stdin"],
    cwd := some root, stdin := .piped, stdout := .piped }
  let (input, child) ← child.takeStdin
  let output ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  input.putStr source
  input.flush
  let status ← child.wait
  let messages := (← IO.ofExcept output.get).splitOn "\n"
  let mut found := []
  for line in messages do
    if blank line then continue
    let .ok reply := Json.parse line
      | throw (IO.userError s!"Lean did not return a diagnostic record (exit {status}): {line.take 512}")
    if field reply "severity" == "error" then throw (IO.userError (field reply "data"))
    if field reply "severity" == "information" then
      if let .ok used := Json.parse (field reply "data") >>= fromJson? (α := Used) then
        found := used :: found
  if status != 0 then throw (IO.userError "Lean could not elaborate the proposed declarations")
  return found.reverse

def gap : String := "-- proof required"

def template (r : Request) (s : Statement) (deps : List String) : Template :=
  let base := if r.shared_module.isEmpty then r.imports else [r.shared_module]
  let body := s!"theorem {s.name} : {s.proposition} := by\n  {gap}"
  ⟨path s.module, imports (base ++ deps) ++ inScope r body, gap⟩

def asTask (r : Request) (s : Statement) (uses : List Statement) : TaskDef :=
  let inferred := uses.map fun dep => Prereq.localTask dep.task
  let brief : Brief := ⟨"proof",s.title,s.proposition,s.sources,s.hints,[template r s (uses.map (·.module))]⟩
  { id := s.task, description := s.title, requirements := s.requirements, brief := some brief,
    prerequisites := (s.prerequisites ++ inferred).eraseDups,
    acceptance := s!"Prove {r.scope}.{s.name} with its declared type and only the permitted axioms.",
    expected_evidence := s!"The compiled module {s.module} and its axiom report.",
    checks := some [[⟨"lake build +" ++ s.module ++ ":olean",[]⟩]] }

theorem keeps_proposition (r : Request) (s : Statement) (deps : List Statement) :
    (asTask r s deps).brief.map (·.statement) = some s.proposition := rfl

theorem keeps_dependencies (r : Request) (s : Statement) (uses : List Statement) {dep : Statement}
    (member : dep ∈ uses) : Prereq.localTask dep.task ∈ (asTask r s uses).prerequisites := by
  simp only [asTask, List.mem_eraseDups, List.mem_append]
  exact Or.inr (List.mem_map_of_mem member)

def extend (p : PlanDocument) (r : Request) (selected : List Statement) (uses : List Used) :
    Except String PlanDocument := do
  unless p.feature == r.feature && uses.map (·.task) == selected.map (·.task) do
    throw "The feature or returned declarations do not match the proposal"
  let mut tasks := p.tasks
  let mut units := p.units
  for (s,used) in selected.zip uses do
    let prereqs := r.statements.filter (fun prior => used.arguments.contains prior.name ||
      s.prerequisites.contains (.localTask prior.task))
    let target := path s.module
    if units.any (fun u => u.paths.any (matchesPath target ·)) then
      throw s!"An existing unit already owns {target}"
    let gaps := r.formalization_search.gaps [target] [s.task] []
    if !gaps.isEmpty then throw (searchRefusal p.feature gaps)
    tasks := tasks ++ [asTask r s prereqs]
    units := units ++ [{ id := s.unit, milestone_id := r.milestone_id, paths := [target],
                         budget_hours := s.budget_hours, agent_class := s.agent_class, task_ids := [s.task] }]
  let ids := selected.map (·.task)
  let records := r.formalization_search.records.filterMap fun row =>
    let included := (texts row "tasks").filter ids.contains
    if included.isEmpty then none else some (row.setObjVal! "tasks" (toJson included))
  let sources := p.search.sources ++ r.formalization_search.sources.filter (!p.search.sources.contains ·)
  let order := p.execution_order.map fun current =>
    current ++ ids.map (fun id => TaskRef.mk p.feature id)
  let candidate := { p with
    units, tasks, execution_order := order,
    formalization_search := some ⟨sources,p.search.records ++ records⟩ }
  validate candidate
  return candidate

def plan (input : String) (limit : Option Nat) (write : Bool) : IO Json := do
  let r ← IO.ofExcept (Request.parse (← Feature.readObject input))
  let root ← Feature.project
  Feature.checkPaths root r.feature
  let file := root / "specs" / r.feature / "plan.json"
  let before ← IO.FS.readFile file
  let p ← IO.ofExcept (parseText before)
  let chosen := r.statements.filter fun s => !p.tasks.any (fun task => task.id == s.task &&
    task.brief.any fun b => b.statement == s.proposition && b.templates.any (·.path == path s.module))
  let selected := chosen.take (limit.getD chosen.length)
  if selected.isEmpty then return Json.mkObj [("created",.arr #[]),("feature",.str r.feature)]
  let shared := root / path r.shared_module
  let basic := imports r.imports ++ inScope r (definitions r)
  let mut createShared := false
  if !r.shared_module.isEmpty then
    let mut ancestor := root
    for part in (path r.shared_module).splitOn "/" do
      ancestor := ancestor / part
      Feature.regular ancestor
    if ← shared.pathExists then
      if (← IO.FS.readFile shared) != basic then
        throw (IO.userError s!"The proposed definitions differ from {shared}")
    else createShared := true
  for s in selected do
    let target := root / path s.module
    if ← target.pathExists then throw (IO.userError s!"The file {target} already exists")
  let last := (selected.getLast?.map (·.task)).getD ""
  let context := r.statements.take (r.statements.findIdx (·.task == last) + 1)
  let uses ← elaborate root (query r context)
  let picked := uses.filter fun u => selected.any (·.task == u.task)
  let after ← IO.ofExcept (extend p r selected picked)
  let files := Json.mkObj (if createShared then [(path r.shared_module, .str basic)] else [])
  if write then
    if (← IO.FS.readFile file) != before then throw (IO.userError s!"{file} changed during planning")
    if createShared then
      IO.FS.createDirAll (shared.parent.getD root)
      let out ← IO.FS.Handle.mk shared .writeNew
      out.putStr basic
      out.flush
    let temp := file.withExtension "json.new"
    let out ← IO.FS.Handle.mk temp .writeNew
    out.putStr ((toJson after).pretty ++ "\n")
    out.flush
    IO.FS.rename temp file
  return Json.mkObj [("created",toJson (selected.map (·.task))),("feature",.str r.feature),
    ("written",.bool write), ("definitions",files), ("plan",toJson after)]

end OpenMath.Cut
