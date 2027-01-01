import PlanReviews
import Orchestrator

open Lean OpenMath.Wire
namespace OpenMath.Plan

def has (row : Json) (name : String) := (row.getObjVal? name).isOk

def terms (binding : Json) : Json :=
  let budget := get binding "budget"
  if !budget.getObj?.isOk then binding else
    let fixed := Json.mkObj ((entries budget).filter fun (k,_) => !["paused","stopped"].contains k)
    binding.mergeObj (Json.mkObj [("budget",fixed)])

def Db.requireExpired (db : Db) (cond holder : String) (binding : Json) : IO Unit := do
  if !has binding "workflow_run_id" then return
  let sql := s!"SELECT * FROM runs WHERE {cond} ORDER BY created_at DESC,run_id DESC LIMIT 1{db.lock}"
  let last ← db.select ["run_id","holder","stage","state_json"] sql
  unless last.any (fun r => field r "run_id" == field binding "workflow_run_id" &&
      field r "holder" == holder && field r "stage" == "expired") do
    throw (IO.userError "Only the latest expired lease of the same holder can be reacquired")
  let state ← decode (get (last.headD .null) "state_json")
  if terms (get state "binding") != terms binding then
    throw (IO.userError "The expired binding and the proposed assignment differ")

def returnedPlan (raw : String) (binding : Json) : IO PlanDocument := do
  if (← Orchestrator.sha256 (Orchestrator.strip raw)) != field binding "returned" then
    throw (IO.userError "The returned plan differs from its binding")
  IO.ofExcept (parseText raw)

def insertion (before after : PlanDocument) (original raw : Json) (id : String) (index : Nat) :
    Bool := Id.run do
  let some u := after.units[index]? | return false
  if u.id != id || after.units.length != before.units.length + 1 ||
      before.units.any (·.id == id) || before.tasks.any (fun t => u.task_ids.contains t.id) then
    return false
  let tasks := (rows (get raw "tasks")).filter fun t => !u.task_ids.contains (field t "id")
  let units := (rows (get raw "units")).eraseIdx index
  let ms := (rows (get raw "milestones")).filter fun m =>
    field m "id" != u.milestone_id || before.milestones.any (·.id == u.milestone_id)
  return raw.mergeObj (Json.mkObj [("units",toJson units),("tasks",toJson tasks),
    ("milestones",toJson ms)]) == original

def proposal (root : Root) (w : Index) (s : Snapshot) (id : String) (binding : Json) :
    IO Snapshot := do
  let base := field binding "base_sha"
  let evidence ← projection root s.repo base [s.plan]
  let path := s!"specs/{s.plan.feature}/plan.json"
  let raw ← IO.FS.readFile (root / path)
  let after ← returnedPlan raw binding
  let index := s.plan.units.findIdx fun u =>
    !u.task_ids.all (fun t => evidence.contains (s.plan.feature,t) && w.done (s.key t))
  let original ← IO.ofExcept (Json.parse (← git root ["show",s!"{base}:{path}"]))
  unless insertion s.plan after original (← IO.ofExcept (Json.parse raw)) id index do
    throw (IO.userError "Insert just one new unit before the first unfinished unit without changing existing records")
  if after.units.any (fun u => u.id == id && u.task_ids.any (fun t => w.states.contains (s.key t))) then
    throw (IO.userError "A returned task cannot reuse an indexed task ID")
  return {s with plan := after}

def bindingRecord (s : Snapshot) (u : UnitDef) (run : String) (binding : Json) : Except String Json := do
  if binding == .null then return Json.mkObj []
  unless field binding "base_sha" != "" && field binding "unit" == u.id &&
      get binding "tasks" == toJson u.task_ids && get binding "paths" == toJson u.paths &&
      field binding "feature" == "specs/" ++ s.plan.feature do
    throw "Native binding does not match the ready unit"
  let assigned := binding.mergeObj (Json.mkObj [("workflow_run_id",.str run)])
  return Json.mkObj [("binding",assigned)]

def notReady (w : Index) (s : Snapshot) (u : UnitDef) (holder : String) (returned : Bool) :=
  let waits := (w.awaited s [u] (some holder) returned).map fun (k,r) =>
    let name := if k.1 == s.owner then k.2 else nodeName k
    let request := (r.request.map (fun n => s!", request {n}")).getD ""
    s!"{name} ({r.decision.label}{request})"
  let gaps := s.plan.search.gaps u.paths u.task_ids []
  s!"Unit {nodeName (s.key u.id)} is not ready (missing prerequisites or non-open tasks)" ++
    (if waits.isEmpty then "" else "; waiting for an accepted review: " ++ ", ".intercalate waits) ++
    (if gaps.isEmpty then "" else "; " ++ searchRefusal s.plan.feature gaps)

def Db.bindUnit (db : Db) (root : Root) (repo feature id holder : String) (ttl : Int)
    (binding : Json) : IO Json := do
  db.featureLock repo feature
  let cond := ownerWhere repo feature ++ " AND unit_id=" ++ q id
  let active ← db.select ["run_id","holder"] s!"SELECT * FROM runs WHERE {cond} AND active{db.lock}"
  if let r :: _ := active then
    throw (IO.userError s!"Unit {repo}/{feature}:{id} is already held by {field r "holder"} (run {field r "run_id"})")
  db.requireExpired cond holder binding
  let returned := has binding "returned"
  let initial ← db.index repo
  let some old := initial.plans.find? (·.plan.feature == feature)
    | throw (IO.userError s!"Unit {repo}/{feature}:{id} is not ready")
  let s ← if returned then proposal root initial old id binding else pure old
  let w ← if returned then db.index repo [s] else pure initial
  let some u := s.plan.units.find? (·.id == id)
    | throw (IO.userError s!"Unit {repo}/{feature}:{id} is not ready")
  unless w.eligible s u (some holder) returned do throw (IO.userError (notReady w s u holder returned))
  let run ← newId
  let state ← IO.ofExcept (bindingRecord s u run binding)
  let expiry := if db.backend.pg then s!"clock_timestamp() + ({ttl}) * interval '1 second'"
    else s!"strftime('%Y-%m-%dT%H:%M:%f000+00:00','now','{ttl} seconds')"
  if db.backend.pg then db.exec "SET LOCAL speckit.lease_revision = '2'"
  let values := ",".intercalate ([run,repo,feature,id,s.plan.workflow,"execute",s.sha,holder].map q)
  db.exec s!"INSERT INTO runs (run_id,repo,feature,unit_id,workflow,stage,plan_sha,holder,
    lease_expires_at,active,state_json,created_at,updated_at) VALUES
    ({values},{expiry},true,{jsonText state},{db.now},{db.now})"
  let tasks := ",".intercalate (u.task_ids.map q)
  db.exec s!"UPDATE task_states SET status='in_progress',updated_at={db.now}
    WHERE {ownerWhere repo feature} AND task_id IN ({tasks})"
  let [row] ← db.select ["run_id","repo","feature","unit_id","plan_sha","holder","lease_expires_at"]
    s!"SELECT * FROM runs WHERE run_id={q run}" | throw (IO.userError "Lease not found")
  return row.mergeObj (Json.mkObj [("task_ids",toJson u.task_ids),("paths",toJson u.paths)])

def Db.runs (db : Db) (filter : String) : IO (List Json) :=
  db.select ["run_id","repo","feature","unit_id","plan_sha","holder","state_json"]
    s!"SELECT * FROM runs WHERE active AND {filter}{db.lock}"

def Db.snapshot (db : Db) (row : Json) : IO PlanDocument := do
  let (repo,feature) := recordOwner row
  let sql := s!"SELECT plan_json FROM plan_snapshots WHERE {ownerWhere repo feature}
    AND git_sha={q (field row "plan_sha")}"
  let [r] ← db.select ["plan_json"] sql | throw (IO.userError "Missing leased plan")
  dbPlan (get r "plan_json")

def Db.endRun (db : Db) (row : Json) (stage : String) : IO Unit := do
  let (repo,feature) := recordOwner row
  let binding := get (← decode (get row "state_json")) "binding"
  if stage != "completed" && !has binding "returned" then
    let p ← db.snapshot row
    let some u := p.units.find? (·.id == field row "unit_id")
      | throw (IO.userError "Missing leased unit")
    db.exec s!"UPDATE task_states SET status='open',updated_at={db.now}
      WHERE {ownerWhere repo feature} AND task_id IN ({",".intercalate (u.task_ids.map q)})
      AND status='in_progress'"
  db.exec s!"UPDATE runs SET active=false, stage={q stage},updated_at={db.now}
    WHERE run_id={q (field row "run_id")}"

def Db.expire (db : Db) : IO Unit := do
  let due := if db.backend.pg then "lease_expires_at <= now()"
    else "julianday(lease_expires_at) <= julianday('now')"
  for row in ← db.runs due do db.endRun row "expired"

def Db.release (db : Db) (run : String) : IO Json := do
  let [row] ← db.runs s!"run_id={q run}" | throw (IO.userError s!"Active run not found: {run}")
  db.endRun row "released"
  return Json.mkObj [("run_id",.str run),("released",.bool true)]

def verified (proofs : Receipts) (feature sha : String) (ids : List String) : Bool :=
  ids.all fun id => proofs[(feature,id)]?.any fun r => field r "commit" == sha

theorem receipt_for_every_task {proofs : Receipts} {feature sha : String} {ids : List String}
    (ok : verified proofs feature sha ids = true) {id : String} (member : id ∈ ids) :
    ∃ r, proofs[(feature,id)]? = some r ∧ field r "commit" = sha := by
  have h := List.all_eq_true.mp ok id member
  cases eq : proofs[(feature,id)]? <;> simp [eq] at h ⊢
  exact h

def Db.complete (db : Db) (root : Root) (run sha : String) (evidence : Json) : IO Json := do
  let [row] ← db.runs s!"run_id={q run}" | throw (IO.userError s!"Active run not found: {run}")
  let (repo,feature) := recordOwner row
  let id := field row "unit_id"
  let binding := get (← decode (get row "state_json")) "binding"
  unless isSha sha do throw (IO.userError "Expected a full commit id")
  let plan ← if has binding "returned" then do
      returnedPlan (← git root ["show",s!"{sha}:specs/{feature}/plan.json"]) binding
    else db.snapshot row
  let some u := plan.units.find? (·.id == id) | throw (IO.userError "Missing leased unit")
  let [receipt] ← executions root (sha ++ "^!") | throw (IO.userError s!"Missing execution receipt for {sha}")
  let holder := field row "holder"
  let owner := if holder.startsWith "speckit-flow:" then (holder.dropPrefix "speckit-flow:").toString else run
  unless receipt.matches feature owner u do
    throw (IO.userError s!"The execution receipt for {sha} belongs to a different run or unit")
  let head ← rev root
  let proofs ← projection root repo head [plan]
  unless verified proofs feature sha u.task_ids do
    throw (IO.userError s!"{sha} does not complete {repo}/{feature} tasks {quoted u.task_ids}")
  let initial := Json.mkObj (u.task_ids.map fun t => (t,Json.mkObj [("evidence",evidence)]))
  db.save root ⟨repo,head,plan⟩ proofs initial
  db.endRun row "completed"
  return Json.mkObj [("run_id",.str run),("repo",.str repo),("feature",.str feature),
    ("unit_id",.str id),("completed_sha",.str sha),("task_ids",toJson u.task_ids)]

end OpenMath.Plan
