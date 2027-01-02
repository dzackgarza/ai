import Plan

open Lean OpenMath.Wire
namespace OpenMath.Plan

abbrev Root := System.FilePath
abbrev Receipts := Std.HashMap (String × String) Json

def strip (s : String) := s.trimAscii.toString

def gitOutput (root : Root) (args : List String) : IO IO.Process.Output :=
  IO.Process.output {
    cmd := "git", cwd := some root, args := args.toArray,
    env := #[("GIT_NO_LAZY_FETCH", some "1")]}

def git (root : Root) (args : List String) : IO String := do
  let result ← gitOutput root args
  unless result.exitCode == 0 do throw (IO.userError (strip result.stderr))
  return result.stdout

def rev (root : Root) (name := "HEAD") : IO String := do
  return strip (← git root ["rev-parse", name])

/-- An unborn checkout has a symbolic branch but no commit to index. Missing
    objects, detached invalid revisions and Git failures are still errors. -/
def checkedHead (root : Root) : IO (Option String) := do
  let head ← gitOutput root ["rev-parse","--verify","--quiet","HEAD^{commit}"]
  if head.exitCode == 0 then return some (strip head.stdout)
  if head.exitCode == 1 then
    let branch ← gitOutput root ["symbolic-ref","--quiet","HEAD"]
    if branch.exitCode == 0 && (strip branch.stdout).startsWith "refs/heads/" then
      let ref ← gitOutput root ["show-ref","--verify","--quiet",strip branch.stdout]
      if ref.exitCode == 1 then return none
  throw (IO.userError s!"Cannot resolve the checkout revision. {strip head.stderr}")

def origin (root : Root := ".") : IO String := do
  let url := (((strip (← gitOutput root ["remote","get-url","origin"]).stdout).dropSuffix
    "/").dropSuffix ".git").toString
  for tag in ["git@github.com:", "ssh://git@github.com/", "https://github.com/"] do
    if url.startsWith tag then
      let name := (url.drop tag.length).toString
      if issueRef (name ++ "#1") then return name
  return ""

def isSha (s : String) := (s.length == 40 || s.length == 64) &&
  s.all (fun c => c.isDigit || ('a' ≤ c && c ≤ 'f'))

structure Approval where
  schema_version : String
  decision : String
  plan_revision : String
  domain : String
  deriving FromJson, ToJson, Repr

/-- A published decision occupies the complete JSON payload of its issue comment. -/
def approval (payload : String) : Option Approval := do
  guard (payload.trimAsciiStart.startsWith "{")
  let a ← (Json.parse payload >>= fromJson? (α := Approval)).toOption
  guard (a.schema_version == "speckit.approval.v1" && isSha a.plan_revision &&
    !a.domain.trimAscii.isEmpty && ["accept", "revise", "reject"].contains a.decision)
  return a

def document (root : Root) (sha feature : String) : IO PlanDocument := do
  let path := s!"specs/{feature}/plan.json"
  let plan ← IO.ofExcept (parseText (← git root ["show",s!"{sha}:{path}"]))
  unless feature == plan.feature do throw (IO.userError s!"Feature mismatch in {path}")
  return plan

def atRevision (root : Root) (sha path : String) : IO Bool := do
  return !(← git root ["ls-tree","--name-only",sha,"--",path]).isEmpty

def contract (t : TaskDef) : TaskDef := {t with token_budget := none}

def inherits (plan : PlanDocument) (t : TaskDef) : Bool :=
  (plan.tasks.find? (·.id == t.id)).map contract == some (contract t)

theorem budget_independent (p : PlanDocument) (t : TaskDef) (n : Nat) :
    inherits p {t with token_budget := some n} = inherits p t := rfl

def historyFilter := ["--extended-regexp", "--grep=^Spec-Kit-(Tasks|Reverts):"]

def stateMap (receipts : Receipts) (plan : PlanDocument) : Json :=
  Json.mkObj <| plan.tasks.filterMap fun t =>
    receipts[(plan.feature,t.id)]?.map (t.id, ·)

structure Execution where
  sha : String
  feature : String
  unit : String
  tasks : List String
  run : String
  deriving Repr

def Execution.matches (e : Execution) (feature run : String) (u : UnitDef) : Bool :=
  e.feature == "specs/" ++ feature && e.run == run && e.unit == u.id && e.tasks == u.task_ids

theorem Execution.bound_run {e : Execution} {feature run : String} {u : UnitDef}
    (h : e.matches feature run u = true) : e.run = run ∧ e.unit = u.id ∧ e.tasks = u.task_ids := by
  simp [Execution.matches] at h
  exact ⟨h.1.1.2, h.1.2, h.2⟩

/-- Git decodes the trailer block. Mentions in commit subjects or prose carry no authority. -/
def history (root : Root) (range : String) : IO (List Execution × List String) := do
  let keys := ["Feature", "Unit", "Tasks", "Run", "Step", "Reverts"]
  let fmt := "%x00".intercalate (["%H"] ++
    keys.map (fun k => "%(trailers:key=Spec-Kit-" ++ k ++ ",valueonly)"))
  let log ← git root (["log","--topo-order","-z","--format=" ++ fmt] ++ historyFilter ++ [range])
  let parts := (log.splitOn "\x00").toArray
  let mut reverted := []
  let mut result := #[]
  for i in [:parts.size / 7] do
    let k := i * 7
    let sha := parts[k]!
    if reverted.contains sha then continue
    let old := strip parts[k+6]!
    if isSha old then
      reverted := old :: reverted
      continue
    let step := strip parts[k+5]!
    let feature := strip parts[k+1]!
    let unit := strip parts[k+2]!
    let run := strip parts[k+4]!
    if [step, feature, unit, run, parts[k+3]!.trimAscii.toString].any
        (fun x => x.isEmpty || x.contains '\n' || x.contains '\r') then continue
    unless (step.splitOn ":").getLast? == some "git-commit-execute" do continue
    let ids := (parts[k+3]!.splitOn ",").map strip
    unless ids.all taskId && ids.eraseDups == ids do continue
    result := result.push (Execution.mk sha feature unit ids run)
  return (result.toList, reverted)

def executions (root : Root) (range : String) : IO (List Execution) := do
  return (← history root range).1

def baselinePath := "specs/completions.json"

/-- The one-time snapshot contains only receipts that predate the first structured
    plan. A later contract change or a revert invalidates the corresponding receipt. -/
def baseline (root : Root) (head : String) (plans : List PlanDocument) (reverted : List String) :
    IO Receipts := do
  unless ← atRevision root head baselinePath do return {}
  let raw ← IO.ofExcept (Json.parse (← git root ["show", head ++ ":" ++ baselinePath]))
  let start := field raw "plan_revision"
  unless field raw "schema_version" == "speckit.completions.v1" && isSha start do
    throw (IO.userError s!"Invalid {baselinePath} header")
  let features ← IO.ofExcept ((get raw "features").getObj?)
  let mut records : Receipts := {}
  let mut commits := []
  for p in plans do
    let some values := features.get? p.feature | continue
    let receipts ← IO.ofExcept values.getObj?
    let before ← document root start p.feature
    for (id, value) in receipts.toList do
      let sha ← IO.ofExcept value.getStr?
      let some task := before.tasks.find? (·.id == id)
        | throw (IO.userError s!"Unknown initial task {p.feature}:{id}")
      unless isSha sha && sha != start do throw (IO.userError s!"Invalid initial receipt for {id}")
      commits := sha :: commits
      if inherits p task && !reverted.contains sha then
        records := records.insert (p.feature, id) (Json.mkObj [("status",.str "completed"), ("commit",.str sha)])
  if commits.isEmpty then return {}
  unless (← gitOutput root ["merge-base","--is-ancestor",start,head]).exitCode == 0 &&
      strip (← git root (["merge-base","--independent",start] ++ commits.eraseDups)) == start do
    throw (IO.userError "Initial completion records must precede the plan revision in this history")
  return records

def receipts (root : Root) (head : String) (plans : List PlanDocument) (selected := "") :
    IO (Receipts × List String) := do
  let mut evidence : Receipts := {}
  let mut ambiguous := #[]
  let (deliveries, reverted) ← history root head
  for execution in deliveries do
    let sha := execution.sha
    let ids := execution.tasks
    let path := execution.feature
    unless path.startsWith "specs/" do
      ambiguous := ambiguous.push sha
      continue
    let some plan := plans.find? (fun p => "specs/" ++ p.feature == path) | continue
    if selected != "" && path != selected && plan.issue.isNone then continue
    if ids.all (fun id => evidence.contains (plan.feature,id)) then continue
    unless ← atRevision root sha (path ++ "/plan.json") do continue
    let prior ← document root sha plan.feature
    unless prior.units.any (execution.matches plan.feature execution.run) do
      ambiguous := ambiguous.push sha
      continue
    for t in prior.tasks do
      let key := (plan.feature,t.id)
      if ids.contains t.id && !evidence.contains key && inherits plan t then
        evidence := evidence.insert key (Json.mkObj [("status",.str "completed"),("commit",.str sha)])
  for (key, value) in (← baseline root head plans reverted).toList do
    unless evidence.contains key do evidence := evidence.insert key value
  return (evidence, ambiguous.toList)

def completionStates (path : Root) (plan : PlanDocument) : IO Json := do
  let some root := (← IO.FS.realPath path).parent >>= (·.parent) >>= (·.parent)
    | return Json.mkObj []
  unless ← (root / ".git").pathExists do return Json.mkObj []
  let some head ← checkedHead root | return Json.mkObj []
  return stateMap (← receipts root head [plan]).1 plan

def projection (root : Root) (repo sha : String) (plans : List PlanDocument)
    (atHead := true) : IO Receipts := do
  if repo == "" || (← origin root).toLower != repo.toLower then
    throw (IO.userError s!"Run from the {repo} checkout")
  if atHead && sha != (← rev root) then throw (IO.userError "The plan revision must match HEAD")
  unless (← rev root "--is-shallow-repository") == "false" do
    throw (IO.userError "Full history is required to index completion")
  for p in plans do
    unless (← document root sha p.feature) == p do
      throw (IO.userError s!"specs/{p.feature}/plan.json must match the committed plan")
  let (result, _) ← receipts root sha plans
  if atHead && sha != (← rev root) then throw (IO.userError "HEAD moved while indexing completion")
  return result

def unchanged (root : Root) (old head : String) : IO Bool := do
  if old == head then return true
  unless (← git root ["diff","--name-only",old,head,"--",":(glob)specs/*/plan.json",baselinePath]).isEmpty do
    return false
  return (← git root (["log","-1","--format=%H"] ++ historyFilter ++ [old ++ "..." ++ head])).isEmpty

def lacks (root : Root) (old head : String) : IO Bool := do
  if old == head then return false
  if !isSha old || (← gitOutput root ["cat-file","-e",old ++ "^{commit}"]).exitCode != 0 then
    return true
  if (← gitOutput root ["merge-base","--is-ancestor",old,head]).exitCode == 0 then return false
  return !(← unchanged root old head)

def branchesWith (root : Root) (sha : String) : IO (List String) := do
  if !isSha sha then return []
  let out ← gitOutput root ["for-each-ref","--contains",sha,"--format=%(refname:short)",
    "refs/remotes/origin/"]
  return (out.stdout.splitOn "\n").filter fun n => n != "" && n != "origin/HEAD" && n != "origin"

def fetchHeads (root : Root) : IO (List String × String) := do
  let lines := (← git root ["ls-remote","--symref","origin","HEAD","refs/heads/*"]).splitOn "\n"
  let some defaultBranch := lines.findSome? (fun l => do
    guard (l.startsWith "ref: refs/heads/" && l.endsWith "\tHEAD")
    return "origin/" ++ ((l.drop 16).dropEnd 5).toString)
    | throw (IO.userError "origin names no default branch")
  let held := lines.filterMap fun l => do
    let [_,name] ← some (l.splitOn "\trefs/heads/") | none
    return "origin/" ++ name
  discard <| git root ["fetch","--quiet","--no-tags","origin","+refs/heads/*:refs/remotes/origin/*"]
  return (held, defaultBranch)

end OpenMath.Plan
