import ReviewFixture

/-! Test data for native checkpoints. The test computes its expected unit independently
    of the scheduler so that an error in the scheduler still fails the case. -/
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
  let locator := if feature == .null then issue else unit ++ "/tasks.md"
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
  mark : String
  path : String
  needs : List String
  action : String
  acceptance : String

def item (value : Json) : Except String Item := do
  let [id, mark, path, needs, action, acceptance] := rows value | throw "Expected six task fields"
  return ⟨← id.getStr?, ← mark.getStr?, ← path.getStr?, ← fromJson? needs, ← action.getStr?,
    ← acceptance.getStr?⟩

def document (issue : String) (tasks : List Item) : String := Id.run do
  let mut lines := [s!"# Work unit [#{issue}](https://github.com/dzackgarza/fixture/issues/{issue})",
    "<!-- itree-task-document:v1:start -->"]
  for (t, i) in tasks.zipIdx do
    let prereqs := ", ".intercalate (t.needs.map (fun name => (toJson name).compress))
    lines := lines ++ [s!"### Unit {i + 1}: {t.id}", s!"Paths: {t.path}",
      s!"- [{t.mark}] {t.id} id = \"{t.id}\"", s!"    order = {i}",
      s!"    prerequisites = [{prereqs}]", "    requirements = []",
      "    evidence = {\"pending\":\"service exercise\"}", "    goals = []",
      "    description = " ++ (toJson t.action).compress,
      "    acceptance = " ++ (toJson t.acceptance).compress]
  return "\n".intercalate (lines ++ ["<!-- itree-task-document:v1:end -->", ""])

def milestone (body budget : String) : String := Id.run do
  let mut added := false
  let mut lines := #[]
  for line in body.splitOn "\n" do
    if !added && line.startsWith "### Unit 1:" then
      lines := lines ++ #["## Milestone v1.1: Read the files", "Deliverable: The written files",
        "Inspect: cat first/a.txt", "Acceptance: just _milestone-one"]
      added := true
    lines := lines.push line
    if line.startsWith "Paths: " then lines := lines.push ("Budget: " ++ budget)
  return "\n".intercalate lines.toList

def basic (suffixed := false) (done := false) : String :=
  let first := if suffixed then "T000b" else "T001"
  let second := if suffixed then "T000" else "T002"
  let mark := if done then "x" else " "
  document (if done then "4" else if suffixed then "2" else "1")
    [⟨first, mark, "first/**", [], (if suffixed then "Prepare" else "Write") ++ " first/a.txt",
      "Read the first file"⟩,
     ⟨second, mark, "second.txt", [first], "Write second.txt", "Read both files"⟩]

def sampleFiles : List (String × String) :=
  [("specs/001-fixture/tasks.md", basic), ("specs/002-suffixed/tasks.md", basic true),
   ("specs/003-preparation/tasks.md", document "3" [
    ⟨"T001", " ", "source.c\nFocused preparation: just _prepare-focused", [],
      "Use just test-focused", "Pass within its original 60-second bound"⟩,
    ⟨"T002", " ", "other.c\nFocused preparation: just _prepare-other", [],
      "Prepare the other target", "Read other-prepared"⟩]),
   ("specs/004-returned/tasks.md", basic true true),
   ("specs/009-service/tasks.md", document "8" [
    ⟨"T001", "x", "service/**", [], "Run the service", "A command succeeds"⟩,
    ⟨"T003", " ", "hosts/**", ["T001", "dzackgarza/fixture#12:T003"], "Retire old hosts",
      "Existing callers record commands"⟩,
    ⟨"T004", " ", "controls/**", ["T001"], "Expose controls", "A client connects"⟩]),
   ("specs/010-recording/tasks.md", document "12" [
    ⟨"T003", " ", "recording/**", ["dzackgarza/fixture#8:T001"], "Record live operations",
      "A receipt survives restart"⟩]),
   ("justfile", "set shell := [\"bash\", \"-euo\", \"pipefail\", \"-c\"]\n" ++
    "_prepare-focused:\n    make built\n_prepare-other:\n    touch other-prepared\n" ++
    "_prepare-test:\n    make built\ntest-focused:\n    timeout 60s ./built | tee -a assertions\n"),
   ("Makefile", "built: source.c\n\tcc source.c -o built\n"),
   ("source.c", "#include <stdio.h>\nint main(void) { puts(\"focused assertion ran\"); }\n")]

def issueOf (body : String) : Option String :=
  ((body.splitOn "github.com/").drop 1).findSome? fun url => do
    let owner :: name :: "issues" :: tail :: _ := url.splitOn "/" | none
    let digits := tail.toList.takeWhile Char.isDigit
    guard (!digits.isEmpty && digits.head? != some '0')
    return s!"{owner.toLower}/{name.toLower}#{String.ofList digits}"

structure Checklist where
  issue : Option String
  units : List (List String) := []
  marks : List (String × Bool) := []
  prereqs : List (String × List String) := []

def checklist (body : String) : Except String Checklist := do
  let mut c : Checklist := {issue := issueOf body}
  let mut current := ""
  for line in body.splitOn "\n" do
    if line.startsWith "### Unit " then
      if let _ :: rest@(_ :: _) := line.splitOn ": " then
        let members := ((": ".intercalate rest).splitOn ",").map (·.trimAscii.toString)
        c := {c with units := c.units ++ [members]}
    if ["- [x] ", "- [X] ", "- [ ] "].any (line.startsWith ·) then
      let word := ((line.drop 6).toString.splitOn " ").headD ""
      current := String.ofList (word.toList.filter (· != '*'))
      c := {c with marks := (current, !line.startsWith "- [ ] ") :: c.marks}
    if !current.isEmpty && line.trimAscii.toString.startsWith "prerequisites" then
      if let [_, value] := line.splitOn "=" then
        let needs : List String ← fromJson? (← Json.parse value)
        c := {c with prereqs := (current, needs) :: c.prereqs}
  return c

def ready (all : List (String × Checklist)) (feature : String) : List String := Id.run do
  let some data := all.lookup feature | return []
  for members in data.units do
    if !members.all (fun id => data.marks.lookup id == some false) then continue
    let satisfied := fun ref =>
      match (ref : String).splitOn ":" with
      | [issue, id] =>
        all.any fun (_, other) => other.issue == some issue.toLower &&
          other.marks.lookup id == some true
      | _ => members.contains ref || data.marks.lookup ref == some true
    if members.all (fun id => ((data.prereqs.lookup id).getD []).all satisfied) then return members
  return []

#guard (checklist basic).toOption.map (fun c => ready [("a", c)] "a") == some ["T001"]
#guard (checklist (basic true true)).toOption.map (fun c => ready [("a", c)] "a") == some []

private def providerCase (mark : String) : Except String (List String) := do
  let producer ← checklist (document "1" [⟨"T001", mark, "out", [], "Write", "Read"⟩])
  let consumer ← checklist (document "2" [
    ⟨"T002", " ", "in", ["dzackgarza/fixture#1:T001"], "Use", "Check"⟩])
  return ready [("producer", producer), ("consumer", consumer)] "consumer"

#guard (providerCase " ").toOption == some []
#guard (providerCase "x").toOption == some ["T002"]

def available (feature : String) : IO Json := do
  let mut all := []
  for dir in ← (FilePath.mk "specs").readDir do
    let file := dir.path / "tasks.md"
    if ← file.pathExists then
      all := (dir.path.toString, ← IO.ofExcept (checklist (← IO.FS.readFile file))) :: all
  return toJson (ready all feature)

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
  let paths ← ["spec.md", "plan.md"].mapM fun (name : String) => do
    let path := FilePath.mk feature / name
    if ← path.pathExists then return none
    IO.FS.writeFile path s!"# {path}\n"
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
  let some issue := issueOf (← IO.FS.readFile (FilePath.mk feature / "tasks.md"))
    | throw (IO.userError s!"Expected a GitHub issue in {feature}/tasks.md")
  return issue

def startInvestigation (identity : String) : IO String := do
  let state ← checked ["start", "--workflow", "systemic-investigation", identity]
  IO.ofExcept (state.getObjValAs? String "run_id")

def delivery (slug : String) (native : Bool) (workflow : String) : Json :=
  if (slug.startsWith "dzackgarza/" && native) || slug == "dzackgarza/chat-on-steroids" then
    json% {"kind": "native-main", "remote": "origin", "ref": "refs/heads/main"}
  else json% {"kind": "existing-workflow-delivery", "workflow": $workflow}

#guard get (delivery "dzackgarza/fixture" false "review") "kind" == .str "existing-workflow-delivery"
#guard get (delivery "dzackgarza/chat-on-steroids" false "review") "kind" == .str "native-main"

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

def planFeature (feature : String) (data : Json) : IO Json := do
  let path := FilePath.mk feature / "tasks.md"
  IO.FS.createDir (FilePath.mk feature)
  let tasks ← IO.ofExcept ((rows (get data "rows")).mapM item)
  let body := document "202" tasks
  let budget := text (get data "budget")
  IO.FS.writeFile path (if budget.isEmpty then body else milestone body budget)
  discard <| git ["add", path.toString] true
  discard <| git ["commit", "-qm", s!"Plan {feature}"] true
  discard <| git ["push", "-q", "origin", "main"] true
  return .str path.toString

def startWorkflow (definition : String) (inputs : Json) (expected : UInt32) : IO String := do
  let opts := (entries inputs).flatMap fun (key, value) =>
    ["--input", key ++ "=" ++ (value.getStr?.toOption.getD value.compress)]
  let out ← IO.Process.output {
    cmd := "timeout", args := (["30", "specify", "workflow", "run", definition, "--json"] ++ opts).toArray }
  unless out.exitCode == expected do
    throw (IO.userError s!"Expected status {expected}: {out.stdout}{out.stderr}")
  let state ← IO.ofExcept (Json.parse out.stdout)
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

def work (args : List String) : IO Json := do
  match args with
  | ["authorize"] => authorize (← input)
  | ["specify", feature] => specify feature; return .null
  | ["plan", feature] => planFeature feature (← input)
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
  | ["land", run, feature, task, verdict] =>
    let file := FilePath.mk feature / "tasks.md"
    IO.FS.writeFile file ((← IO.FS.readFile file).replace s!"- [ ] {task}" s!"- [x] {task}")
    discard <| git ["add", file.toString]
    let dir := Product.folder run
    IO.FS.writeFile (dir / "commit-message.txt") s!"Land {task} in {feature}\n"
    IO.FS.writeFile (dir / "commit-paths.txt") ""
    advance (← checked ["next", run]) verdict
  | ["refused", run] =>
    let out ← runCommand ["bind", run]
    unless out.exitCode == 1 && !(← (Product.folder run / "binding.json").pathExists) do
      throw (IO.userError s!"Expected refusal without binding: {out.stdout}")
    return .str out.stderr
  | ["tasks"] => return json% {"tasks": $basic, "results": $(route.map Prod.snd)}
  | ["issue", feature] => return .str (← issueFor feature)
  | _ => throw (IO.userError s!"Unknown task fixture command {args}")

def setup (args : List String) : IO Json := do
  match args with
  | ["project", parent, place, root] => project parent place root
  | ["commission"] => commission (← input)
  | ["document", issue] =>
    let tasks ← IO.ofExcept ((rows (← input)).mapM item)
    return .str (document issue tasks)
  | ["milestone", budget] => return .str (milestone (← (← IO.getStdin).readToEnd) budget)
  | ["ready", feature] => available feature
  | "work" :: rest => work rest
  | rest => handle rest
end Fixture
