import ReviewFixture
import PlanCheckout

open Lean System OpenMath OpenMath.Wire
namespace Fixture

def commission (data : Json) : IO Json := do
  let issue := text (get data "issue")
  let workflow := text (get data "workflow")
  let investigation := text (get data "investigation_run")
  let review := if investigation == "deadbeef" then "beefdead" else "deadbeef"
  let feature := get data "feature"
  let slug := (issue.splitOn "#").headD ""
  let unit := feature.getStr?.toOption.getD issue
  let locator := if feature == .null then issue else unit ++ "/plan.json"
  let owner := json% {"kind": "workflow", "locator": $locator}
  let evidence := json% [$(unit ++ " fixture causal evidence")]
  let conclusion := json% {"kind": "narrative", "conclusion": $(s!"Commission {workflow} for {issue}"),
    "premise": $(s!"The {workflow} repair for {issue} is owned by its declared workflow")}
  let order := json% {
    "issue": $issue, "assignment": {"issue": $issue, "feature": $feature, "tasks": $(get data "tasks")},
    "admission": {"kind": "accepted-independent-assessment", "investigation_run": $investigation,
      "review_run": $review, "review_workflow": "review", "review_status": "completed",
      "request_sha256": $("".pushn '0' 64), "conclusion": $conclusion, "owner": $owner,
      "evidence": $evidence},
    "conclusion": $conclusion, "owner": $owner, "evidence": $evidence, "repository": $slug,
    "checkout": $(get data "checkout"), "repair_workflow": $workflow,
    "route": $(get data "route"), "delivery": $(get data "delivery"),
    "original_operation": {"operation": ["speckit-flow", "assign", $slug],
      "expected_evidence": [$(issue ++ " assignment")]},
    "red_regression": null, "enforcement": "pending"}
  let digest ← Investigation.stamp order
  return json% {"commission": $order, "sha256": $digest}

structure Item where
  id : String
  paths : List String
  needs : List Plan.Prereq
  action : String
  acceptance : String
  prepare : Option String := none

def item (value : Json) : Except String Item := do
  let [id, path, needs, action, acceptance] := rows value | throw "Expected five task fields"
  let paths ← match path with
    | .str s => pure [s]
    | _ => fromJson? path
  return ⟨← id.getStr?, paths, ← fromJson? needs, ← action.getStr?, ← acceptance.getStr?, none⟩

def document (feature issue : String) (tasks : List Item) (budget : Stage.Hours := ⟨2, 0⟩) :
    Plan.PlanDocument :=
  { schema_version := "speckit.plan.v1", feature := (FilePath.mk feature).fileName.getD feature,
    title := "Read the files", workflow := "owner-sdd", issue := some s!"dzackgarza/fixture#{issue}",
    requirements := [⟨"FR1", "Write the files", "Read the files"⟩],
    milestones := [⟨"v1.1", "Read the files", "The written files", "cat first/a.txt", "just _milestone-one", ⟨48, 0⟩⟩],
    units := tasks.zipIdx.map fun (t, i) =>
      { id := toString (i+1), milestone_id := "v1.1", task_ids := [t.id], paths := t.paths,
        budget_hours := budget, focused_preparation := t.prepare },
    tasks := tasks.map fun t =>
      { id := t.id, description := t.action, prerequisites := t.needs, requirements := ["FR1"],
        acceptance := t.acceptance, expected_evidence := "Service exercise" } }

def basic (feature := "001-fixture") (issue := "1") : Plan.PlanDocument :=
  let suffixed := feature != "001-fixture"
  let first := if suffixed then "T000b" else "T001"
  let second := if suffixed then "T000" else "T002"
  document feature issue
    [⟨first, ["first/**"], [], (if suffixed then "Prepare" else "Write") ++ " first/a.txt",
      "Read the first file", none⟩,
     ⟨second, ["second.txt"], [.localTask first], "Write second.txt", "Read both files", none⟩]

def independent (plan : Plan.PlanDocument) : Plan.PlanDocument :=
  let units := plan.units.zipIdx.map fun (unit,i) => {unit with milestone_id := s!"v1.{i+1}"}
  let milestones := units.map fun unit =>
    let members := ", ".intercalate unit.task_ids
    let inspect := "git show --stat HEAD"
    Plan.Milestone.mk unit.milestone_id ("Deliver " ++ members) ("Files for " ++ members) inspect
      "git diff --check HEAD^ HEAD" ⟨48, 0⟩
  { plan with units, milestones }

def plans : List Plan.PlanDocument :=
  [independent (basic "001-fixture"), basic "002-suffixed" "2",
   document "003-preparation" "3" [
    ⟨"T001", ["source.c"], [], "Use just test-focused", "Pass within its original 60-second bound",
      some "just _prepare-focused"⟩,
    ⟨"T002", ["other.c"], [], "Prepare the other target", "Read other-prepared", some "just _prepare-other"⟩],
   basic "004-returned" "4",
   document "009-service" "8" [
    ⟨"T001", ["service/**"], [], "Run the service", "A command succeeds", none⟩,
    ⟨"T003", ["hosts/**"], [.localTask "T001", .crossRepo ⟨"dzackgarza/fixture#12", "T003"⟩],
      "Retire old hosts", "Existing callers record commands", none⟩,
    ⟨"T004", ["controls/**"], [.localTask "T001"], "Expose controls", "A client connects", none⟩],
   document "010-recording" "12" [
    ⟨"T003", ["recording/**"], [.crossRepo ⟨"dzackgarza/fixture#8", "T001"⟩], "Record live operations",
      "A receipt survives restart", none⟩]]

def sampleFiles : List (String × String) :=
  (plans.map fun p => (s!"specs/{p.feature}/plan.json", (toJson p).compress ++ "\n")) ++ [
   ("justfile", "set shell := [\"bash\", \"-euo\", \"pipefail\", \"-c\"]\n" ++
    "_prepare-focused:\n    make built\n_prepare-other:\n    touch other-prepared\n" ++
    "_prepare-test:\n    make built\ntest-focused:\n    timeout 60s ./built | tee -a assertions\n"),
   ("Makefile", "built: source.c\n\tcc source.c -o built\n"),
   ("source.c", "#include <stdio.h>\nint main(void) { puts(\"focused assertion ran\"); }\n")]

def available (feature : String) : IO Json := do
  let snapshot ← Plan.nextWork feature
  let some info := (rows (get snapshot "features")).head? | return .arr #[]
  let some unit := (rows (get info "ready")).head? | return .arr #[]
  let plan ← Plan.loadFile (FilePath.mk feature / "plan.json")
  let some entry := plan.units.find? (·.id == text unit) | throw (IO.userError "Missing unit")
  let commits := get info "task_commits"
  return toJson (entry.task_ids.filter fun id => (commits.getObjVal? id).isOk == false)

def delivered (feature unit task : String) : String :=
  s!"Deliver {task}\n\nSpec-Kit-Feature: specs/{feature}\nSpec-Kit-Unit: {unit}\n" ++
    s!"Spec-Kit-Tasks: {task}\nSpec-Kit-Run: fixture\nSpec-Kit-Step: git-commit-execute"

def project (parent place root : FilePath) : IO Json := do
  let work := parent / "work"
  let hosted := parent / "hosted.git"
  let init := fun args => IO.Process.run {cmd := "git", args}
  discard <| init #["init", "-q", "-b", "main", work.toString]
  discard <| init #["init", "-q", "--bare", "-b", "main", hosted.toString]
  let transport := parent / "transport"
  script transport ("case \"$*\" in\n*git-receive-pack*) exec " ++
    Stage.shell ["git-receive-pack", hosted.toString] ++ ";;\n*) exec " ++
    Stage.shell ["git-upload-pack", hosted.toString] ++ ";;\nesac")
  let register ← establish place
  IO.FS.writeFile (place / "attendant") ""
  definitions place (root / "spec-kit/workflows")
  let path := (← IO.getEnv "PATH").getD ""
  let settings := register.mergeObj (json% {
    "GIT_SSH_COMMAND": $(transport.toString), "SPECIFY_INIT_DIR": $(work.toString),
    "PATH": $(s!"{place}/bin:{root}/scripts:{path}"),
    "GIT_AUTHOR_NAME": "fixture", "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
    "GIT_COMMITTER_NAME": "fixture", "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
    "AI_REVIEW_CI_TIMING_ARCHIVE": $((parent / "archive").toString)})
  let cleared := ["GIT_CONFIG_COUNT", "GIT_INDEX_FILE", "SPECKIT_TRIVIAL", "SPECKIT_GIT_RUN",
    "SPECKIT_GIT_STEP", "SPECKIT_COMMIT_MESSAGE_FILE"]
  let env := (cleared.map (·, none)) ++ (entries settings).map (fun (k, v) => (k, some (text v)))
  let git := fun args => do
    discard <| IO.Process.run {cmd := "git", args, cwd := some work, env := env.toArray}
  IO.FS.createDirAll (work / ".specify")
  write (work / ".specify/integration.json") (json% {
    "version": "1.4.4", "integration_state_schema": 1, "installed_integrations": ["claude"],
    "integration_settings": {"claude": {"script": "sh", "invoke_separator": "-"}},
    "integration": "claude", "default_integration": "claude"})
  git #["config", "core.hooksPath", ".git/hooks"]
  git #["remote", "add", "origin", "git@github.com:dzackgarza/fixture.git"]
  IO.FS.writeFile (work / ".git/info/exclude") ".specify/\n"
  for (name, body) in sampleFiles do
    let target := work / name
    IO.FS.createDirAll (target.parent.getD work)
    IO.FS.writeFile target body
  git #["add", "specs", "justfile", "Makefile", "source.c"]
  git #["commit", "-q", "-m", "Plan the fixture feature"]
  for (name, unit, task) in [("004-returned", "1", "T000b"),
      ("009-service", "1", "T001")] do
    git #["commit", "-q", "--allow-empty", "-m", delivered name unit task]
  git #["push", "-q", "origin", "main"]
  let stage := Stage.shell [(root / "spec-kit/workflows/formal/.lake/build/bin/flow").toString, "stage"]
  script (work / ".git/hooks/pre-commit") ("exec " ++ stage ++ " guard-commit")
  script (work / ".git/hooks/pre-push") ("refs=$(mktemp) || exit 1\n" ++
    "trap 'rm -f \"$refs\"' EXIT\ncat > \"$refs\" || exit 1\n" ++ stage ++ " guard-push \"$2\" \"$refs\"")
  git #["config", "speckit.nativeGit", "true"]
  return json% {"set": $settings, "unset": $cleared}

def route : List (String × String) := [
  ("intake_result", "analyze"), ("authorization_result", "implement"),
  ("product_ideation_result", "framed"), ("interaction_design_result", "proposed"),
  ("product_design_review_result", "accepted"), ("revise_spec_result", "retained"),
  ("specification_review_result", "aligned"), ("analyze_result", "consistent")]

def executionInputs (unit : String) : Json :=
  Json.mkObj (("work_unit", .str unit) :: route.map (fun (key, v) => (key, .str v)))

def git (args : List String) (trivial := false) : IO String := do
  let env := if trivial then #[("SPECKIT_TRIVIAL", some "1")] else #[]
  return (← IO.Process.run {cmd := "git", args := args.toArray, env}).trimAscii.toString

def specify (feature : String) : IO Unit := do
  let plan ← Plan.loadFile (FilePath.mk feature / "plan.json")
  let spec := Feature.specOf plan
  let spec := if plan.feature == "009-service" then { spec with scenarios := [serviceScenario] } else spec
  let designRecord := json% {"schema_version":"speckit.design.v1","feature":$(plan.feature),
    "decisions":[{"issue":"Output","choice":"File","evidence":"Read it"}],"milestones":$(plan.milestones)}
  let paths ← [("spec.json", toJson spec), ("design.json", designRecord)].mapM fun (name, body) => do
    let path := FilePath.mk feature / name
    if ← path.pathExists then return none
    write path body
    return some path.toString
  let added := paths.filterMap id
  if added.isEmpty then return
  discard <| git ("add" :: added)
  discard <| git (["commit", "-q", "--no-verify", "-m", "Specify the feature", "--"] ++ added)
  discard <| git ["push", "-q", "--no-verify", "origin", "main"]

def runCommand (args : List String) : IO IO.Process.Output := do
  observe args
  if let "advance" :: run :: more := args then
    let verdict := more.getLast?.getD ""
    if ["accepted", "aligned", "aligned_replan", "approve", "consistent"].contains verdict then
      let some place ← IO.getEnv "CLERK_FIXTURE" | throw (IO.userError "Missing fixture register")
      prepare place run "aligned" (if verdict == "accepted" then some design else none)
      discard <| IO.Process.run {cmd := (← IO.appPath).toString, args := #["speckit", "review", run]}
  IO.Process.output {cmd := "speckit-flow", args := args.toArray}

def checked (args : List String) : IO Json := do
  let out ← runCommand args
  unless out.exitCode == 0 do throw (IO.userError (out.stdout ++ out.stderr))
  IO.ofExcept (Json.parse out.stdout)

def running (state : Json) : IO Json := do
  unless ((text (get (get state "gate") "step_id")).splitOn ":").contains "execute" do
    throw (IO.userError s!"Expected the execution gate: {state.compress}")
  return state

def advance (state : Json) (result : String) : IO Json :=
  checked ["advance", text (get state "run_id"), text (get state "occurrence_id"), result]

def issueFor (feature : String) : IO String := do
  let plan ← Plan.loadFile (FilePath.mk feature / "plan.json")
  let some issue := plan.issue | throw (IO.userError s!"Missing issue for {feature}")
  return issue

def startInvestigation (identity : String) : IO String := do
  let state ← checked ["start", "--workflow", "systemic-investigation", identity]
  IO.ofExcept (state.getObjValAs? String "run_id")

def delivery (slug : String) (native : Bool) (workflow : String) : Json :=
  if (slug.startsWith "dzackgarza/" && native) || slug == "dzackgarza/chat-on-steroids" then
    json% {"kind": "native-main", "remote": "origin", "ref": "refs/heads/main"}
  else json% {"kind": "existing-workflow-delivery", "workflow": $workflow}

theorem nativeDelivery (slug workflow : String) (native : Bool)
    (ok : (slug.startsWith "dzackgarza/" && native || slug == "dzackgarza/chat-on-steroids") = true) :
    delivery slug native workflow =
      (json% {"kind": "native-main", "remote": "origin", "ref": "refs/heads/main"}) := by
  simp only [delivery, ok, ↓reduceIte]

def authorize (request : Json) : IO Json := do
  let feature := get request "feature"
  let issue ← if let some issue := (get request "issue").getStr?.toOption then pure issue
    else issueFor (text feature)
  let tasks ← if get request "tasks" == .null then available (text feature)
    else pure (get request "tasks")
  if truthy feature then specify (text feature)
  let workflow := (get request "workflow").getStr?.toOption.getD "owner-sdd"
  let identity := (get request "investigation_identity").getStr?.toOption.getD issue
  let cache := get request "investigations"
  let investigation ← match (get cache identity).getStr? with
    | .ok run => pure run
    | .error _ => startInvestigation identity
  let start := json% {"kind": "start", "workflow": $workflow, "work_unit": $issue,
    "feature": $feature, "tasks": $tasks}
  let action := if get request "route" == .null then start else get request "route"
  let slug := Stage.remoteSlug (← git ["remote", "get-url", "origin"])
  let native := (← git ["config", "--get", "--bool", "speckit.nativeGit"]) == "true"
  let checkout := (← IO.FS.realPath ".").toString
  let sealed ← commission (json% {"investigation_run": $investigation, "issue": $issue,
    "workflow": $workflow, "feature": $feature, "tasks": $tasks, "checkout": $checkout,
    "route": $action, "delivery": $(delivery slug native workflow)})
  let dir := Product.folder investigation
  IO.FS.writeFile (dir / "commission.json") (sealed.compress ++ "\n")
  if ← (dir / "invalidation.json").pathExists then IO.FS.removeFile (dir / "invalidation.json")
  return json% {"identity": $identity, "id": $investigation, "sealed": $sealed}

def proposed (feature issue : String) (data : Json) : IO Json := do
  let tasks ← IO.ofExcept ((rows (get data "rows")).mapM item)
  let budget ← IO.ofExcept (fromJson? (α := Option Stage.Hours) (get data "budget"))
  let plan := document feature issue tasks (budget.getD ⟨2, 0⟩)
  return toJson (if budget.isSome then plan else independent plan)

def planFeature (feature : String) (data : Json) : IO Json := do
  let path := FilePath.mk feature / "plan.json"
  IO.FS.createDir (FilePath.mk feature)
  write path (← proposed feature "202" data)
  discard <| git ["add", path.toString] true
  discard <| git ["commit", "-qm", s!"Plan {feature}"] true
  discard <| git ["push", "-q", "origin", "main"] true
  return .str path.toString

def startWorkflow (definition : String) (inputs : Json) (expected : UInt32) : IO String := do
  let supplied := (entries inputs).map fun (key,value) => (key,value.getStr?.toOption.getD value.compress)
  let state ← Native.start definition (← Native.document definition) supplied
  let code : UInt32 := if ["failed","aborted"].contains (text (get state "status")) then 1 else 0
  unless code == expected do
    let path := Product.folder (text (get state "run_id")) / "state.json"
    let recorded ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
    let step := get (get recorded "step_results") (text (get state "current_step_id"))
    let reason := text (get (get step "output") "stderr")
    throw (IO.userError s!"Expected status {expected}: {state.compress}\n{reason}")
  IO.ofExcept (state.getObjValAs? String "run_id")

def native (definition feature : String) (data : Json) : IO Json := do
  let options := get data "overrides"
  let assigned := text (get options "task_ids")
  let tasks := if assigned.isEmpty then Json.null else toJson (assigned.splitOn ",")
  let info ← authorize (data.mergeObj (json% {"feature": $feature, "tasks": $tasks}))
  let run ← startWorkflow definition ((executionInputs feature).mergeObj options) 0
  return info.setObjVal! "run" (.str run)

def bindIssue (definition issue : String) (data : Json) : IO Json := do
  let info ← authorize (data.setObjVal! "issue" (.str issue))
  let run ← startWorkflow definition (executionInputs issue) 1
  let args := ["bind", run, "--feature", text (get data "feature")]
  let out ← runCommand args
  discard <| running (← checked ["resume", run])
  return info.mergeObj (json% {"run": $run, "args": $args, "code": $(out.exitCode.toNat),
    "stdout": $(out.stdout), "stderr": $(out.stderr)})

def execute (identity : String) (results : List String) (data : Json) : IO Json := do
  let assignment := if identity.startsWith "specs/" then json% {"feature": $identity}
    else json% {"issue": "dzackgarza/fixture#1", "investigation_identity": $identity, "tasks": []}
  let info ← authorize (data.mergeObj assignment)
  let initial ← checked ["start", identity]
  let state ← running (← results.foldlM advance initial)
  return info.setObjVal! "state" state

def land (run feature task verdict : String) : IO Json := do
  let some binding ← Stage.boundRecord run | throw (IO.userError "Bind the fixture unit before landing")
  unless get binding "feature" == .str feature && (Reap.names (get binding "tasks")).contains task do
    throw (IO.userError s!"The bound unit does not include {feature}:{task}")
  let patterns := Reap.names (get binding "paths")
  let mut paths ← Stage.changedMatching ["--cached"] patterns
  if paths.isEmpty then
    let some pattern := patterns.head? | throw (IO.userError "Missing fixture path")
    let name := if pattern.endsWith "/**" then (pattern.dropSuffix "**").toString ++ task ++ ".json" else pattern
    if (name.splitOn "/").any (fun part => ["",".","..",".git"].contains part) then
      throw (IO.userError s!"Invalid fixture path {name}")
    let path := FilePath.mk name
    let mut dir : FilePath := "."
    for part in name.splitOn "/" do
      dir := dir / part
      Feature.regular dir
    IO.FS.createDirAll (path.parent.getD ".")
    if ← path.pathExists then
      let handle ← IO.FS.Handle.mk path .append
      handle.putStr "\n"
      handle.flush
    else write path (json% {"task":$task,"run":$run})
    paths := [name]
  if Reap.has binding "returned" then paths := Stage.bindingPlan binding :: paths
  Stage.stageUnit run s!"Land {task} in {feature}" paths
  advance (← checked ["next", run]) verdict

def work (args : List String) : IO Json := do
  match args with
  | ["authorize"] => authorize (← input)
  | ["specify", feature] => specify feature; return .null
  | ["plan", feature] => planFeature feature (← input)
  | ["candidate", feature] =>
    let plan ← input
    let path := FilePath.mk feature / "design.json"
    let design ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
    write path (design.setObjVal! "milestones" (get plan "milestones"))
    write (FilePath.mk feature / "plan.json") plan
    return .null
  | ["ordered", later, earlier] =>
    let a ← startInvestigation later
    let b ← startInvestigation earlier
    return Json.mkObj [(later, .str (max a b)), (earlier, .str (min a b))]
  | ["owners", hosted] =>
    let found ← git ["--git-dir", hosted, "show", "-s", "--format=%b", "refs/heads/unit-owners"]
    let data ← IO.ofExcept (Json.parse found)
    return toJson ((rows data).filter fun row =>
      !(text (get row "identity")).startsWith "investigation of ")
  | "execute" :: identity :: results => execute identity results (← input)
  | ["native", definition, feature] => native definition feature (← input)
  | ["issue-run", definition, issue] => bindIssue definition issue (← input)
  | "reach" :: run :: results =>
    let mut state := Json.null
    for verdict in results do state ← advance (← checked ["next", run]) verdict
    running state
  | ["land", run, feature, task, verdict] => land run feature task verdict
  | ["refused", run] =>
    let out ← runCommand ["bind", run]
    unless out.exitCode == 1 && !(← (Product.folder run / "binding.json").pathExists) do
      throw (IO.userError s!"Expected refusal without binding: {out.stdout}")
    return .str out.stderr
  | ["tasks"] => return json% {"tasks": $(toJson (basic "001-fixture")), "results": $(route.map Prod.snd)}
  | ["issue", feature] => return .str (← issueFor feature)
  | _ => throw (IO.userError s!"Unknown task fixture command {args}")

def setup (args : List String) : IO Json := do
  match args with
  | ["project", parent, place, root] => project parent place root
  | ["commission"] => commission (← input)
  | ["document", feature, issue] => proposed feature issue (← input)
  | ["plan"] =>
    let plan := basic "001-fixture" "1"
    return toJson { plan with
      title := Planning.Cases.body
      requirements := [⟨"FR1", "Read saved papers", "open a paper"⟩] }
  | ["ready", feature] => available feature
  | "work" :: rest => work rest
  | rest => handle rest
end Fixture
