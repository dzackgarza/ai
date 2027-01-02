import Program
import ProductCases
import PlanningCases

/-! Fixture-only commands. None are selectable on the production flow executable. -/
open Lean System OpenMath OpenMath.Wire
namespace Fixture

def read (path : FilePath) : IO Json := do IO.ofExcept (Json.parse (← IO.FS.readFile path))
def write (path : FilePath) (value : Json) : IO Unit := IO.FS.writeFile path value.compress

def input : IO Json := do IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd))

def script (path : FilePath) (body : String) : IO Unit := do
  IO.FS.writeFile path ("#!/bin/sh\n" ++ body ++ "\n")
  discard <| IO.Process.run {cmd := "chmod", args := #["755", path.toString]}

def establish (place : FilePath) : IO Json := do
  for name in ["register/entries", "register/files", "home/.gnupg", "github/dzackgarza"] do
    IO.FS.createDirAll (place / name)
  let keys := (place / "home/.gnupg").toString
  discard <| IO.Process.run {cmd := "chmod", args := #["700", keys]}
  let gpg := fun args => IO.Process.run {
    cmd := "gpg", args := #["--homedir", keys, "--batch", "--quiet"] ++ args }
  discard <| gpg #["--passphrase", "", "--quick-gen-key", "Fixture clerk", "ed25519", "sign", "never"]
  IO.FS.writeFile (place / "key.asc") (← gpg #["--armor", "--export"])
  let responder := Stage.shell [(← IO.appPath).toString, "respond"]
  script (place / "reviewer") ("CLERK_FIXTURE=\"$(dirname \"$0\")\" exec " ++ responder ++ " \"$1\"")
  return json% {"CLERK_FIXTURE": $(place.toString), "SPECKIT_DB": $(s!"sqlite:///{place}/index.db")}

def definitions (place source : FilePath) : IO Unit := do
  let target := place / "definitions"
  let bin := target / "formal/.lake/build/bin"
  IO.FS.createDirAll bin
  IO.FS.createDir (place / "bin")
  let link := fun (src dst : FilePath) => do
    discard <| IO.Process.run {cmd := "ln", args := #["-s", src.toString, dst.toString]}
  for item in ← source.readDir do
    let dest := target / item.fileName
    if item.path.extension == some "yml" then
      IO.FS.writeBinFile dest (← IO.FS.readBinFile item.path)
    else if item.fileName != "formal" then link item.path dest
  for item in ← (source / "formal").readDir do
    if item.fileName != ".lake" then link item.path (target / "formal" / item.fileName)
  link (← IO.appPath) (bin / "flow")
  script (place / "bin/speckit-flow") ("SPECKIT_DEFINITIONS=" ++ Stage.shell [target.toString] ++
    " exec " ++ Stage.shell [(← IO.appPath).toString, "speckit"] ++ " \"$@\"")

def policyAnswer (failed name : Json) : Json :=
  let evidence := json% ["Local fixture source"]
  if name == failed then
    json% {"policy": $name, "result": "fail", "evidence": $evidence, "finding": "Fixture correction"}
  else json% {"policy": $name, "result": "pass", "evidence": $evidence}

def forms (number : Nat) (subject wanted : Json) : List Json :=
  let unfinished := get wanted "unfinished"
  if truthy unfinished then [json% {"request": $number, "unfinished": $unfinished}]
  else
    let given := get wanted "answer"
    let policies := (rows (get subject "policies")).map (policyAnswer (get wanted "failed"))
    let answer := if truthy given then given else json% {"policies": $policies}
    let publication := get wanted "publication"
    let answer := if truthy publication then answer.setObjVal! "publication" publication else answer
    let digest := "".pushn '0' 64
    [("fixture/one", "01"), ("fixture/two", "02")].map fun (model, hour) =>
      let time := "2026-01-01T" ++ hour
      json% {"request": $number, "answer": $answer,
        "reviewer": {"model": $model, "started": $(time ++ ":00:00Z"), "ended": $(time ++ ":01:00Z"),
          "transcript": $digest, "prompt": $digest}}

theorem responseCount (n : Nat) (subject wanted : Json) :
    (forms n subject wanted).length = if truthy (get wanted "unfinished") then 1 else 2 := by
  by_cases done : truthy (get wanted "unfinished") = true <;> simp [forms, done]

#guard (forms 1 .null .null).map Clerk.modelOf == ["fixture/one", "fixture/two"]
#guard (forms 1 .null (json% {"unfinished": "No quota"})) ==
  [json% {"request": 1, "unfinished": "No quota"}]

def respond (place : FilePath) (number : Nat) : IO UInt32 := do
  let entry ← read (place / "register/entries" / Clerk.entryName number)
  let wanted ← read (place / "answer.json")
  for form in forms number (get entry "subject") wanted do
    let out ← IO.Process.output {
      cmd := (← IO.appPath).toString, args := #["fixture", "reviewer", "review"] } form.compress
    IO.print out.stdout
    IO.eprint out.stderr
    if out.exitCode != 0 then return out.exitCode
  return 0

def publish (place : FilePath) : IO Unit := do
  let url ← IO.Process.run {cmd := "git", args := #["remote", "get-url", "--push", "origin"]}
  let slug := Stage.remoteSlug url
  if slug.isEmpty then throw (IO.userError "No fixture repository at origin")
  let bare := place / "github" / slug
  if !(← bare.pathExists) then
    discard <| IO.Process.run {
      cmd := "git", args := #["init", "-q", "--bare", "--initial-branch=main", bare.toString] }
  discard <| IO.Process.run {
    cmd := "git", args := #["push", "-q", "--no-verify", bare.toString, "+HEAD:refs/heads/main"] }

def design := text (get (get Product.Cases.product "product") "paragraph")

def designProduct (run : String) (paragraph : Option String := none) : IO Unit := do
  unless Product.valid run do throw (IO.userError "Expected a run ID")
  let dir := Product.folder run
  let request := dir / "request.jsonl"
  unless ← request.pathExists do
    let message := json% {"kind":"message", "text":$(Product.Cases.request)}
    IO.FS.writeFile request (message.compress ++ "\n")
  let existsDesign ← (dir / "product.json").pathExists
  if existsDesign && paragraph.isNone then return
  let given ← Product.load run
  let source := if existsDesign then given.entries else Product.Cases.whole
  let entries := source.map fun entry =>
    match paragraph, entry.getObjVal? "product" with
    | some replacement, .ok product =>
      entry.setObjVal! "product" (product.setObjVal! "paragraph" (.str replacement))
    | _, _ => entry
  let record ← IO.ofExcept (Product.replay given.request given.record.repair entries)
  Product.store run entries record

def prepare (place : FilePath) (run verdict : String) (body : Option String) : IO Unit := do
  unless Product.valid run do throw (IO.userError "Expected a run ID")
  publish place
  let folder := Product.folder run
  let divided ← (folder / "decomposition.json").pathExists
  unless divided do
    if body.isSome || (← (place / "attendant").pathExists) then designProduct run body
  let existsDesign ← (folder / "product.json").pathExists
  let file := if divided then "decomposition.json" else if existsDesign then "product.json" else "spec.json"
  let status := if verdict == "aligned" then "met" else "unmet"
  write (place / "answer.json") (json% {"answer": {"verdict": $verdict, "findings": [],
    "requirements": [{"requirement": "One reader", "source": "issue", "status": $status, "path": $file}]}})

def planningAnswers (run : String) (page : List String) (answers : List Json) : IO Unit := do
  let flow := (← IO.appPath).toString
  let args := ["speckit", "planning"] ++ page
  for entry in answers do
    discard <| Review.piped flow (args ++ ["answer", run]) entry.compress
  discard <| Review.piped flow (args ++ ["check", run]) ""

def serviceScenario := json% {"requirement":"FR1", "given":$design,
  "when":"Run the service", "then":"Read the files"}

def serviceEvidence (run phase : String) : IO Unit := do
  let inputs := get (← Stage.stateOf run) "inputs"
  unless get inputs "work_unit" == .str "specs/009-service" && get inputs "intake_result" == .str "tasks" do return
  if phase == "spec" then
    planningAnswers run ["spec"] [
      json% {"obligations":[{"source":$design,"requirement":"Write the files"}]},
      json% {"scenarios":[{"number":1,"start":$design,"action":"Run the service","result":"Read the files"}]}]
  if phase == "plan" then
    planningAnswers run [] [
      json% {"journeys":{"surface":"nonvisual","stories":[{"name":"Write the files",
        "input":$design,"steps":"Run the service","outcome":"Read the files"}]}},
      json% {"reuse":[{"source":"service","decision":"Run the service"}]},
      json% {"model":{"sourceTypes":"File","ownership":"service","skeleton":"Write the files"}},
      json% {"order":[{"story":1,"feature":"Run the service","need":"normal journey","reason":"Read the files"}]},
      json% {"audit":[{"claim":"Write the files","kind":"behaviour","citation":"Run the service"},
        {"claim":"Read the files","kind":"behaviour","citation":"Read it"}]}]

def observation (r : Intake.Route) : Json :=
  let authorization := match r with
    | .designSource => "design"
    | .diagnose => "diagnosis"
    | _ => "implementation"
  let spec := match r with
    | .feature => "missing"
    | .revise => "changed"
    | _ => "current"
  let current := fun route => if r == route then "stale" else "current"
  json% {"authorization": $authorization, "defect": $(r == .bug), "research": $(r == .research),
    "product_behavior": $(r != .source), "evidence": "fixture assignment",
    "specification": $spec, "plan": $(current .plan), "checklist": $(current .checklist),
    "tasks": $(current .tasks)}

def routes : List Intake.Route := [.feature, .revise, .plan, .checklist, .tasks,
  .analyze, .bug, .research, .designSource, .source, .diagnose]

#guard routes.all fun r => Intake.route (Intake.facts false (observation r)) == r

def observe (args : List String) : IO Unit := do
  let "advance" :: run :: _ :: result :: _ := args | return
  unless Product.valid run do throw (IO.userError "Expected a run ID")
  let folder := Product.folder run
  let state ← read (folder / "state.json")
  if get state "workflow_id" != .str "owner-sdd" then return
  if get state "current_step_id" == .str "intake" then
    if let some route := routes.find? (·.name == result) then
      write (folder / "intake.json") (observation route)
  if ["framed", "proposed"].contains result then designProduct run

def comment (place : FilePath) (address body : String) : IO Unit := do
  let [repo, suffix] := ((address.dropPrefix "https://github.com/").toString.splitOn "/issues/")
    | throw (IO.userError "Expected a GitHub issue URL")
  let [_, _] := repo.splitOn "/" | throw (IO.userError "Expected an owner and a repository")
  if Stage.remoteSlug ("https://github.com/" ++ repo) != repo.toLower then
    throw (IO.userError "Invalid repository")
  let path ← match suffix.splitOn "#issuecomment-" with
    | [issue] => do
      unless issue.toNat?.isSome do throw (IO.userError "Expected issue number")
      pure issue
    | [_, reply] => do
      unless reply.toNat?.isSome do throw (IO.userError "Expected comment number")
      pure ("comments/" ++ reply)
    | _ => throw (IO.userError "Expected an issue or a comment")
  let file := place / "api/repos" / repo / "issues" / path
  IO.FS.createDirAll (file.parent.getD place)
  write file (json% {"html_url": $address, "body": $body, "user": {"login": "owner"},
    "updated_at": "2026-01-01T00:00:00Z"})

def handle (args : List String) : IO Json := do
  match args with
  | ["answer", dir] => write (FilePath.mk dir / "answer.json") (← input)
  | ["assignment"] =>
    let source ← Review.piped "basenc" ["--base64url", "-d"] (← (← IO.getStdin).readToEnd)
    let token ← IO.ofExcept (Json.parse source)
    return ← IO.ofExcept (Json.parse (text (get token "entry")))
  | ["entries", dir] =>
    let files ← (FilePath.mk dir / "register/entries").readDir
    let entries := (files.filter (·.path.extension == some "json")).qsort (·.fileName < ·.fileName)
    return .arr (← entries.mapM fun file => read file.path)
  | ["design"] => return .str design
  | ["planning", run] =>
    let requirement := json% {"claim":"Read saved papers","kind":"behaviour","citation":"Show list"}
    let audit := json% {"audit":$(requirement :: rows (get Planning.Cases.audit "audit"))}
    planningAnswers run [] (Planning.Cases.answers.dropLast ++ [audit])
  | ["establish", dir] => return ← establish dir
  | ["definitions", dir, source] => definitions dir source
  | ["publish", dir] => publish dir
  | ["comment", dir, address] => comment dir address (← (← IO.getStdin).readToEnd)
  | ["prepare", dir, run, verdict] => prepare dir run verdict (← input).getStr?.toOption
  | ["observation", name] =>
    let some route := routes.find? (·.name == name) | throw (IO.userError "Unknown fixture route")
    let record ← IO.ofExcept (Contract.check Intake.observation (observation route))
    unless Intake.route (Intake.facts false record) == route do
      throw (IO.userError s!"Fixture observations did not select {name}")
    return record
  | "observe" :: more => observe more
  | _ => throw (IO.userError "Unknown fixture operation")
  return .null

end Fixture
