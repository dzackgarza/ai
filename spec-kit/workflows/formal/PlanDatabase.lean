import PlanIndex

open Lean OpenMath.Wire

namespace OpenMath.Plan

inductive Backend where
  | sqlite (file : System.FilePath)
  | postgres (conn : String)
  | rack

def memoryPort := "5432"

def memoryConnection (dir : String) : String :=
  s!"host={dir}/memory-db port={memoryPort} dbname=memory"

def rackArgs : Array String :=
  #["-T","-C","-o","BatchMode=yes","-o","ClearAllForwardings=yes","rack"]

def rackMemory := memoryConnection "/run/user/1000"

/-- Register files live with the clerk. Explicit synchronization runs there,
    while status and readiness read the indexed verdicts over the database channel. -/
def syncOnRack : IO Json := do
  let remote := "exec \"$HOME/.local/bin/speckit\" --db '" ++ rackMemory ++ "' register-sync"
  let result ← IO.Process.output {cmd := "ssh", args := rackArgs.push remote}
  if result.exitCode != 0 then throw (IO.userError (strip result.stderr))
  let report ← IO.ofExcept (Json.parse result.stdout)
  discard <| IO.ofExcept (report.getObjValAs? Nat "indexed")
  discard <| IO.ofExcept (report.getObjValAs? String "register")
  return report

def Backend.pg : Backend → Bool
  | .sqlite _ => false
  | _ => true

def Backend.register (backend : Backend) : IO (Option System.FilePath) := do
  match backend with
  | .rack => return none
  | .postgres _ => return some "/var/lib/clerk/entries"
  | .sqlite _ =>
    let path := (← IO.getEnv "SPECKIT_REGISTER").getD ""
    return if path.isEmpty then none else some path

private def schema := "
CREATE TABLE IF NOT EXISTS plan_snapshots (
    repo TEXT NOT NULL,
    feature TEXT NOT NULL,
    git_sha TEXT NOT NULL,
    issue_ref TEXT,
    plan_json TEXT NOT NULL,
    loaded_at TEXT NOT NULL,
    PRIMARY KEY (repo, feature, git_sha)
);
CREATE TABLE IF NOT EXISTS task_states (
    repo TEXT NOT NULL,
    feature TEXT NOT NULL,
    task_id TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'in_progress', 'completed', 'blocked')),
    completed_sha TEXT,
    evidence_json TEXT NOT NULL DEFAULT '{}',
    updated_at TEXT NOT NULL,
    PRIMARY KEY (repo, feature, task_id)
);
CREATE TABLE IF NOT EXISTS runs (
    run_id TEXT PRIMARY KEY,
    repo TEXT NOT NULL,
    feature TEXT NOT NULL,
    unit_id TEXT NOT NULL,
    workflow TEXT NOT NULL,
    stage TEXT NOT NULL,
    plan_sha TEXT NOT NULL,
    holder TEXT NOT NULL,
    lease_expires_at TEXT NOT NULL,
    active INTEGER NOT NULL DEFAULT 1,
    state_json TEXT NOT NULL DEFAULT '{}',
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (repo, feature, plan_sha)
        REFERENCES plan_snapshots (repo, feature, git_sha)
);
CREATE UNIQUE INDEX IF NOT EXISTS runs_one_active_lease_per_unit
    ON runs (repo, feature, unit_id)
    WHERE active = 1;
CREATE TABLE IF NOT EXISTS verdicts (
    verdict_id TEXT PRIMARY KEY,
    run_id TEXT NOT NULL REFERENCES runs (run_id),
    subject_sha TEXT NOT NULL,
    reviewer_model TEXT NOT NULL,
    outcome TEXT NOT NULL
        CHECK (outcome IN ('accepted', 'rejected', 'needs_changes')),
    report_ref TEXT NOT NULL DEFAULT '',
    signed_by TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL
);
"

structure Db where
  backend : Backend
  input : IO.FS.Handle
  output : IO.FS.Handle
  register : Option System.FilePath

/-- A quote inside a SQL string is doubled. Literal newlines stay inside the quoted
string. The two clients have SQL parsing enabled and standard string escapes. -/
def q (s : String) : String := "'" ++ s.replace "'" "''" ++ "'"

def jsonText (v : Json) := q v.compress
def sqlOpt (v : Option String) := (v.map q).getD "NULL"

def Db.query (db : Db) (sql : String) : IO (List Json) := do
  if sql.contains '\x00' then throw (IO.userError "NUL in SQL text")
  db.input.putStrLn (sql ++ ";\nSELECT 'end-of-speckit-query';")
  db.input.flush
  let mut result := #[]
  repeat
    let line ← db.output.getLine
    if line.isEmpty then throw (IO.userError "Workflow database command failed")
    let data := strip line
    if data == "end-of-speckit-query" then break
    if !data.isEmpty then result := result.push (← IO.ofExcept (Json.parse data))
  return result.toList

def Db.exec (db : Db) (sql : String) : IO Unit := do
  unless sql.isEmpty do discard <| db.query sql

/-- Table and column names are static. Values enter only through q or jsonText. -/
def Db.select (db : Db) (columns : List String) (from_ : String) : IO (List Json) :=
  let fields := columns.map fun k => q k ++ "," ++ k
  let build := if db.backend.pg then "json_build_object" else "json_object"
  db.query s!"SELECT {build}({",".intercalate fields}) FROM ({from_}) result"

def Db.now (db : Db) :=
  if db.backend.pg then "clock_timestamp()" else "strftime('%Y-%m-%dT%H:%M:%f000+00:00','now')"

def Db.lock (db : Db) := if db.backend.pg then " FOR UPDATE" else ""

def Db.featureLock (db : Db) (repo feature : String) : IO Unit := do
  if db.backend.pg then
    db.exec s!"DO $$ BEGIN PERFORM pg_advisory_xact_lock(hashtextextended({q (repo ++ "/" ++ feature)},0)); END $$"

def Db.transaction (db : Db) (action : IO α) : IO α := do
  db.exec (if db.backend.pg then "BEGIN" else "BEGIN IMMEDIATE")
  try
    let result ← action
    db.exec "COMMIT"
    return result
  catch e =>
    try db.exec "ROLLBACK" catch _ => pure ()
    throw e

def withDb (backend : Backend) (action : Db → IO α) : IO α := do
  let args ← match backend with
    | .sqlite file => do
      if let some dir := file.parent then IO.FS.createDirAll dir
      pure #["sqlite3","-batch","-bail","-init","/dev/null","-cmd",".timeout 5000",file.toString]
    | .postgres conn =>
      pure #["psql","-X","-qAtw","-v","ON_ERROR_STOP=1","-d",conn]
    | .rack =>
      pure (#["ssh"] ++ rackArgs.push
        ("exec stdbuf -oL psql -X -qAtw -v ON_ERROR_STOP=1 -d '" ++ rackMemory ++ "'"))
  let child ← IO.Process.spawn {
    cmd := "stdbuf", args := #["-oL"] ++ args, stdin := .piped, stdout := .piped }
  let (input, child) ← child.takeStdin
  let db : Db := ⟨backend, input, child.stdout, ← backend.register⟩
  try
    if backend.pg then
      db.exec "SET standard_conforming_strings = on; SET search_path = pg_catalog, workflow; SET TIME ZONE 'UTC'"
    else
      db.exec ("PRAGMA foreign_keys = ON; " ++ schema)
    action db
  finally
    try
      input.putStrLn (if backend.pg then "\\q" else ".quit")
      input.flush
    catch _ => pure ()
    discard <| child.wait

def ownerWhere (repo feature : String) : String :=
  s!"repo={q repo} AND feature={q feature}"

def recordOwner (row : Json) : Owner := (field row "repo", field row "feature")
def recordKey (row : Json) (column : String) : Node := (recordOwner row,field row column)

def decode (value : Json) : IO Json := do
  if let .str s := value then return ← IO.ofExcept (Json.parse s)
  return value

def dbPlan (value : Json) : IO PlanDocument := do
  let plan ← IO.ofExcept (fromJson? (α := PlanDocument) (← decode value))
  IO.ofExcept (validate plan)
  return plan

def Db.latest (db : Db) (repo : String := "") (feature : String := "") : IO (List Snapshot) := do
  let repoFilter := if repo == "" then "" else " AND repo=" ++ q repo
  let filter := if feature == "" then "" else " AND feature=" ++ q feature
  let sql := "SELECT repo,feature,git_sha,plan_json FROM (SELECT *,row_number() OVER
    (PARTITION BY repo,feature ORDER BY loaded_at DESC) AS n FROM plan_snapshots
    WHERE 1=1" ++ repoFilter ++ filter ++ ") p WHERE n=1 ORDER BY repo,feature"
  let data ← db.select ["repo","feature","git_sha","plan_json"] sql
  data.mapM fun r => do
    let p ← dbPlan (get r "plan_json")
    unless p.feature == field r "feature" do throw (IO.userError "Mismatched indexed feature")
    return ⟨field r "repo",field r "git_sha",p⟩

def Db.providersOutside (db : Db) (repo : String) (plans : List Snapshot) : IO Providers := do
  if repo == "" then return {}
  let mut needed : Std.HashSet String := {}
  for s in plans do
    for t in s.plan.tasks do
      for p in t.prerequisites do
        if let .crossRepo ref := p then needed := needed.insert ref.issue.toLower
  if needed.isEmpty then return {}
  let issues := ",".intercalate (needed.toList.map q)
  let ids := if db.backend.pg then
    "jsonb_path_query_array(plan_json,'$.tasks[*].id')"
    else "(SELECT json_group_array(json_extract(value,'$.id')) FROM json_each(plan_json,'$.tasks'))"
  let sql := s!"SELECT repo,feature,issue_ref,{ids} AS ids FROM (SELECT *,row_number() OVER
    (PARTITION BY repo,feature ORDER BY loaded_at DESC) AS n FROM plan_snapshots
    WHERE repo<>{q repo}) p WHERE n=1 AND lower(issue_ref) IN ({issues})"
  let mut index := {}
  for row in ← db.select ["repo","feature","issue_ref","ids"] sql do
    let tasks := (rows (← decode (get row "ids"))).map text
    index := indexIds index (recordOwner row) (field row "issue_ref") tasks
  return index

/-- A legacy refresh can reset the task projection to open while preserving
    evidence. Only the corresponding terminal store run establishes failure. -/
def Db.taskFailed (db : Db) : String :=
  let failure := if db.backend.pg then "task_states.evidence_json->>'failed_lease'"
    else "json_extract(task_states.evidence_json,'$.failed_lease')"
  let member := if db.backend.pg then
      "COALESCE(f.state_json->'task_ids',f.state_json->'binding'->'tasks') ? task_states.task_id"
    else "EXISTS (SELECT 1 FROM json_each(COALESCE(json_extract(f.state_json,'$.task_ids'),
      json_extract(f.state_json,'$.binding.tasks'))) WHERE value=task_states.task_id)"
  s!"EXISTS (SELECT 1 FROM runs f WHERE f.run_id={failure} AND f.stage='failed'
    AND f.repo=task_states.repo AND f.feature=task_states.feature AND {member})"

def Db.taskStatus (db : Db) : String :=
  s!"CASE WHEN {db.taskFailed} THEN 'failed' ELSE status END"

def Db.leaseRows (db : Db) (condition : String) : IO (List Json) := do
  let data ← db.select ["repo","feature","run_id","unit_id","holder","stage","state_json",
    "started_at","lease_expires_at"] s!"SELECT *,created_at AS started_at FROM runs WHERE {condition}"
  data.mapM fun row => do
    let state ← decode (get row "state_json")
    return (Json.mkObj ((entries row).filter (·.1 != "state_json"))).mergeObj
      (Json.mkObj [("binding",get state "binding")])

def Db.taskStates (db : Db) (repo feature : String) : IO Json := do
  let [s] ← db.latest repo feature | return Json.mkObj []
  let sql := s!"SELECT task_id,{db.taskStatus} AS status,completed_sha,evidence_json
    FROM task_states WHERE {ownerWhere repo feature}"
  let known := Std.HashSet.ofList (s.plan.tasks.map (·.id))
  let mut output := []
  let states ← db.select ["task_id","status","completed_sha","evidence_json"] sql
  let failures ← if states.any (fun r => field r "status" == "failed") then
      db.leaseRows s!"{ownerWhere repo feature} AND stage='failed'"
    else pure []
  for row in states do
    let id := field row "task_id"
    unless known.contains id do continue
    let evidence ← decode (get row "evidence_json")
    let attempt := failures.find? fun r => get r "run_id" == get evidence "failed_lease"
    let state := Json.mkObj ([("status", get row "status"), ("completed_sha",get row "completed_sha"),
      ("evidence", evidence)] ++ attempt.toList.map ("failed_run", ·))
    output := (id,state) :: output
  return Json.mkObj output

def Db.save (db : Db) (root : Root) (s : Snapshot) (proofs : Receipts)
    (initial : Json := .null) (replaces : Option String := none) : IO Unit := do
  let (repo,feature) := s.owner
  db.featureLock repo feature
  let cond := ownerWhere repo feature
  let latest ← db.select ["git_sha"]
    s!"SELECT git_sha FROM plan_snapshots WHERE {cond} ORDER BY loaded_at DESC LIMIT 1"
  if let row :: _ := latest then
    let old := field row "git_sha"
    if let some expected := replaces then
      let live ← db.select ["run_id"] s!"SELECT run_id FROM runs WHERE {cond} AND active"
      if old != expected || !live.isEmpty then
        throw (IO.userError "The indexed revision changed or acquired an active lease")
    else if ← lacks root old s.sha then
      let names ← branchesWith root old
      let where_ := if names.isEmpty then "no fetched branch of origin contains it"
        else ", ".intercalate (names.take 3) ++ " contains it"
      throw (IO.userError s!"Checkout lacks indexed revision {old} ({where_}). Merge that revision first")
  db.exec s!"INSERT INTO plan_snapshots (repo,feature,git_sha,issue_ref,plan_json,loaded_at)
    VALUES ({q repo},{q feature},{q s.sha},{sqlOpt s.plan.issue},{jsonText (toJson s.plan)},{db.now})
    ON CONFLICT (repo,feature,git_sha) DO UPDATE SET issue_ref=excluded.issue_ref,
    plan_json=excluded.plan_json, loaded_at=excluded.loaded_at"
  let released ← db.select ["state_json"] s!"SELECT state_json FROM runs WHERE {cond} AND stage='released'"
  let mut unfinished : List String := []
  for row in released do
    let state ← decode (get row "state_json")
    let ids := (state.getObjValAs? (List String) "task_ids").toOption.getD []
    unfinished := ids ++ unfinished
  let values := s.plan.tasks.map fun t =>
    let receipt := if unfinished.contains t.id then .null else proofs[(feature,t.id)]?.getD .null
    let completed := (get receipt "commit").getStr?.toOption
    let status := if completed.isSome then "completed" else "open"
    let provided := get (get initial t.id) "evidence"
    let evidence := if truthy provided then provided else
      (receipt.getObjVal? "evidence").toOption.getD (Json.mkObj [])
    s!"({q repo},{q feature},{q t.id},{q status},{sqlOpt completed},{jsonText evidence},{db.now})"
  db.exec ("INSERT INTO task_states
    (repo,feature,task_id,status,completed_sha,evidence_json,updated_at) VALUES " ++
    ",\n".intercalate values ++ "
    ON CONFLICT (repo,feature,task_id) DO UPDATE SET status=excluded.status,
      completed_sha=excluded.completed_sha, updated_at=excluded.updated_at,
      evidence_json=CASE WHEN task_states.evidence_json='{}' THEN excluded.evidence_json
        ELSE task_states.evidence_json END
    WHERE task_states.status<>'in_progress' AND NOT " ++ db.taskFailed)

end OpenMath.Plan
