import PlanDatabase

open Lean OpenMath.Wire
namespace OpenMath.Plan

structure Delivery where
  run : String
  repo : String
  feature : String
  holder : String
  tasks : List String

def Delivery.key (d : Delivery) (id : String) : Node := ((d.repo,d.feature),id)

def Db.deliveries (db : Db) (reviewed := true) : IO (List Delivery) := do
  let ids := if db.backend.pg then
    "COALESCE(r.state_json->'binding'->'tasks',
      (SELECT u->'task_ids' FROM jsonb_array_elements(p.plan_json->'units') u
       WHERE u->>'id'=r.unit_id))"
    else "COALESCE(json_extract(r.state_json,'$.binding.tasks'),
      (SELECT json_extract(value,'$.task_ids') FROM json_each(p.plan_json,'$.units')
       WHERE json_extract(value,'$.id')=r.unit_id))"
  let condition := if reviewed then " AND r.workflow='owner-sdd'" else ""
  let sql := s!"SELECT r.run_id,r.repo,r.feature,r.holder,{ids} AS tasks
    FROM runs r JOIN plan_snapshots p ON (p.repo,p.feature,p.git_sha)=(r.repo,r.feature,r.plan_sha)
    WHERE r.stage='completed'{condition} ORDER BY r.updated_at,r.created_at"
  let data ← db.select ["run_id","repo","feature","holder","tasks"] sql
  data.mapM fun r => do
    let tasks ← IO.ofExcept (fromJson? (α := List String) (← decode (get r "tasks")))
    return ⟨field r "run_id",field r "repo",field r "feature",field r "holder",tasks⟩

def Db.completed (db : Db) : IO (Std.HashMap Node String) := do
  let data ← db.select ["repo","feature","task_id","completed_sha"]
    "SELECT * FROM task_states WHERE status='completed' AND completed_sha IS NOT NULL"
  return Std.HashMap.ofList (data.map fun r => (recordKey r "task_id",field r "completed_sha"))

def Db.reviews (db : Db) : IO (Std.HashMap Node Review) := do
  if !db.backend.pg && db.register.isNone then return {}
  let data ← db.select ["verdict_id","run_id","reviewer_model"]
    "SELECT * FROM verdicts WHERE verdict_id LIKE 'register-%'"
  let mut latest : Std.HashMap String (Nat × Decision) := {}
  for row in data do
    let some n := ((field row "verdict_id").splitOn "-")[1]?.bind String.toNat? | continue
    let id := field row "run_id"
    let decision := match (field row "reviewer_model").dropPrefix "register:" |>.toString with
      | "accepted" => Decision.accepted
      | "adverse" => Decision.adverse
      | _ => Decision.pending
    if latest[id]?.all (·.1 < n) then latest := latest.insert id (n,decision)
  let mut result : Std.HashMap Node Review := {}
  for d in ← db.deliveries do
    let current := latest[d.run]?
    let r : Review := ⟨d.holder,(current.map Prod.snd).getD .absent,current.map Prod.fst⟩
    for id in d.tasks do result := result.insert (d.key id) r
  return result

def Db.index (db : Db) (repo := "") (overlay : List Snapshot := []) (review := true) :
    IO Index := do
  let plans := overlay ++ (← db.latest repo).filter (fun s => !overlay.any (·.owner == s.owner))
  let outside ← db.providersOutside repo plans
  let owners := outside.toList.filterMap fun (_,owner) => owner.map Prod.fst
  let scope := if repo == "" then "" else
    " WHERE repo IN (" ++ ",".intercalate ((repo :: owners).eraseDups.map q) ++ ")"
  let statuses ← db.select ["repo","feature","task_id","status"] ("SELECT * FROM task_states" ++ scope)
  let active ← db.select ["repo","feature","unit_id"] "SELECT * FROM runs WHERE active"
  let issues := providers plans outside
  let reviews ← if review then db.reviews else pure {}
  return {
    plans, issues, reviews
    states := Std.HashMap.ofList (statuses.map fun r => (recordKey r "task_id",field r "status"))
    leased := Std.HashSet.ofList (active.map (recordKey · "unit_id")) }

def newId : IO String := do
  let raw ← IO.FS.readFile "/proc/sys/kernel/random/uuid"
  return ((raw.replace "-" "").take 12).toString

def Db.verdict (db : Db) (id run sha model outcome ref signer : String) : IO Json := do
  unless ["accepted","rejected","needs_changes"].contains outcome do
    throw (IO.userError s!"Invalid verdict outcome: {outcome}")
  let fields := [id,run,sha,model,outcome,ref,signer].map q
  db.exec s!"INSERT INTO verdicts
    (verdict_id,run_id,subject_sha,reviewer_model,outcome,report_ref,signed_by,created_at)
    VALUES ({",".intercalate fields},{db.now}) ON CONFLICT (verdict_id) DO UPDATE SET
    subject_sha=excluded.subject_sha,reviewer_model=excluded.reviewer_model,outcome=excluded.outcome"
  return Json.mkObj [("verdict_id",.str id), ("run_id",.str run), ("subject_sha",.str sha),
    ("reviewer_model",.str model), ("outcome",.str outcome)]

def Db.record (db : Db) (run sha model outcome ref signer repo commits : String) : IO Json := do
  if repo.isEmpty != commits.isEmpty then
    throw (IO.userError "Supply the native repository and reviewed commits together")
  if repo.isEmpty then
    let found ← db.select ["run_id"] s!"SELECT run_id FROM runs WHERE run_id={q run}"
    if found.isEmpty then throw (IO.userError s!"Run not found: {run}")
    return ← db.verdict (← newId) run sha model outcome ref signer
  let completed ← db.completed
  let names := commits.splitOn ","
  let mut indexed := #[]
  for d in ← db.deliveries false do
    if d.repo == repo && d.holder == "speckit-flow:" ++ run &&
        d.tasks.any (fun id => completed[d.key id]?.any names.contains) then
      indexed := indexed.push (← db.verdict (← newId) d.run sha model outcome ref signer)
  return .arr indexed

def readEntries (directory : Root) : IO (List Json) := do
  let .ok files ← directory.readDir.toBaseIO | return []
  let mut result := []
  for f in files do
    if f.path.extension != some "json" then continue
    let .ok raw ← (IO.FS.readFile f.path).toBaseIO | return []
    result := (← IO.ofExcept (Json.parse raw)) :: result
  return result

def Db.syncRegister (db : Db) : IO Json := do
  let some directory := db.register | throw (IO.userError "No review register configured")
  let records ← readEntries directory
  let mut requests := []
  let mut outcomes : Std.HashMap Nat (List String) := {}
  for entry in records do
    let subject := get entry "subject"
    if field entry "form" == "request" && field subject "phase" == "contribution" then
      requests := entry :: requests
    if field entry "form" == "review" && (entry.getObjVal? "outcome").isOk then
      let n ← IO.ofExcept (entry.getObjValAs? Nat "request")
      outcomes := outcomes.insert n (field entry "outcome" :: outcomes.getD n [])
  let completed ← db.completed
  let delivered ← db.deliveries
  let mut count := 0
  for entry in requests do
    let n ← IO.ofExcept (entry.getObjValAs? Nat "number")
    let subject := get entry "subject"
    let runs := texts subject "runs"
    let commits := texts subject "commits" ++ texts (get entry "facts") "commits"
    let state := decideReview (outcomes.getD n [])
    for d in delivered do
      unless d.repo.toLower == (field subject "repository").toLower &&
          runs.contains (d.holder.dropPrefix "speckit-flow:").toString do continue
      unless d.tasks.any (fun tid => completed[d.key tid]?.any commits.contains ||
          field subject "unit" == s!"specs/{d.feature}:{tid}") do continue
      discard <| db.verdict s!"register-{n}-{d.run}" d.run (field subject "revision")
        ("register:" ++ state.label) (if state == .accepted then "accepted" else "needs_changes")
        s!"clerk:request:{n}" "clerk"
      count := count + 1
  return Json.mkObj [("register",.str directory.toString),("indexed",toJson count)]

def Db.status (db : Db) (w : Index) (feature := "") : IO Json := do
  let active ← db.select ["repo","feature","run_id","unit_id","holder","stage","state_json",
    "started_at","lease_expires_at"] "SELECT *,created_at AS started_at FROM runs WHERE active"
  let verdicts ← db.select ["repo","feature","verdict_id","run_id","subject_sha","reviewer_model",
    "outcome","report_ref","signed_by","created_at"]
    "SELECT r.repo,r.feature,v.* FROM verdicts v JOIN runs r USING(run_id) ORDER BY v.created_at DESC"
  let clean := fun r => Json.mkObj ((entries r).filter fun (k,_) =>
    !["repo","feature","state_json"].contains k)
  let mut result := #[]
  for s in w.plans do
    if feature != "" && s.plan.feature != feature then continue
    let runs ← (active.filter (recordOwner · == s.owner)).mapM fun row => do
      let state ← decode (get row "state_json")
      return (clean row).mergeObj (Json.mkObj [("binding",get state "binding")])
    let latest := (verdicts.filter (recordOwner · == s.owner)).map clean
    result := result.push (w.statusRow s runs latest)
  return .arr result

end OpenMath.Plan
