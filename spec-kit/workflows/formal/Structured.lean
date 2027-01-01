import Cut
import PlanRefresh
import Feature

open Lean OpenMath.Wire OpenMath.Plan

namespace OpenMath.Structured

def usage := "Usage: speckit [--db sqlite:///PATH|postgresql://…] COMMAND

  feature [--short-name NAME] [--number N|--timestamp] [--allow-existing] [--dry-run] TITLE
  prerequisites [--feature NAME] [--require-spec] [--require-review] [--require-tasks] [--include-tasks] [--paths-only] [--template NAME]
  template spec-template|plan-template|tasks-template|review-template|constitution-template
  constitution
  setup-plan [--feature NAME]
  setup-tasks [--feature NAME]
  validate PLAN
  next [specs/FEATURE]
  cut PROPOSAL.json [--limit N] [--write]
  open-units [--root DIRECTORY] [--sha COMMIT]
  load PLAN|- --repo OWNER/REPO --sha HEAD
  ready [--repo OWNER/REPO] [--feature NAME] [--holder NAME]
  bind REPO FEATURE UNIT --holder NAME [--ttl SECONDS] [--binding JSON]
  release RUN
  complete RUN --sha COMMIT [--evidence JSON]
  register-sync
  verdict RUN --subject-sha COMMIT --model MODEL --outcome accepted|rejected|needs_changes
    [--report-ref REF] [--signed-by NAME] [--native-repo REPO --reviewed-commits LIST]
  status [--repo OWNER/REPO] [--feature NAME]
  task-states REPO FEATURE
  render tasks PLAN [--repo OWNER/REPO]
  render graph PLAN [--format dot|mermaid] [--repo OWNER/REPO]
  render workstreams [--repo OWNER/REPO]"

structure Args where
  command : String
  args : List String
  opts : List (String × String)

def Args.opt (a : Args) (name : String) (fallback := "") := (a.opts.lookup name).getD fallback
def Args.arg (a : Args) (i : Nat) := a.args[i]?.getD ""

def parseArgs (raw : List String) : Except String Args := do
  let mut args := #[]
  let mut opts := []
  let mut pending : Option String := none
  for part in raw do
    if let some key := pending then
      opts := (key,part) :: opts
      pending := none
    else if part.startsWith "--" then
      let key := ((part.drop 2).toString.splitOn "=").headD ""
      if part.contains '=' then opts := (key,(part.drop (key.length+3)).toString) :: opts
      else if ["require-spec","require-review","require-tasks","include-tasks","paths-only","json","dry-run",
          "allow-existing","timestamp","write"].contains key then opts := (key,"true") :: opts
      else pending := some key
    else args := args.push part
  if let some k := pending then throw s!"Missing value for --{k}"
  let cmd :: rest := args.toList | throw usage
  let a : Args := ⟨cmd,rest,opts⟩
  let (n,required,optional) ← match cmd with
    | "feature" => pure (rest.length,[],["short-name","number","timestamp","allow-existing","dry-run","json"])
    | "constitution" => pure (0,[],["json"])
    | "template" => pure (1,[],["json"])
    | "setup-plan" | "setup-tasks" => pure (0,[],["json","feature"])
    | "prerequisites" => pure (0,[],["json","feature","require-spec","require-review","require-tasks",
        "include-tasks","paths-only","template"])
    | "validate" | "release" => pure (1,[],[])
    | "cut" => pure (1,[],["limit","write"])
    | "open-units" => pure (0,[],["root","sha"])
    | "next" => pure (min 1 rest.length,[],[])
    | "load" => pure (1,["repo","sha"],[])
    | "ready" => pure (0,[],["repo","feature","holder"])
    | "status" => pure (0,[],["repo","feature"])
    | "task-states" => pure (2,[],[])
    | "bind" => pure (3,["holder"],["ttl","binding"])
    | "complete" => pure (1,["sha"],["evidence"])
    | "register-sync" => pure (0,[],[])
    | "verdict" => pure (1,["subject-sha","model","outcome"],
        ["report-ref","signed-by","native-repo","reviewed-commits"])
    | "render" =>
      match a.arg 0 with
      | "tasks" => pure (2,[],["repo"])
      | "graph" => pure (2,[],["repo","format"])
      | "workstreams" => pure (1,[],["repo"])
      | _ => throw usage
    | _ => throw usage
  if rest.length != n then throw usage
  for key in required do
    if a.opt key == "" then throw s!"Missing --{key}"
  for (key,_) in opts do
    unless ("db" :: required ++ optional).contains key do throw s!"Unknown option --{key}"
    if (opts.filter (·.1 == key)).length > 1 then throw s!"Duplicate option --{key}"
  if !["dot","mermaid"].contains (a.opt "format" "dot") then throw "Choose dot or mermaid"
  return a

def backend (args : Args) : IO (Option Backend) := do
  let url := args.opt "db" ((← IO.getEnv "SPECKIT_DB").getD "")
  if url.startsWith "sqlite:///" then
    let path := (url.dropPrefix "sqlite:///").toString
    if path == "" || path.startsWith "-" then throw (IO.userError "Invalid SQLite path")
    return some (.sqlite path)
  if url.startsWith "postgresql://" || url.startsWith "postgres://" || url.contains "dbname=" then
    return some (.postgres url)
  if url != "" then throw (IO.userError "Unsupported --db URL")
  let uid := strip (← IO.Process.run {cmd := "id", args := #["-u"]})
  for dir in [(← IO.getEnv "XDG_RUNTIME_DIR").getD "", "/run/user/" ++ uid] do
    if dir != "" && (← (System.FilePath.mk dir / "memory-db/.s.PGSQL.5432").pathExists) then
      return some (.postgres s!"host={dir}/memory-db dbname=memory")
  return none

def tunnel (act : Backend → IO α) : IO α := do
  let dir ← IO.FS.createTempDir
  try
    let spec := s!"{dir}/.s.PGSQL.5432:/run/user/1000/memory-db/.s.PGSQL.5432"
    let proc ← IO.Process.spawn {
      cmd := "ssh", stdin := .piped, stdout := .piped
      args := #["-S","none","-o","ExitOnForwardFailure=no","-o","BatchMode=yes","-L",spec,
        "rack","echo ready && cat >/dev/null"] }
    let (input, child) ← proc.takeStdin
    try
      unless strip (← child.stdout.getLine) == "ready" do
        throw (IO.userError "Could not open the workflow database on rack")
      let result ← act (.postgres s!"host={dir} dbname=memory")
      input.flush
      return result
    finally
      discard <| child.wait
  finally IO.FS.removeDirAll dir

def emit (j : Json) : IO UInt32 := do
  IO.println j.compress
  return 0

def validateFile (a : Args) : IO UInt32 := do
  let path : Root := a.arg 0
  let p ← loadFile path
  if path.fileName == some "plan.json" then
    let dir := path.parent.getD "."
    if dir.parent.bind (·.fileName) == some "specs" && dir.fileName != some p.feature then
      throw (IO.userError s!"Feature mismatch in {path}")
    Feature.checkBundle dir p.feature "worktree" (some p)
  let states ← completionStates path p
  let done := (entries states).map Prod.fst
  let gaps := p.units.flatMap fun u => p.search.gaps u.paths u.task_ids done
  unless gaps.isEmpty do throw (IO.userError (searchRefusal p.feature gaps))
  let mut result := "not checked: this host cannot open the workflow store"
  if let some b ← backend a then
    let parent := (← IO.FS.realPath path).parent.getD "."
    let name ← origin parent
    let repo := if name != "" then name else ((p.issue.getD "").splitOn "#").headD ""
    let root ← if name != "" then rev parent "--show-toplevel" else pure "."
    let found ← (withDb b fun db => db.checkCycles root ⟨repo,"",p⟩ done false).toBaseIO
    match found with
    | .ok (some reason) => throw (IO.userError reason)
    | .ok none => result := "none"
    | .error e =>
      if e.toString.contains "Workflow database command failed" then result := s!"not checked: {e}"
      else throw e
  emit <| Json.mkObj [("valid",.bool true),("feature",.str p.feature),("issue",toJson p.issue),
    ("milestones",toJson p.milestones.length),("units",toJson p.units.length),
    ("tasks",toJson p.tasks.length),("milestone_cycles",.str result)]

def render (a : Args) (p : PlanDocument) (states : Json) : IO UInt32 := do
  if a.arg 0 == "tasks" then IO.print (renderMarkdown p states)
  else if a.opt "format" == "mermaid" then IO.print (renderMermaid p states)
  else IO.print (renderDot p states)
  return 0

def stored (a : Args) (repo feature : String) (inCheckout : Bool) (db : Db) : IO Json := do
  let cmd := a.command
  let root : Root := "."
  if ["ready","status","bind","complete","load","render"].contains cmd then
    db.transaction db.expire
  if cmd == "load" then
    let raw ← if a.arg 0 == "-" then (← IO.getStdin).readToEnd else IO.FS.readFile (a.arg 0)
    let p ← IO.ofExcept (parseText raw)
    if inCheckout then db.refresh root repo p.feature false true
    db.loadPlan root ⟨repo,a.opt "sha",p⟩
    return (Json.mkObj [("loaded",.bool true),("repo",.str repo),
      ("feature",.str p.feature),("sha",.str (a.opt "sha"))])
  if inCheckout && ["bind","status","ready","task-states","render"].contains cmd then
    db.refresh root repo feature (["ready","status","task-states"].contains cmd)
  if cmd == "render" && a.arg 0 != "workstreams" then
    let p ← loadFile (a.arg 1)
    return ← db.taskStates repo p.feature
  if db.register.isSome && ["status","ready","bind","register-sync"].contains cmd then
    let synced ← db.transaction db.syncRegister
    if cmd == "register-sync" then return synced
  let answer : Json ← db.transaction do
    match cmd with
    | "ready" =>
      let w ← db.index repo
      let holder := a.opts.lookup "holder"
      let plans := w.plans.filter (fun s => feature == "" || s.plan.feature == feature)
      pure <| toJson (plans.flatMap fun s =>
        (s.plan.units.filter (w.eligible s · holder false)).map (offered s))
    | "status" | "render" => db.status (← db.index repo) feature
    | "bind" =>
      let some ttl := (a.opt "ttl" "3600").toInt? | throw (IO.userError "Expected an integer TTL")
      db.bindUnit root repo feature (a.arg 2) (a.opt "holder") ttl
        (← IO.ofExcept (Json.parse (a.opt "binding" "null")))
    | "complete" =>
      db.complete root (a.arg 0) (a.opt "sha")
        (← IO.ofExcept (Json.parse (a.opt "evidence" "{}")))
    | "release" => db.release (a.arg 0)
    | "task-states" => db.taskStates repo feature
    | "verdict" =>
      db.record (a.arg 0) (a.opt "subject-sha") (a.opt "model") (a.opt "outcome")
        (a.opt "report-ref") (a.opt "signed-by") (a.opt "native-repo") (a.opt "reviewed-commits")
    | _ => throw (IO.userError "No review register configured")
  return answer

/-- Both native workflow actions and the command line reach this store boundary. -/
def request (a : Args) : IO Json := do
  let positional := ["bind","task-states"].contains a.command
  let here ← origin
  let fallback := if ["ready","status"].contains a.command then here else ""
  let repo := if positional then a.arg 0 else a.opt "repo" fallback
  let feature := if positional then a.arg 1 else a.opt "feature"
  let use := fun b => withDb b (stored a repo feature (repo != "" && repo == here))
  if let some b ← backend a then return ← use b
  tunnel use

def run (args : List String) : IO UInt32 := do
  try
    if args.contains "--help" || args.contains "-h" then
      IO.println usage
      return 0
    let a ← IO.ofExcept (parseArgs args)
    if a.command == "constitution" then return ← emit (toJson (← Feature.constitution (← Feature.project)))
    if a.command == "template" then
      return ← emit (← IO.ofExcept (Feature.template (a.arg 0) "" "" []))
    if a.command == "feature" then return ← emit (← Feature.create (← Feature.project)
      (" ".intercalate a.args) (fun k => a.opt k))
    if ["prerequisites","setup-plan","setup-tasks"].contains a.command then
      return ← emit (← Feature.inspect a.command (fun k => a.opt k))
    if a.command == "validate" then return ← validateFile a
    if a.command == "cut" then
      let limit := (a.opt "limit").toNat?
      if a.opt "limit" != "" && limit.getD 0 == 0 then throw (IO.userError "Use a positive limit")
      return ← emit (← Cut.plan (a.arg 0) limit (a.opt "write" != ""))
    if a.command == "open-units" then
      return ← emit (toJson (← OpenUnits.catalog (a.opt "root" ".") (a.opt "sha" "HEAD")))
    if a.command == "next" then return ← emit (← nextWork (a.arg 0))
    if a.command == "render" then
      if a.arg 0 == "workstreams" then
        IO.print (renderWorkstreams (rows (← request a)))
        return 0
      let p ← loadFile (a.arg 1)
      let states ← if a.opt "repo" == "" then completionStates (a.arg 1) p else request a
      return ← render a p states
    emit (← request a)
  catch e =>
    IO.eprintln s!"speckit: {e}"
    return 1

end OpenMath.Structured
