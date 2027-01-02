import Tasks
import Structured

open Lean OpenMath.Wire
namespace OpenMath.Plan

def featureStatus (repo : String) : IO (List Json) := do
  let result ← Structured.request ⟨"status", [], [("repo", repo)]⟩
  IO.ofExcept (fromJson? result)

def queryReadyUnits (repo feature : String) (holder : Option String := none) :
    IO (Option (List (List String))) := do
  if repo.isEmpty || feature.isEmpty then return none
  let opts := [("repo", repo), ("feature", feature)] ++ holder.toList.map ("holder", ·)
  let result ← Structured.request ⟨"ready", [], opts⟩
  let units ← IO.ofExcept result.getArr?
  return some (← units.toList.mapM fun u => IO.ofExcept (u.getObjValAs? (List String) "task_ids"))

def queryTaskStates (repo feature : String) : IO (Option (List (String × Bool))) := do
  if repo.isEmpty || feature.isEmpty then return none
  let result ← Structured.request ⟨"task-states", [repo, feature], []⟩
  let records ← IO.ofExcept result.getObj?
  return some (records.toList.map fun (id, row) => (id, field row "status" == "completed"))

def syncVerdict (repo runId subjectSha model outcome reportRef : String) (commits : List String) : IO Unit := do
  if commits.isEmpty || subjectSha.isEmpty then return
  let mapped := if outcome == "aligned" then "accepted" else "needs_changes"
  try
    discard <| Structured.request ⟨"verdict", [runId], [("native-repo", repo), ("subject-sha", subjectSha),
      ("model", model), ("outcome", mapped), ("report-ref", reportRef), ("signed-by", "clerk"),
      ("reviewed-commits", ",".intercalate commits)]⟩
  catch problem =>
    IO.eprintln s!"{reportRef} is signed but workflow indexing failed: {problem}"

def openTaskIds (repo feature planJson : String) : IO (Option (List String)) := do
  let plan ← IO.ofExcept (parseText planJson)
  if plan.feature != feature then throw (IO.userError s!"Wrong feature in specs/{feature}/plan.json")
  let some states ← queryTaskStates repo feature | return none
  return some ((plan.orderedTasks.map (·.id)).filter fun tid => states.lookup tid != some true)

def bindUnitInStore (repo feature unitId holder : String) (binding : Option Json := none) : IO (Option String) := do
  if [repo,feature,unitId,holder].contains "" then return none
  let opts := [("holder",holder)] ++ binding.toList.map fun data => ("binding", data.compress)
  let row ← Structured.request ⟨"bind", [repo,feature,unitId], opts⟩
  IO.eprintln s!"Lease deadline: {field row "lease_expires_at"}"
  return some (← IO.ofExcept (row.getObjValAs? String "run_id"))

def inspectLease (run holder : String) : IO (Option Json) := do
  let backend := (← Structured.backend ⟨"status", [], []⟩).getD .rack
  withDb backend fun db => db.transaction do
    let filter := s!"run_id={q run} AND holder={q holder}"
    for row in ← db.runs s!"{filter} AND (active OR stage='released')" do
      discard <| db.transition row .inspect
    let some row := (← db.leaseRows filter).head? | return none
    return some (Json.mkObj ((entries row).filter (·.1 != "binding")))

def completeRunInStore (workflowRunId sha : String) : IO Unit := do
  if workflowRunId.isEmpty || sha.isEmpty then throw (IO.userError "A completion requires a lease and revision")
  discard <| Structured.request ⟨"complete", [workflowRunId], [("sha", sha)]⟩

def releaseRunInStore (workflowRunId : String) : IO Unit := do
  let result ← Structured.request ⟨"release", [workflowRunId], []⟩
  unless get result "run_id" == .str workflowRunId && get result "released" == .bool true do
    throw (IO.userError s!"Could not release workflow lease {workflowRunId}")

def queryActiveRuns (repo : String) : IO (List Json) := do
  if repo.isEmpty then return []
  return (← featureStatus repo).flatMap fun feat =>
    let feature := "specs/" ++ field feat "feature"
    (rows (get feat "active_runs")).map fun r =>
      Json.mkObj [("run_id", get r "run_id"), ("workflow", .str "owner-sdd"),
        ("work_unit", .str feature), ("feature", .str feature), ("unit", get r "unit_id"),
        ("holder", get r "holder"), ("binding", get r "binding"), ("status", .str "running"),
        ("state", .str "active"), ("source", .str "workflow.runs")]

/-- An isolated SQLite index learns foreign receipts from the same publication
that authorized the candidate. Shared databases already index their own providers. -/
private def indexProviders (repo : String) (plan : PlanDocument) (units : List Json) : IO Unit := do
  let tasks := units.flatMap fun u => (rows (get u "tasks")).map text
  let refs := ((plan.tasks.filter (tasks.contains ·.id)).flatMap fun t =>
    t.prerequisites.filterMap fun
      | .localTask _ => none
      | .crossRepo r => if Tasks.away repo r.issue then some r.issue.toLower else none).eraseDups
  if refs.isEmpty then return
  let some (.sqlite file) ← Structured.backend ⟨"ready",[],[]⟩ | return
  for name in (refs.map Tasks.home).eraseDups do
    let path := s!"{← Tasks.mirrors}/{name}.git"
    let sha ← rev path Tasks.pinned
    let (plans, proofs) ← Tasks.plansAt path sha
    withDb (.sqlite file) fun db => db.transaction do
      for p in plans do
        if p.issue.any (fun issue => Tasks.home issue == name && refs.contains issue.toLower) then
          db.save path ⟨name,sha,p⟩ proofs

def availableGraph (repo path holder : String) (plan : PlanDocument) (graph : Json) : IO Json := do
  let candidates := rows (get graph "ready")
  if candidates.isEmpty then return graph
  indexProviders repo plan candidates
  let some offered ← queryReadyUnits repo plan.feature (some holder)
    | throw (IO.userError s!"Cannot read ready units for {repo}/{plan.feature}")
  let (ready, held) := candidates.partition fun u => offered.any (toJson · == get u "tasks")
  let waits := rows (get graph "waiting") ++ held.map fun u =>
    Json.str s!"{path} unit {field u "unit"} is leased or has unmet prerequisites or reviews"
  let byIssue := match plan.issue, ready.head? with
    | some iss, some first =>
      Json.mkObj [(iss.toLower, first.mergeObj (Json.mkObj [("feature", .str s!"specs/{plan.feature}")]))]
    | _, _ => Json.mkObj []
  return Json.mkObj [("ready",toJson ready), ("waiting",toJson waits), ("ready_by_issue",byIssue)]

end OpenMath.Plan
