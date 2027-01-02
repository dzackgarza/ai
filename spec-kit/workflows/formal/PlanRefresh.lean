import PlanStore
import PlanCheckout

open Lean OpenMath.Wire
namespace OpenMath.Plan

def note (message : String) := IO.eprintln ("speckit: " ++ message)

def Db.siblings (db : Db) (root : Root) (repo : String) (committed : Bool) :
    IO (List Snapshot) := do
  if (← origin root) != repo then return []
  let head ← rev root
  let mut seen : Std.HashMap String Bool := {}
  let mut found := []
  for s in ← db.latest repo do
    if !seen.contains s.sha then seen := seen.insert s.sha (← lacks root s.sha head)
    if seen.getD s.sha true then continue
    let feature := s.plan.feature
    try
      let p ← if committed then document root head feature
        else loadFile (root / "specs" / feature / "plan.json")
      if p.feature == feature then found := {s with plan := p} :: found
    catch _ => continue
  return found

def Db.checkCycles (db : Db) (root : Root) (s : Snapshot) (completed : List String)
    (committed : Bool) : IO (Option String) := do
  let siblings := (← db.siblings root s.repo committed).filter (·.owner != s.owner)
  let w ← db.index "" (s :: siblings) false
  let states := completed.foldl (fun m id => m.insert (s.key id) "completed") w.states
  return cycle {w with states} [s.owner]

def Db.loadPlan (db : Db) (root : Root) (s : Snapshot) : IO Unit := do
  let proofs ← projection root s.repo s.sha [s.plan]
  db.transaction do
    if db.backend.pg then
      db.exec "DO $$ BEGIN PERFORM pg_advisory_xact_lock(hashtextextended('workflow.plans',0)); END $$"
    db.save root s proofs
    if let some reason ← db.checkCycles root s [] true then throw (IO.userError reason)

private def Db.replaceLost (db : Db) (root : Root) (s : Snapshot) (base branch : String) :
    IO (Option String) := do
  let (repo,feature) := s.owner
  let cond := ownerWhere repo feature
  let active ← db.select ["holder"] s!"SELECT holder FROM runs WHERE {cond} AND active"
  let why := "no branch of origin contains it, and "
  if let some run := active.head? then
    return some (why ++ field run "holder" ++ " has an active lease")
  unless ← atRevision root base s!"specs/{feature}/plan.json" do
    return some (why ++ branch ++ " has no plan of this feature")
  let plan ← document root base feature
  let proofs ← projection root repo base [plan] false
  let old ← db.select ["task_id"] s!"SELECT task_id FROM task_states WHERE {cond} AND status='completed'"
  db.transaction <| db.save root ⟨repo,base,plan⟩ proofs .null (some s.sha)
  note (s!"replaced indexed revision {s.sha} of {repo}, which no branch of origin contains, " ++
    s!"with {branch} {base} for {feature}; " ++
    s!"{old.length - proofs.size} completed tasks of the lost revision are open again")
  return none

inductive Change where
  | same | newer | behind (branches : List String) (branch base : String)

def Db.refresh (db : Db) (root : Root) (repo feature : String) (reading : Bool)
    (recoverOnly := false) : IO Unit := do
  if repo == "" || (← origin root) != repo then return
  let some head ← checkedHead root | do
    if reading then return
    throw (IO.userError "Commit the initial revision before changing a plan")
  let mut changes : Std.HashMap String Change := {}
  let mut fetched : Option (List String × String) := none
  let discover := !recoverOnly && !db.backend.pg
  let indexed ← db.latest repo (if discover then "" else feature)
  let mut plans := []
  if discover then
    for name in ← committedFeatures root head do
      unless indexed.any (·.plan.feature == name) do
        plans := (← document root head name) :: plans
  for s in indexed do
    if !changes.contains s.sha then
      if ← lacks root s.sha head then
        if fetched.isNone then
          try fetched := some (← fetchHeads root)
          catch e => throw (IO.userError s!"Could not ask origin which branches it holds: {e}")
        let (held,branch) := fetched.getD ([],"")
        let base ← rev root ("refs/remotes/" ++ branch)
        let branches := (← branchesWith root s.sha).filter held.contains
        changes := changes.insert s.sha (.behind branches branch base)
      else
        let same ← unchanged root s.sha head
        changes := changes.insert s.sha (if same then .same else .newer)
    match changes.getD s.sha .same with
    | .same => continue
    | .newer => unless recoverOnly do plans := (← document root head s.plan.feature) :: plans
    | .behind branches branch base =>
      let why ← match branches with
        | name :: _ => pure (some (name ++ " contains it"))
        | [] => db.replaceLost root s base branch
      if let some explanation := why then
        let msg := s!"this checkout lacks indexed revision {s.sha} of {s.plan.feature} ({explanation})"
        unless reading do throw (IO.userError (msg ++ ". Merge that revision first"))
        note (msg ++ "; the shared index is shown")
      else if !recoverOnly && !(← lacks root base head) && !(← unchanged root base head) then
        plans := (← document root head s.plan.feature) :: plans
  if plans.isEmpty then return
  let proofs ← projection root repo head plans
  db.transaction do
    for plan in plans.reverse do db.save root ⟨repo,head,plan⟩ proofs
  let w ← db.index "" [] false
  if let some reason := cycle w (plans.map (repo,·.feature)) then note reason

end OpenMath.Plan
