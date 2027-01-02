import PlanReviews
import Orchestrator

open Lean OpenMath.Wire
namespace OpenMath.Plan

def has (row : Json) (name : String) := (row.getObjVal? name).isOk

inductive LeasePhase where
  | running | completed | failed | released
  deriving DecidableEq, Repr

inductive LeaseRequest where
  | inspect | complete | release | rebind

/-- UTC milliseconds. An attempt starts once, with the estimate from the admitted unit. -/
structure Lease where
  start : Nat
  deadline : Nat
  phase : LeasePhase
  deriving DecidableEq, Repr

namespace Lease

def bind (u : UnitDef) (now : Nat) : Lease :=
  ⟨now, now + u.budget_hours.millis, .running⟩

def unfinished (s : Lease) : Bool := s.phase == .running || s.phase == .released

def step (s : Lease) (now : Nat) (request : LeaseRequest) : Lease :=
  if !s.unfinished then s
  else if s.deadline ≤ now then {s with phase := .failed}
  else match request with
    | .inspect => s
    | .complete => {s with phase := if s.phase == .running then .completed else s.phase}
    | .release => {s with phase := .released}
    | .rebind => {s with phase := .running}

theorem bind_deadline (u : UnitDef) (now : Nat) :
    (bind u now).start = now ∧ (bind u now).deadline = now + u.budget_hours.millis :=
  ⟨rfl, rfl⟩

theorem unfinished_due {s : Lease} {now : Nat} (openTask : s.unfinished = true)
    (due : s.deadline ≤ now) (request : LeaseRequest) :
    (s.step now request).phase = .failed := by
  simp [step, openTask, due]

theorem completion_at_deadline {s : Lease} (running : s.phase = .running) :
    (s.step s.deadline .complete).phase = .failed :=
  unfinished_due (by simp [unfinished, running]) (Nat.le_refl _) .complete

inductive Reachable (initial : Lease) : Lease → Prop where
  | refl : Reachable initial initial
  | next {s : Lease} (prior : Reachable initial s) (now : Nat) (request : LeaseRequest) :
      Reachable initial (s.step now request)

theorem failure_terminal {s t : Lease} (failed : s.phase = .failed) (path : Reachable s t) :
    t = s := by
  induction path with
  | refl => rfl
  | next _ _ _ ih => simp [ih, step, unfinished, failed]

theorem interval_invariant {s t : Lease} (path : Reachable s t) :
    t.start = s.start ∧ t.deadline = s.deadline := by
  induction path with
  | refl => exact ⟨rfl, rfl⟩
  | next _ now request ih =>
    unfold step
    split
    · exact ih
    split
    · exact ih
    cases request <;> exact ih

theorem original_deadline {u : UnitDef} {start : Nat} {t : Lease}
    (path : Reachable (bind u start) t) :
    t.deadline = start + u.budget_hours.millis :=
  (interval_invariant path).2.trans (bind_deadline u start).2

theorem due_continuation {u : UnitDef} {start now : Nat} {s t : Lease}
    (prior : Reachable (bind u start) s) (openTask : s.unfinished = true)
    (due : start + u.budget_hours.millis ≤ now) (request : LeaseRequest)
    (later : Reachable (s.step now request) t) :
    t.phase = .failed ∧ t.deadline = start + u.budget_hours.millis := by
  rw [← original_deadline prior] at due
  have failed := unfinished_due openTask due request
  rw [failure_terminal failed later]
  exact ⟨failed, original_deadline (.next prior now request)⟩

theorem release_rebind {s : Lease} {released rebound : Nat} (active : s.phase = .running)
    (before : released < s.deadline) (remaining : rebound < s.deadline) :
    (s.step released .release).step rebound .rebind = s := by
  cases s
  simp_all [step, unfinished, Nat.not_le_of_lt]

theorem rebind_remaining {u : UnitDef} {start now : Nat} {s : Lease}
    (prior : Reachable (bind u start) s) (held : s.phase = .released)
    (spent : start < now) (before : now < s.deadline) :
    let next := s.step now .rebind
    next.phase = .running ∧ next.deadline = start + u.budget_hours.millis ∧
      next.deadline - now < u.budget_hours.millis := by
  have deadline := original_deadline prior
  have running : (s.step now .rebind).phase = .running := by
    simp [step, unfinished, held, Nat.not_le_of_lt before]
  have same := original_deadline (.next prior now .rebind)
  exact ⟨running, same, by omega⟩

end Lease

def Db.millis (db : Db) (stamp : String) : String :=
  if db.backend.pg then s!"floor(extract(epoch from {stamp}) * 1000)::bigint"
  else s!"(strftime('%s',{stamp}) * 1000 + substr(strftime('%f',{stamp}),4,3))"

def Db.timestamp (db : Db) (ms : Nat) : String :=
  if db.backend.pg then s!"to_timestamp({ms}::numeric / 1000)"
  else s!"strftime('%Y-%m-%dT%H:%M:%f000+00:00',{ms} / 1000.0,'unixepoch')"

def Db.clockMs (db : Db) : IO Nat := do
  let [r] ← db.select ["ms"] s!"SELECT {db.millis db.now} AS ms"
    | throw (IO.userError "Missing database clock")
  IO.ofExcept (r.getObjValAs? Nat "ms")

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
  if has binding "budget" && get (get binding "budget") "hours" != u.budget_hours.json then
    throw "The binding estimate differs from the planned unit"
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

def Db.runs (db : Db) (filter : String) : IO (List Json) :=
  db.select ["run_id","repo","feature","unit_id","plan_sha","holder","state_json","stage","start_ms","deadline_ms"]
    s!"SELECT *,{db.millis "created_at"} AS start_ms,{db.millis "lease_expires_at"} AS deadline_ms
      FROM runs WHERE {filter}{db.lock}"

def Db.snapshot (db : Db) (row : Json) : IO PlanDocument := do
  let (repo,feature) := recordOwner row
  let sql := s!"SELECT plan_json FROM plan_snapshots WHERE {ownerWhere repo feature}
    AND git_sha={q (field row "plan_sha")}"
  let [r] ← db.select ["plan_json"] sql | throw (IO.userError "Missing leased plan")
  dbPlan (get r "plan_json")

def Db.leaseTasks (db : Db) (row : Json) : IO (List String) := do
  let state ← decode (get row "state_json")
  if has state "task_ids" then return ← IO.ofExcept (state.getObjValAs? (List String) "task_ids")
  let binding := get state "binding"
  let tasks ← if has binding "returned" then IO.ofExcept (binding.getObjValAs? (List String) "tasks")
    else do
      let p ← db.snapshot row
      let some u := p.units.find? (·.id == field row "unit_id")
        | throw (IO.userError "Missing leased unit")
      pure u.task_ids
  return tasks

def Db.transition (db : Db) (row : Json) (request : LeaseRequest) : IO Lease := do
  let state ← decode (get row "state_json")
  let phase : LeasePhase := match field row "stage" with
    | "failed" => .failed
    | "released" => .released
    | _ => .running
  let start ← if has state "lease_start_ms" then IO.ofExcept (state.getObjValAs? Nat "lease_start_ms")
    else IO.ofExcept (row.getObjValAs? Nat "start_ms")
  let lease : Lease := ⟨start, ← IO.ofExcept (row.getObjValAs? Nat "deadline_ms"), phase⟩
  let next := lease.step (← db.clockMs) request
  if lease.phase == next.phase then return next
  let stage ← match next.phase with
    | .running => do
      db.exec s!"UPDATE runs SET stage='rebound',updated_at={db.now} WHERE run_id={q (field row "run_id")}"
      return next
    | .completed => pure "completed"
    | .released => pure "released"
    | .failed => pure "failed"
  let (repo,feature) := recordOwner row
  let id := field row "run_id"
  let binding := get state "binding"
  let tasks ← db.leaseTasks row
  if next.phase == .failed then
    let reason := jsonText (Json.mkObj [("failed_lease",.str id)])
    let retain := if db.backend.pg then "task_states.evidence_json || excluded.evidence_json"
      else "json_patch(task_states.evidence_json,excluded.evidence_json)"
    let values := tasks.map fun t => s!"({q repo},{q feature},{q t},'blocked',{reason},{db.now})"
    db.exec s!"INSERT INTO task_states (repo,feature,task_id,status,evidence_json,updated_at)
      VALUES {",".intercalate values} ON CONFLICT (repo,feature,task_id) DO UPDATE
      SET status='blocked',evidence_json={retain},updated_at=excluded.updated_at
      WHERE task_states.status IN ('in_progress','open')"
  else if !has binding "returned" then
    db.exec s!"UPDATE task_states SET status='open',updated_at={db.now}
      WHERE {ownerWhere repo feature} AND task_id IN ({",".intercalate (tasks.map q)})
      AND status='in_progress'"
  let frozen := state.setObjVal! "task_ids" (toJson tasks)
  db.exec s!"UPDATE runs SET active=false, stage={q stage},state_json={jsonText frozen},updated_at={db.now}
    WHERE run_id={q id}"
  return next

def Db.expire (db : Db) (repo feature : String) : IO Unit := do
  let due := if db.backend.pg then "lease_expires_at <= clock_timestamp()"
    else "julianday(lease_expires_at) <= julianday('now')"
  for row in ← db.runs s!"(active OR stage='released') AND {due}" do discard <| db.transition row .inspect
  if repo.isEmpty || feature.isEmpty then return
  db.exec s!"UPDATE task_states SET status='blocked',completed_sha=NULL,updated_at={db.now}
    WHERE {ownerWhere repo feature} AND status IN ('open','completed') AND {db.taskFailed}"
  let last := s!"{ownerWhere repo feature} AND NOT active AND stage='expired' AND {due}
    AND NOT EXISTS (SELECT 1 FROM runs newer WHERE newer.repo=runs.repo
      AND newer.feature=runs.feature AND newer.unit_id=runs.unit_id
      AND newer.created_at>=runs.created_at AND newer.run_id<>runs.run_id)"
  for row in ← db.runs last do discard <| db.transition row .inspect

def failure (run : String) := Json.mkObj [("failed_lease",.str run)]

def Db.requestedRun (db : Db) (run : String) : IO Json := do
  let [row] ← db.runs s!"(active OR stage IN ('released','failed')) AND run_id={q run}"
    | throw (IO.userError s!"Active run not found: {run}")
  return row

def Db.release (db : Db) (run : String) : IO Json := do
  let row ← db.requestedRun run
  if (← db.transition row .release).phase == .failed then return failure run
  if field row "stage" == "released" then throw (IO.userError s!"Already released: {run}")
  return Json.mkObj [("run_id",.str run),("released",.bool true)]
def Db.bindUnit (db : Db) (root : Root) (repo feature id holder : String)
    (binding : Json) : IO Json := do
  db.featureLock repo feature
  let cond := ownerWhere repo feature ++ " AND unit_id=" ++ q id
  let active ← db.select ["run_id","holder"] s!"SELECT * FROM runs WHERE {cond} AND active{db.lock}"
  if let r :: _ := active then
    throw (IO.userError s!"Unit {repo}/{feature}:{id} is already held by {field r "holder"} (run {field r "run_id"})")
  if has binding "workflow_run_id" then
    throw (IO.userError "An existing lease cannot be bound again")
  let returned := has binding "returned"
  let released ← db.runs s!"{ownerWhere repo feature} AND stage='released'"
  let initial ← db.index repo
  let some old := initial.plans.find? (·.plan.feature == feature)
    | throw (IO.userError s!"Unit {repo}/{feature}:{id} is not ready")
  let s ← if returned then proposal root initial old id binding else pure old
  let w ← if returned then db.index repo [s] else pure initial
  let some u := s.plan.units.find? (·.id == id)
    | throw (IO.userError s!"Unit {repo}/{feature}:{id} is not ready")
  unless w.eligible s u (some holder) returned do throw (IO.userError (notReady w s u holder returned))
  let run ← newId
  let record ← IO.ofExcept (bindingRecord s u run binding)
  let prior ← released.filterM fun row => do
    let ids ← db.leaseTasks row
    return ids.any u.task_ids.contains
  let now ← db.clockMs
  let lease ← match prior with
    | [] => pure (Lease.bind u now)
    | [row] => do
      let ids ← db.leaseTasks row
      unless ids.length == u.task_ids.length && ids.all u.task_ids.contains do
        throw (IO.userError "A released assignment must retain its task set")
      let next ← db.transition row .rebind
      if next.phase == .failed then return failure (field row "run_id")
      pure next
    | _ => throw (IO.userError "Cannot combine distinct released deadlines")
  let state := record.mergeObj (Json.mkObj ([("task_ids",toJson u.task_ids)] ++
    if prior.isEmpty then [] else [("lease_start_ms",toJson lease.start)]))
  if lease.start == lease.deadline then throw (IO.userError "The lease estimate is below one millisecond")
  let start := db.timestamp now
  let expiry := db.timestamp lease.deadline
  if db.backend.pg then db.exec "SET LOCAL speckit.lease_revision = '2'"
  let values := ",".intercalate ([run,repo,feature,id,s.plan.workflow,"execute",s.sha,holder].map q)
  db.exec s!"INSERT INTO runs (run_id,repo,feature,unit_id,workflow,stage,plan_sha,holder,
    lease_expires_at,active,state_json,created_at,updated_at) VALUES
    ({values},{expiry},true,{jsonText state},{start},{start})"
  let tasks := ",".intercalate (u.task_ids.map q)
  db.exec s!"UPDATE task_states SET status='in_progress',updated_at={db.now}
    WHERE {ownerWhere repo feature} AND task_id IN ({tasks})"
  let [row] ← db.select ["run_id","repo","feature","unit_id","plan_sha","holder","created_at","lease_expires_at"]
    s!"SELECT * FROM runs WHERE run_id={q run} AND {db.millis "created_at"}={now}
      AND {db.millis "lease_expires_at"}={lease.deadline}"
    | throw (IO.userError "The store did not preserve the planned lease interval")
  return row.mergeObj (Json.mkObj [("task_ids",toJson u.task_ids),("paths",toJson u.paths)])

def verified (proofs : Receipts) (feature sha : String) (ids : List String) : Bool :=
  ids.all fun id => proofs[(feature,id)]?.any fun r => field r "commit" == sha

theorem receipt_for_every_task {proofs : Receipts} {feature sha : String} {ids : List String}
    (ok : verified proofs feature sha ids = true) {id : String} (member : id ∈ ids) :
    ∃ r, proofs[(feature,id)]? = some r ∧ field r "commit" = sha := by
  have h := List.all_eq_true.mp ok id member
  cases eq : proofs[(feature,id)]? <;> simp [eq] at h ⊢
  exact h

def Db.complete (db : Db) (root : Root) (run sha : String) (evidence : Json) : IO Json := do
  let row ← db.requestedRun run
  let observed ← db.transition row .inspect
  if observed.phase == .failed then return failure run
  unless observed.phase == .running do throw (IO.userError s!"Active run not found: {run}")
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
  if (← db.transition row .complete).phase == .failed then return failure run
  db.save root ⟨repo,head,plan⟩ proofs initial
  return Json.mkObj [("run_id",.str run),("repo",.str repo),("feature",.str feature),
    ("unit_id",.str id),("completed_sha",.str sha),("task_ids",toJson u.task_ids)]

end OpenMath.Plan
