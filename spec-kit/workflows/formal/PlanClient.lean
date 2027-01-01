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
  return some (← IO.ofExcept (row.getObjValAs? String "run_id"))

def completeRunInStore (workflowRunId sha : String) : IO Unit := do
  if workflowRunId.isEmpty || sha.isEmpty then throw (IO.userError "A completion requires a lease and revision")
  discard <| Structured.request ⟨"complete", [workflowRunId], [("sha", sha)]⟩

def queryActiveRuns (repo : String) : IO (List Json) := do
  if repo.isEmpty then return []
  return (← featureStatus repo).flatMap fun feat =>
    let feature := "specs/" ++ field feat "feature"
    (rows (get feat "active_runs")).map fun r =>
      Json.mkObj [("run_id", get r "run_id"), ("workflow", .str "owner-sdd"),
        ("work_unit", .str feature), ("feature", .str feature), ("unit", get r "unit_id"),
        ("holder", get r "holder"), ("binding", get r "binding"), ("status", .str "running"),
        ("state", .str "active"), ("source", .str "workflow.runs")]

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
        ready := ready ++ [u.binding]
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

end OpenMath.Plan
