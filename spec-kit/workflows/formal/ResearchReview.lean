import Records
import RegisterDesk
import SpeckitOrder
import Investigation

open Lean
open OpenMath.Wire

namespace OpenMath.Review

open OpenMath.Proof (refused)
open OpenMath.Speckit (taskStates parsed assignmentError fed planChangesIn planRefusal)
open OpenMath.Orchestrator (strip fileDigest sha256)

def phases : List String := ["design", "spec", "plan", "statement", "result", "delivery", "causal"]

/-- The registered review policies, as the blob in the owner's workflow repository. -/
def policiesBlob : String := "400018c3267569b5ec3c1c7bdcb0c0f19aa89ec4"

def governed : List String := [".specify/memory/constitution.json", "AGENTS.md"]

def demand (condition : Bool) (message : String) : IO Unit :=
  if condition then pure () else refused message

def allowed (phase domain : String) : List String :=
  ["accepted", "repair"] ++ (if phase == "spec" then ["redesign"] else [])
    ++ (if phase == "plan" then ["repair_spec", "repair_design"] else [])
    ++ (if phase == "result" then ["plan_defect"] else [])
    ++ (if phase == "delivery" && !Proof.domains.contains domain then ["repair_result", "plan_defect"] else [])

/-- The verdict that `review consume` prints for a phase. Without a domain it covers every domain. -/
def reading (step phase : String) (domain : String := "") : Laws.PrintedVerdict :=
  { step, name := "verdict", accepts := ["accepted"], rejects := (allowed phase domain).filter (· != "accepted") }

theorem mathematical_delivery {domain : String} (mathematical : Proof.domains.contains domain = true) :
    allowed "delivery" domain = ["accepted", "repair"] := by
  have member : domain ∈ Proof.domains := by simpa using mathematical
  simp [allowed, member]

def routed (findings routes : List String) : String :=
  if findings.isEmpty then "accepted" else (routes.find? (· != "repair")).getD "repair"

theorem routed_accepted (routes : List String) : routed [] routes = "accepted" := by
  simp [routed]

theorem routed_finding {finding : String} {findings routes : List String} :
    routed (finding :: findings) routes ≠ "accepted" ∨ "accepted" ∈ routes := by
  unfold routed
  simp only [List.isEmpty_cons, Bool.false_eq_true, ite_false]
  cases found : routes.find? (· != "repair") with
  | none => left; simp
  | some route =>
    by_cases same : route = "accepted"
    · right
      have member := List.mem_of_find?_eq_some found
      simpa [same] using member
    · left; simpa using same

def git (args : List String) : IO String := do
  let out ← IO.Process.output { cmd := "git", args := args.toArray }
  if out.exitCode != 0 then
    let line := " ".intercalate args
    refused s!"Command 'git {line}' returned non-zero exit status {out.exitCode}. {strip out.stderr}"
  return out.stdout

def passes (args : List String) : IO Bool := do
  return (← IO.Process.output { cmd := "git", args := args.toArray }).exitCode == 0

def encode (value : Json) : String := dumps value ++ "\n"

def emit (value : Json) : IO Unit := IO.print (encode value)

def load (path : String) : IO Json := Orchestrator.load path

def setting (name : String) : IO String := do
  match ← IO.getEnv name with
  | some value => return value
  | none => refused s!"Missing {name}"

def repoPath (value : String) : IO String := do
  let parts := value.splitOn "/"
  demand (!value.isEmpty && parts.all fun part => !["", ".", ".."].contains part) "Expected repository-relative path"
  return value

def runs : String := ".specify/workflows/runs"

def runPath (run : String) : IO String := do
  demand (Stage.currentRun run) "Invalid native run ID"
  return runs ++ "/" ++ run

def privateRun (run : String) : IO String := do
  let path ← runPath run
  demand (← System.FilePath.isDir path) "Native run directory missing"
  demand ((← git ["ls-files", String.ofList ['-', '-'], runs]).isEmpty) "Native run evidence must not be tracked"
  if !(← passes ["check-ignore", "-q", path ++ "/request.jsonl"]) then
    let exclude := strip (← git ["rev-parse", "--git-path", "info/exclude"])
    let stream ← IO.FS.Handle.mk exclude .append
    stream.putStr ("\n/" ++ runs ++ "/\n")
    stream.flush
  return path

def commit (value : String) : IO String := do
  demand (Stage.hex40 value) "Expected exact Git commit SHA"
  discard <| git ["cat-file", "-e", value ++ "^{commit}"]
  return value

def head : IO String := do return strip (← git ["rev-parse", "HEAD"])

def blob (revision path : String) : IO String := git ["show", s!"{revision}:{path}"]

def listed (revision path : String) : IO String := git ["ls-tree", revision, String.ofList ['-', '-'], path]

def taskIds (stated : String) : IO (List String) := do
  let ids := stated.splitOn ","
  demand (ids.eraseDups.length == ids.length && ids.all Contract.taskId) "Invalid assigned task identities"
  return ids

def named (c : Char) : Bool := (c.isAlphanum && c.toNat < 128) || c == '_' || c == '.' || c == '-'

def ownerRepository (value : String) : Bool :=
  match value.splitOn "/" with
  | [owner, name] => !owner.isEmpty && !name.isEmpty && owner.all named && name.all named
  | _ => false

def repositoryOf (origin : String) : Option String :=
  let rest := ((Stage.after "https://github.com/" origin).orElse fun _ =>
    (Stage.after "ssh://git@github.com/" origin).orElse fun _ => Stage.after "git@github.com:" origin)
  rest.bind fun tail =>
    let bare := if tail.endsWith "/" then String.ofList tail.toList.dropLast else tail
    let stem := if bare.endsWith ".git" then String.ofList (bare.toList.take (bare.length - 4)) else bare
    if ownerRepository stem then some stem else none

def temporary {α : Type} (work : String → IO α) : IO α := do
  let made ← IO.Process.output { cmd := "mktemp", args := #["-d", "-t", "native-review-XXXXXX"] }
  if made.exitCode != 0 then refused (strip made.stderr)
  let directory := strip made.stdout
  try work directory finally IO.FS.removeDirAll directory

def piped (cmd : String) (args : List String) (input : String) : IO String := do
  let out ← fed none cmd args input
  if out.exitCode != 0 then
    let line := " ".intercalate (cmd :: args)
    refused s!"Command '{line}' returned non-zero exit status {out.exitCode}. {strip out.stderr}"
  return out.stdout

/-- Files an assignment with the clerk. The token is the filed entry with the clerk's signature. -/
def authorize (repository role unit feature domain authority tasks plan : String) : IO String := do
  let token ← Clerk.assign (Json.mkObj [("repository", .str repository), ("role", .str role), ("work_unit", .str unit),
    ("feature", .str feature), ("domain", .str domain), ("authority", .str authority),
    ("tasks", toJson (if tasks.isEmpty then [] else tasks.splitOn ",")),
    ("plan_revision", if plan.isEmpty then .null else .str plan)])
  return strip (← piped "basenc" ["--base64url", "-w", "0"] token.compress)

def binding : IO Json := do
  let origin := strip (← git ["config", "--get", "remote.origin.url"])
  let some repository := repositoryOf origin | refused "Expected actual GitHub origin"
  let role ← setting "REVIEW_ROLE"
  let domain ← setting "REVIEW_DOMAIN"
  let unit ← setting "REVIEW_WORK_UNIT"
  let feature ← repoPath (← setting "REVIEW_FEATURE")
  let authority ← setting "REVIEW_AUTHORITY"
  demand (["planner", "task"].contains role && !blank authority) "Unknown assigned role or absent authority"
  let (tasks, plan) ← if role == "task" || Proof.domains.contains domain then do
      let stated ← setting "REVIEW_TASKS"
      let ids ← taskIds stated
      if role == "task" then demand (unit == feature ++ ":" ++ stated) "Task identity differs from native binding"
      pure (ids, ← commit (← setting "REVIEW_PLAN"))
    else pure ([], "")
  let bound := Clerk.bound repository role unit feature domain authority tasks plan
  let words := [repository, role, unit, feature, domain, authority]
    ++ if tasks.isEmpty then [] else [",".intercalate tasks, plan]
  let repair := s!"File the assignment with the clerk: flow review authorize {Stage.shell words} . Then give the token to the "
    ++ s!"failed run: speckit-flow resume RUN {Clerk.dashes}allocation TOKEN"
  let decoded ← piped "basenc" ["--base64url", "-d"] (← setting "REVIEW_ALLOCATION")
  let entry ← try Clerk.opened (← Clerk.trusted.get) (← IO.ofExcept (Json.parse decoded))
    catch problem => refused s!"The allocation of this run is not an assignment that the clerk filed. {problem} {repair}"
  demand (get entry "form" == .str "assignment" && get entry "binding" == bound)
    s!"The assignment does not name this repository, role, task and plan. {repair}"
  return bound

def tasksOf (bound : Json) : List String := (rows (get bound "tasks")).map text

def planCheck (bound : Json) (revision : Option String) (completed : Bool) : IO String := do
  let feature := text (get bound "feature")
  let plan := text (get bound "plan_revision")
  let path := feature ++ "/plan.json"
  if !(← passes ["merge-base", "--is-ancestor", plan, ← head]) then return "Approved plan is not in this checkout"
  let original ← blob plan path
  let states ← taskStates original "." plan
  if !(tasksOf bound).all fun task => states.lookup task == some false then
    return "Assigned tasks are not open in the approved planning revision"
  let read := fun (name : String) => match revision with
    | some found => blob found name
    | none => IO.FS.readFile name
  let current ← read path
  if (← parsed original) != (← parsed current) then
    return "Task text or execution order changed; obtain actual planning correction or refreshed approval"
  let separator := String.ofList ['-', '-']
  let found ← planChangesIn (fun paths => do
    return Stage.outputLines (← git (["diff", "--name-only", "--no-renames", plan] ++ revision.toList
      ++ [separator] ++ paths))) feature original
  if !found.isEmpty then return planRefusal found
  if revision.isNone then
    let untracked ← planChangesIn (fun paths => do
      return Stage.outputLines (← git (["ls-files", "--others", "--exclude-standard", separator] ++ paths)))
      feature original
    if !untracked.isEmpty then
      return s!"Untracked planning artifact changes require the planning owner: {", ".intercalate untracked}"
  let now ← taskStates current "." (revision.getD "HEAD")
  if (tasksOf bound).any fun task => now.lookup task != some completed then
    return "Assigned task has the wrong completion status"
  assignmentError feature (tasksOf bound) current (fun name => do return some (← read name)) completed "." (revision.getD "HEAD")

def copy (source target : String) : IO Unit := do
  IO.FS.writeBinFile target (← IO.FS.readBinFile source)

def begins (whole part : ByteArray) : Bool :=
  part.size ≤ whole.size && (whole.extract 0 part.size).data == part.data

def empty (content : ByteArray) : Bool := content.data.all fun byte => byte == 32 || (9 ≤ byte && byte ≤ 13)

def appended (path content : String) : IO Unit := do
  let stream ← IO.FS.Handle.mk path .append
  stream.putStr content
  stream.flush

def capture (run : String) : IO Unit := do
  let directory ← privateRun run
  let bound ← binding
  let predecessor := (← IO.getEnv "REVIEW_PREDECESSOR").getD ""
  let request := directory ++ "/request.jsonl"
  let original := directory ++ "/original-request.jsonl"
  let planner := get bound "role" == .str "planner"
  if !predecessor.isEmpty then
    if !(← System.FilePath.pathExists request) then
      let old := (← runPath predecessor) ++ "/request.jsonl"
      if ← Stage.isFile old then
        copy old request
        if planner then copy old original
  if planner then
    if !(← System.FilePath.pathExists request) then
      IO.FS.writeFile request ((Json.mkObj [("kind",.str "authority"),("text",get bound "authority")]).compress ++ "\n")
  if !planner then
    if !(← System.FilePath.pathExists original) then
      appended request ((Json.mkObj [("kind",.str "binding"),("binding",bound),
        ("revision",.str (← head))]).compress ++ "\n")
      copy request original
  let home := (← IO.getEnv "HOME").getD ""
  let digest ← if planner then pure Json.null else do pure (Json.str (← fileDigest original))
  emit (Json.mkObj [("head", .str (← head)), ("binding", bound), ("original_sha256", digest),
    ("workflow_revision", .str (strip (← git ["-C", home ++ "/ai", "rev-parse", "HEAD"])))])

def freeze (run : String) : IO Unit := do
  let directory ← privateRun run
  let request ← IO.FS.readBinFile (directory ++ "/request.jsonl")
  demand (!empty request) "Original assignment is missing"
  discard <| Records.readRequest (directory ++ "/request.jsonl")
  let original := directory ++ "/original-request.jsonl"
  if ← System.FilePath.pathExists original then
    demand (begins request (← IO.FS.readBinFile original)) "Original assignment was rewritten"
  else IO.FS.writeBinFile original request
  emit (Json.mkObj [("sha256", .str (← fileDigest original))])

def checkPlan : IO Unit := do
  let reason ← planCheck (← binding) none false
  emit (Json.mkObj [("ready", .bool reason.isEmpty), ("reason", .str reason)])

def current (candidate : Json) : IO (Option String) := do
  for (path, expected) in entries (get candidate "paths") do
    if (← listed (← head) path) != text expected then return some s!"Reviewed path changed: {path}"
    if !(← git ["status", "--porcelain", "--untracked-files=all", String.ofList ['-', '-'], path]).isEmpty then
      return some s!"Reviewed path is dirty: {path}"
  return none

def requireCurrent (candidate : Json) : IO Unit := do
  if let some reason ← current candidate then refused reason

def scopedCandidate (directory : String) : IO Json := do
  let record := directory ++ "/commits.json"
  demand (← Stage.isFile record)
    "Record attributable commits in commits.json (empty only for evidence-only work or a result verified at another owner)"
  let listedCommits ← IO.ofExcept (Json.parse (← IO.FS.readFile record) >>= fromJson? (α := List String))
  unless listedCommits.all Plan.isSha do refused "Use full commit IDs in commits.json"
  let commits ← listedCommits.mapM commit
  demand (commits.eraseDups.length == commits.length) "Duplicate candidate commit"
  let mut paths : List (String × Json) := []
  let mut previous : Option String := none
  for revision in commits do
    demand (← passes ["merge-base", "--is-ancestor", revision, ← head]) "Candidate commit is absent from current history"
    if let some earlier := previous then
      demand (← passes ["merge-base", "--is-ancestor", earlier, revision]) "List attributable commits in history order"
    let parents := (Driver.squeezed (← git ["rev-list", "--parents", "-n", "1", revision])).splitOn " "
    demand (parents.length == 2) "List the attributable non-merge commits, not an integration merge"
    let changed ← git ["diff-tree", "--no-commit-id", "--no-renames", "--name-only", "-z", "-r", revision]
    for raw in changed.splitOn "\x00" do
      if !raw.isEmpty then
        let path ← repoPath raw
        paths := (paths.filter fun found => found.1 != path) ++ [(path, Json.str (← listed revision path))]
    previous := some revision
  let candidate := Json.mkObj [("commits", toJson commits), ("paths", Json.mkObj paths)]
  requireCurrent candidate
  return candidate

def patched (candidate : Json) (target : String) : IO Unit := do
  IO.FS.writeFile target ""
  let commits := (rows (get candidate "commits")).map text
  for (revision, index) in commits.zipIdx do
    if index != 0 then appended target "\n"
    let out ← IO.Process.output { cmd := "sh", args := #["-c",
      "git show --format=fuller --binary --no-ext-diff --no-renames \"$1\" >> \"$2\"", "sh", revision, target] }
    if out.exitCode != 0 then refused (strip out.stderr)

def baseName (path : String) : String := (path.splitOn "/").getLastD ""

def statementFiles (statement : Json) : IO (List (String × String)) := do
  let inputs := entries (get statement "project_inputs")
  demand (inputs.all fun found => ["lakefile.toml", "lakefile.lean", "lake-manifest.json", "lean-toolchain"].contains found.1)
    "Unexpected native project input"
  let mut files : List (String × String) := [("statement.ndjson", text (get statement "statement_export")),
    ("statement-check.log", text (get statement "statement_check")),
    ("statement-source.lean", text (get statement "statement_source")),
    ("proposition.txt", text (get statement "proposition_print"))] ++ inputs.map fun found => (found.1, text found.2)
  for (outcome, module) in [("proved", "ChallengeProved"), ("refuted", "ChallengeRefuted")] do
    let challenge := get (get statement "outcomes") outcome
    demand (get challenge "challenge_module" == .str module) "Unexpected native challenge module"
    files := files ++ [(module ++ ".lean", text (get challenge "challenge_source")),
      (outcome ++ ".ndjson", text (get challenge "challenge_export")), (outcome ++ ".json", text (get challenge "config"))]
  return files

def reviewFiles (directory : String) (record : Json) : IO Unit := do
  let files := entries (get record "files")
  if get record "phase" == .str "statement" then
    let statement ← IO.ofExcept (Contract.check Proof.statementArtifacts (get record "statement"))
    for (name, path) in ← statementFiles statement do
      demand (baseName path == name && files.any fun found => found.1 == name)
        "Statement artifact differs from its reviewed input"
  for (name, digest) in files do
    demand (Proof.localName name) "Invalid review evidence filename"
    demand ((← fileDigest (directory ++ "/" ++ name)) == text digest) ("Review evidence changed: " ++ name)

def texts (value : Json) : Bool :=
  (value matches .arr _) && (rows value).all fun item => match item with
    | .str found => !blank found
    | _ => false

def validateVerdict (verdict : Json) (phase domain : String) : IO Unit := do
  let stated := match get verdict "verdict" with
    | .str found => found
    | _ => ""
  demand ((allowed phase domain).contains stated) "Invalid independent verdict"
  let findings := get verdict "findings"
  let evidence := get verdict "evidence"
  demand ((findings matches .arr _) && (evidence matches .arr _) && !(rows evidence).isEmpty)
    "Independent verdict lacks evidence"
  demand (texts findings && texts evidence) "Empty finding or evidence"
  demand ((stated == "accepted") == (rows findings).isEmpty) "Verdict and findings disagree"
  if stated == "accepted" && ["plan", "statement", "result"].contains phase then
    let publication := get verdict "publication"
    let kinds := if phase == "plan" then ["git"] else ["git", "independent"]
    demand (kinds.contains (text (get publication "kind"))) "Invalid publication contract"
    demand ((text (get publication "ref")).startsWith "refs/heads/") "Publication must name its actual branch"
    discard <| git ["check-ref-format", text (get publication "ref")]

def resolved (path : String) : IO String := do
  let out ← IO.Process.output { cmd := "realpath", args := #["-m", String.ofList ['-', '-'], path] }
  if out.exitCode != 0 then refused (strip out.stderr)
  return strip out.stdout

def applicablePolicies (record : Json) : IO (List Json) := do
  let home := (← IO.getEnv "HOME").getD ""
  let registry ← IO.ofExcept (Json.parse (← git ["-C", home ++ "/ai", "cat-file", "blob", policiesBlob]))
  let phase := get record "phase"
  let domain := get (get record "binding") "domain"
  let selected := (rows (get registry "policies")).filter fun policy =>
    (rows (get policy "phases")).contains phase && (rows (get policy "domains")).contains domain
  demand (!selected.isEmpty) "No registered policy applies to this phase and domain"
  return selected

/-- The verdict follows from the answer that the clerk filed. No party chooses it. -/
def verdictOf (record : Json) (selected : List Json) (judged : Json) : IO Json := do
  let stated := rows (get judged "policies")
  demand (stated.map (fun entry => get entry "policy") == selected.map fun policy => get policy "id")
    "Judge each applicable policy once, in the order of policies.json"
  let mut found : List String := []
  let mut evidence : List String := []
  let mut routes : List String := []
  for (entry, policy) in stated.zip selected do
    let id := text (get policy "id")
    demand (["pass", "fail"].contains (text (get entry "result"))) "A policy result is pass or fail"
    demand (!(rows (get entry "evidence")).isEmpty && texts (get entry "evidence")) (id ++ " has no evidence locator")
    evidence := evidence ++ (rows (get entry "evidence")).map text
    if get entry "result" == .str "fail" then
      demand (!blank (text (get entry "finding"))) (id ++ " failed without a finding")
      found := found ++ [id ++ ": " ++ strip (text (get entry "finding"))]
      routes := routes ++ [text (get policy "on_fail")]
  let sorted := evidence.eraseDups.mergeSort fun a b => !decide (b < a)
  let phase := text (get record "phase")
  let verdict := Json.mkObj ([("findings", toJson found), ("evidence", toJson sorted), ("verdict", Json.str (routed found routes))]
    ++ (if found.isEmpty && ["plan", "statement", "result"].contains phase then [("publication", get judged "publication")] else []))
  validateVerdict verdict phase (text (get (get record "binding") "domain"))
  return verdict

def withheld (names : List String) : Except String (List String) := do
  let markdown := ["request.md", "original-request.md"]
  let records := ["request.jsonl", "original-request.jsonl"]
  if names.any markdown.contains then
    if names.any records.contains then throw "Mixed private request formats in frozen review"
    return markdown
  return records

#guard (withheld ["causal-record.json", "original-request.md"]).toOption ==
  some ["request.md", "original-request.md"]
#guard (withheld ["request.jsonl", "work.json"]).toOption ==
  some ["request.jsonl", "original-request.jsonl"]
#guard (withheld ["request.md", "original-request.jsonl"]).toOption.isNone

/-- The form that asks for the review of a frozen directory. The program computes each field from the
frozen record, so a request for less than the record does not serve the record. -/
def filing (directory : String) (record : Json) : IO Json := do
  let frozen := entries (get record "files")
  let privateNames ← IO.ofExcept (withheld (frozen.map Prod.fst))
  let origin := strip (← git ["config", "--get", "remote.origin.url"])
  let some repository := repositoryOf origin | refused "Expected actual GitHub origin"
  let mut files : List (String × String) := [("request.json", ← IO.FS.readFile (directory ++ "/request.json")),
    ("policies.json", encode (.arr (← applicablePolicies record).toArray))]
  for (name, _) in frozen do
    if !privateNames.contains name then
      files := files ++ [(name, ← IO.FS.readFile (directory ++ "/" ++ name))]
  let commits := rows (get (get record "candidate") "commits")
  let bound := get record "binding"
  let run := get record "run_id"
  let subject ← IO.ofExcept (Contract.check Clerk.subjectForm (Json.mkObj [("phase", get record "phase"),
    ("repository", .str repository.toLower), ("runs", .arr #[run]),
    ("unit", if blank (text (get bound "work_unit")) then run else get bound "work_unit"),
    ("revision", commits.getLast?.getD .null), ("commits", if commits.isEmpty then .null else .arr commits.toArray),
    ("authority", toJson ([text (get bound "authority")].filter (!blank ·))),
    ("policies", .arr ((← applicablePolicies record).map (get · "id")).toArray),
    ("request", .str (← fileDigest (directory ++ "/request.json"))),
    ("files", Json.mkObj (← files.mapM fun found => do return (found.1, Json.str (← sha256 found.2)))),
    ("withheld", toJson privateNames)]))
  return Json.mkObj [("subject", subject), ("files", Json.mkObj (files.map fun found => (found.1, Json.str found.2)))]

def filedVerdict (directory : String) (record : Json) : IO Json := do
  reviewFiles directory record
  let subject := get (← filing directory record) "subject"
  let register ← Clerk.readRegister
  let some request := Clerk.requestOf register subject
    | refused s!"The register has no review request for this work. File it with flow review obtain {directory}"
  let some review := Clerk.reviewOf register request
    | refused (s!"Request {(get request "number").compress} has no two verdicts yet. {Clerk.reads} "
      ++ s!"Wait for them with flow review obtain {directory}")
  verdictOf record (← applicablePolicies record) (get review "answer")

def obtain (directory : String) : IO Unit := do
  let record ← load (directory ++ "/request.json")
  reviewFiles directory record
  let run := ((← IO.getEnv "REVIEW_RUN_ID").filter (!blank ·)).getD "RUN_ID"
  Clerk.obtain (← filing directory record) s!"speckit-flow resume {run}"
  let verdict ← filedVerdict directory record
  emit (Json.mkObj [("verdict", get verdict "verdict"), ("findings", get verdict "findings")])

def verdictFile (directory expected : String) : IO (Json × Json) := do
  let request := directory ++ "/request.json"
  demand ((← fileDigest request) == expected) "Review receipt is not for this native occurrence"
  let record ← load request
  return (record, ← filedVerdict directory record)

def completedData (steps : Json) (step message : String) : IO Json := do
  demand (get (get steps step) "status" == .str "completed") message
  return get (get (get steps step) "output") "data"

def mathematicalResult (run : String) (final : Bool) : IO (Json × Json × String) := do
  let directory ← privateRun run
  let bound ← binding
  demand (get bound "role" == .str "task" && Proof.domains.contains (text (get bound "domain")))
    "Expected an assigned mathematical proof task"
  let steps := get (← load (directory ++ "/state.json")) "step_results"
  let proof ← IO.ofExcept (Contract.check Proof.proofBinding (get (get (get steps "bind-lean-proof") "output") "data"))
  let assigned := get proof "binding"
  demand (get assigned "work_unit" == get bound "work_unit" && get assigned "feature_directory" == get bound "feature"
    && (text (get assigned "task_ids")).splitOn "," == tasksOf bound
    && get assigned "plan_revision" == get bound "plan_revision" && get assigned "domain" == get bound "domain"
    && get assigned "plan_authority" == get bound "authority") "Native proof belongs to a different assigned obligation"
  let checked ← IO.ofExcept (Contract.check Proof.checkedProof
    (← completedData steps "check-published-lean-result" "Native published proof check is incomplete"))
  let step := if final then "verify-completion-proof" else "verify-proof-publication"
  let published ← IO.ofExcept (Contract.check Proof.publicationResult
    (← completedData steps step "Native proof publication is incomplete"))
  demand (get published "project" == get proof "project" && get published "revision" == get checked "source_revision")
    "Published source differs from the checked native proof"
  let report ← IO.ofExcept (Contract.check Proof.checkedProof (← load (directory ++ "/published-proof-check.json")))
  demand (report == checked) "Native proof report changed after checking"
  let producer ← load ((← runPath (text (get proof "statement_run"))) ++ "/state.json")
  demand (get producer "status" == .str "completed") "Statement workflow is incomplete"
  let pointer := get (get (get (get producer "step_results") "prepare-statement-review") "output") "data"
  let prior := text (get pointer "directory")
  let (statement, accepted) ← verdictFile prior (text (get pointer "request_sha256"))
  demand (get accepted "verdict" == .str "accepted" && get statement "phase" == .str "statement")
    "Statement workflow has no accepted source-fidelity review"
  demand (["repository", "feature", "domain", "tasks", "plan_revision"].all fun key =>
    get (get statement "binding") key == get bound key) "Statement workflow belongs to a different assigned obligation"
  demand (Proof.picked proof (Proof.artifactFields.map (·.1)) == get statement "statement")
    "Proof input differs from the completed statement workflow"
  demand (get proof "publication" == get accepted "publication") "Required delivery changed after statement acceptance"
  return (proof, checked, prior)

def plans (bound candidate : Json) : Bool :=
  let feature := text (get bound "feature") ++ "/"
  (entries (get candidate "paths")).any fun found => found.1.startsWith feature || governed.contains found.1

def identifier : IO String := do
  return String.ofList ((strip (← IO.FS.readFile "/proc/sys/kernel/random/uuid")).toList.filter (· != '-'))

def movedStatement (statement : Json) (destination : String) : Json :=
  let place := fun (name : String) => Json.str (destination ++ "/" ++ name)
  let challenge := fun (outcome : String) =>
    let found := get (get statement "outcomes") outcome
    ((found.setObjVal! "challenge_source" (place (text (get found "challenge_module") ++ ".lean"))).setObjVal!
      "challenge_export" (place (outcome ++ ".ndjson"))).setObjVal! "config" (place (outcome ++ ".json"))
  let inputs := Json.mkObj ((entries (get statement "project_inputs")).map fun found => (found.1, place found.1))
  (((((statement.setObjVal! "statement_export" (place "statement.ndjson")).setObjVal! "statement_check"
    (place "statement-check.log")).setObjVal! "statement_source" (place "statement-source.lean")).setObjVal!
    "proposition_print" (place "proposition.txt")).setObjVal! "project_inputs" inputs).setObjVal! "outcomes"
    (Json.mkObj [("proved", challenge "proved"), ("refuted", challenge "refuted")])

def prepare (run phase : String) : IO Unit := do
  demand (phases.contains phase) "Unknown review phase"
  let directory ← privateRun run
  let bound ← binding
  let request ← IO.FS.readBinFile (directory ++ "/request.jsonl")
  let original := directory ++ "/original-request.jsonl"
  demand (begins request (← IO.FS.readBinFile original) && (← fileDigest original) == (← setting "REVIEW_ORIGINAL_SHA"))
    "Original request changed"
  if (get bound "tasks") != .null then
    demand ((← planCheck bound none false).isEmpty) "Plan changed; return to its planning owner"
  let work ← Records.object (directory ++ "/work.json")
  demand ((Records.evidence work).toOption.any (!·.isEmpty)) "Record actual task and acceptance evidence before review"
  let candidate ← scopedCandidate directory
  let mathematical := Proof.domains.contains (text (get bound "domain"))
  if get bound "role" == .str "task" then
    demand (!plans bound candidate) "Task candidate modified its governing planning artifacts"
  let review := directory ++ "/reviews/" ++ (← identifier)
  IO.FS.createDirAll review
  for name in ["request.jsonl", "original-request.jsonl", "work.json", "workflow.yml"] do
    copy (directory ++ "/" ++ name) (review ++ "/" ++ name)
  patched candidate (review ++ "/candidate.patch")
  let mut statement : Option Json := none
  if phase == "statement" then
    demand (get bound "role" == .str "planner" && mathematical) "Only mathematical statement work produces a statement review"
    let steps := get (← load (directory ++ "/state.json")) "step_results"
    let premises := get steps "check-premises"
    demand (get premises "status" == .str "completed"
      && get (get (get premises "output") "data") "sha256" == .str (← fileDigest (directory ++ "/premises.json")))
      "The premises changed after their check"
    copy (directory ++ "/premises.json") (review ++ "/premises.json")
    let checked ← IO.ofExcept (Contract.check Proof.statementArtifacts
      (← completedData steps "check-lean-statement" "Native statement check is incomplete"))
    let destination := (← IO.FS.realPath review).toString
    for (name, path) in ← statementFiles checked do
      copy path (destination ++ "/" ++ name)
    statement := some (movedStatement checked destination)
  if phase == "delivery" then
    if mathematical then
      let (proof, _, prior) ← mathematicalResult run false
      demand (get (get proof "publication") "kind" == .str "independent")
        "No separate delivery review is required for this assignment"
      copy (directory ++ "/solution.ndjson") (review ++ "/native-proof.ndjson")
      copy (directory ++ "/published-proof-check.json") (review ++ "/native-proof-check.json")
      copy (directory ++ "/published-proof-check.log") (review ++ "/native-proof-check.log")
      copy (prior ++ "/request.json") (review ++ "/accepted-statement.json")
      copy (prior ++ "/receipt.json") (review ++ "/accepted-statement-receipt.json")
    else
      let prior ← setting "REVIEW_RESULT_DIR"
      let (record, result) ← verdictFile prior (← setting "REVIEW_RESULT_SHA")
      demand (get result "verdict" == .str "accepted" && get record "binding" == bound) "No accepted result for this task"
      demand (candidate == get record "candidate") "Delivery changed the reviewed result"
      copy (prior ++ "/request.json") (review ++ "/accepted-result.json")
      copy (prior ++ "/receipt.json") (review ++ "/accepted-result-receipt.json")
  let mut files : List (String × Json) := []
  for entry in ← System.FilePath.readDir review do
    files := files ++ [(entry.fileName, Json.str (← fileDigest entry.path))]
  let workflow := if get bound "role" == .str "planner" then "research-plan" else "research-task"
  let record := Json.mkObj ([("run_id", Json.str run), ("phase", .str phase), ("binding", bound),
    ("workflow_id", .str workflow), ("workflow_revision", .str (← setting "REVIEW_WORKFLOW_REVISION")),
    ("directory", .str review), ("candidate", candidate), ("files", Json.mkObj files)]
    ++ (statement.map fun found => [("statement", found)]).getD [])
  IO.FS.writeFile (review ++ "/request.json") (encode record)
  emit (Json.mkObj [("directory", .str review), ("request_sha256", .str (← fileDigest (review ++ "/request.json")))])

def authorityKept (record : Json) : IO Bool := do
  let request := (← runPath (text (get record "run_id"))) ++ "/request.jsonl"
  return (← fileDigest request) == text (get (get record "files") "request.jsonl")

def findings (verdict reason : String) : Json :=
  Json.mkObj [("verdict", .str verdict), ("findings", toJson [reason])]

def consume (directory : String) : IO Unit := do
  let (record, verdict) ← verdictFile directory (← setting "REVIEW_REQUEST_SHA")
  let bound := get record "binding"
  let mathematical := Proof.domains.contains (text (get bound "domain"))
  demand (get record "run_id" == .str (← setting "REVIEW_RUN_ID") && get record "phase" == .str (← setting "REVIEW_PHASE")
    && bound == (← binding)) "Review belongs to a different assigned obligation"
  if get record "phase" == .str "statement" then
    demand ((← planCheck bound none false).isEmpty) "The statement assignment changed after its source-fidelity review"
  if get bound "role" == .str "task" then
    if !(← planCheck bound none false).isEmpty then
      demand (!mathematical) "Mathematical task assignment changed; proof execution cannot return to planning"
      emit (findings "plan_defect" "Governing plan or task state changed since review")
      return
  if !(← authorityKept record) then
    emit (findings "repair" "Original authority was updated; obtain affected review")
    return
  if let some reason ← current (get record "candidate") then
    emit (findings (if get record "phase" == .str "delivery" && !mathematical then "repair_result" else "repair") reason)
    return
  emit verdict

def remoteResult (candidate publication : Json) : IO String := do
  let ref := text (get publication "ref")
  let remote := ((Driver.squeezed (← git ["ls-remote", "--exit-code", "origin", ref])).splitOn " ").headD ""
  discard <| git ["fetch", "--no-tags", "origin", ref]
  discard <| commit remote
  for revision in (rows (get candidate "commits")).map text do
    demand (← passes ["merge-base", "--is-ancestor", revision, remote]) "Reviewed commit is not published at required owner"
  for (path, expected) in entries (get candidate "paths") do
    demand ((← listed remote path) == text expected) ("Published reviewed path changed: " ++ path)
  return remote

def unverified (fields : List (String × Json)) (reason : String) : Json :=
  Json.mkObj ([("verified", .bool false)] ++ fields ++ [("reason", .str reason)])

def published (directory : String) : IO Unit := do
  let (record, verdict) ← verdictFile directory (← setting "REVIEW_REQUEST_SHA")
  let bound := get record "binding"
  demand (get verdict "verdict" == .str "accepted" && get record "run_id" == .str (← setting "REVIEW_RUN_ID")
    && bound == (← binding)) "No independently accepted result for this native assignment"
  if !(← authorityKept record) then
    emit (unverified [("repair_result", .bool true)] "Original authority changed after review")
    return
  if get bound "role" == .str "task" then
    if !(← planCheck bound none false).isEmpty then
      emit (unverified [("plan_defect", .bool true)] "Plan changed after review")
      return
  if let some reason ← current (get record "candidate") then
    emit (unverified [("repair_result", .bool true)] reason)
    return
  match ← (remoteResult (get record "candidate") (get verdict "publication")).toBaseIO with
  | .ok remote => emit (Json.mkObj [("verified", .bool true), ("remote_revision", .str remote),
      ("repair_result", .bool false), ("plan_defect", .bool false)])
  | .error problem => emit (unverified [] (toString problem))

def checkCompletion (run : String) (bound candidate publication : Json) : IO Json := do
  let feature := text (get bound "feature")
  let path := feature ++ "/plan.json"
  let receipt ← IO.ofExcept (Json.parse (← IO.FS.readFile ((← runPath run) ++ "/completion.json")))
  let completion ← commit (← IO.ofExcept (receipt.getObjValAs? String "commit"))
  let ids := tasksOf bound
  let before ← blob (completion ++ "^") path
  let after ← blob completion path
  let plan ← parsed after
  let some unit := Plan.unitIdForTasks plan ids | refused "Completion requires one exact planned unit"
  let [delivery] ← Plan.executions "." (completion ++ "^.." ++ completion)
    | refused "Completion requires one execution receipt"
  demand (delivery.sha == completion && delivery.run == run && delivery.feature == feature &&
    delivery.tasks == ids && delivery.unit == unit) "The delivery receipt belongs to another assignment"
  let earlier ← taskStates before "." (completion ++ "^")
  demand (ids.all fun task => earlier.lookup task == some false) "Completion did not start with assigned open tasks"
  let later ← taskStates after "." completion
  demand ((← parsed before) == plan && (ids.all fun task => later.lookup task == some true)
    && earlier.all fun (task, done) => ids.contains task || later.lookup task == some done)
    "Completion changed the plan or other tasks"
  let remote ← remoteResult candidate publication
  demand (← passes ["merge-base", "--is-ancestor", completion, remote]) "Task completion is not published"
  demand ((← planCheck bound (some remote) true).isEmpty) "Published task authority or completion is incorrect"
  return Json.mkObj [("verified", .bool true), ("remote_revision", .str remote), ("completion", .str completion)]

def complete (directory : String) : IO Unit := do
  let (record, verdict) ← verdictFile directory (← setting "REVIEW_REQUEST_SHA")
  let bound := get record "binding"
  demand (get verdict "verdict" == .str "accepted" && get bound "role" == .str "task"
    && get record "run_id" == .str (← setting "REVIEW_RUN_ID") && bound == (← binding))
    "No accepted result for this assigned task"
  demand (← authorityKept record) "Authority changed after review"
  if get (get verdict "publication") "kind" == .str "independent" then
    let (delivery, disposition) ← verdictFile (← setting "REVIEW_DELIVERY_DIR") (← setting "REVIEW_DELIVERY_SHA")
    demand (get disposition "verdict" == .str "accepted" && get delivery "phase" == .str "delivery"
      && get delivery "run_id" == get record "run_id" && get delivery "binding" == bound
      && get delivery "candidate" == get record "candidate") "Required external delivery is not independently accepted"
    demand (get (get delivery "files") "accepted-result.json" == .str (← fileDigest (directory ++ "/request.json")))
      "External delivery reviewed a different result"
    demand (get (get delivery "files") "request.jsonl" == get (get record "files") "request.jsonl")
      "External delivery reviewed different authority"
  emit (← checkCompletion (text (get record "run_id")) bound (get record "candidate") (get verdict "publication"))

def completeMathematical (run : String) : IO Unit := do
  let directory ← privateRun run
  let bound ← binding
  let (proof, _, prior) ← mathematicalResult run true
  let original := directory ++ "/original-request.jsonl"
  demand ((← fileDigest original) == (← setting "REVIEW_ORIGINAL_SHA")
    && begins (← IO.FS.readBinFile (directory ++ "/request.jsonl")) (← IO.FS.readBinFile original))
    "Original mathematical assignment changed"
  let candidate ← scopedCandidate directory
  demand (!plans bound candidate) "Mathematical task candidate modified its governing planning artifacts"
  if get (get proof "publication") "kind" == .str "independent" then
    let steps := get (← load (directory ++ "/state.json")) "step_results"
    let pointer := get (get (get steps "prepare-mathematical-delivery-review") "output") "data"
    let (delivery, verdict) ← verdictFile (text (get pointer "directory")) (text (get pointer "request_sha256"))
    demand (get verdict "verdict" == .str "accepted" && get delivery "phase" == .str "delivery"
      && get delivery "run_id" == .str run && get delivery "binding" == bound && get delivery "candidate" == candidate)
      "Required mathematical delivery is not independently accepted"
    for (delivered, actual) in [("native-proof.ndjson", directory ++ "/solution.ndjson"),
        ("native-proof-check.json", directory ++ "/published-proof-check.json"),
        ("native-proof-check.log", directory ++ "/published-proof-check.log"),
        ("accepted-statement.json", prior ++ "/request.json"),
        ("accepted-statement-receipt.json", prior ++ "/receipt.json"), ("request.jsonl", directory ++ "/request.jsonl")] do
      demand (get (get delivery "files") delivered == .str (← fileDigest actual))
        ("Required delivery reviewed different mathematical evidence: " ++ delivered)
  emit (← checkCompletion run bound candidate (get proof "publication"))

def premises (run : String) : IO Unit := do
  let directory ← privateRun run
  let stated := rows (get (← load (directory ++ "/premises.json")) "premises")
  for entry in stated do
    demand (!blank (text (get entry "hypothesis"))) "Name the hypothesis of P that the premise supplies"
    if get entry "basis" == .str "citation" then
      let source ← IO.FS.readFile (← repoPath (text (get entry "source")))
      let quote := Driver.squeezed (text (get entry "quote"))
      demand (!blank (text (get entry "locator")) && !quote.isEmpty && within quote (Driver.squeezed source))
        ("The quoted statement is not in the cited source at " ++ text (get entry "locator"))
    else
      demand (get entry "basis" == .str "certificate") "A premise rests on a citation or on a certificate"
      let reproduced ← temporary fun scratch => do
        let target := scratch ++ "/out"
        let out ← IO.Process.output { cmd := "sh", args := (["-c", "out=$1; shift; exec \"$@\" > \"$out\"", "sh", target]
          ++ (rows (get entry "command")).map text).toArray }
        if out.exitCode != 0 then refused (strip out.stderr)
        fileDigest target
      demand (reproduced == text (get entry "sha256"))
        ("The certificate does not reproduce for " ++ text (get entry "hypothesis"))
  emit (Json.mkObj [("premises", toJson stated.length), ("sha256", .str (← fileDigest (directory ++ "/premises.json")))])

def reviewBind (directory : String) : IO Unit := do
  let record ← load (directory ++ "/request.json")
  reviewFiles directory record
  let selected ← applicablePolicies record
  IO.FS.writeFile (directory ++ "/policies.json") (encode (.arr selected.toArray))
  emit (Json.mkObj [("directory", .str directory), ("phase", get record "phase"),
    ("domain", get (get record "binding") "domain"), ("author_run", get record "run_id"),
    ("policies", .arr (selected.map fun policy => get policy "id").toArray)])

def reviewIssue (directory reviewer : String) : IO Unit := do
  let record ← load (directory ++ "/request.json")
  let digest ← fileDigest (directory ++ "/request.json")
  let verdict ← filedVerdict directory record
  IO.FS.writeFile (directory ++ "/verdict.json") (encode verdict)
  let payload := encode (verdict.setObjVal! "request_sha256" (.str digest))
  IO.FS.writeFile (directory ++ "/receipt.json") (encode (Json.mkObj [("payload", .str payload), ("review_run", .str reviewer)]))
  emit (Json.mkObj [("verdict", get verdict "verdict"), ("findings", toJson (rows (get verdict "findings")).length),
    ("request_sha256", .str digest)])

/-- The assessment of a causal request, with the verdict from the clerk's register. -/
def assessment (run request : System.FilePath) : IO Json := do
  let bound ← Investigation.read Investigation.causalRequest (request / "request.json")
  demand (get bound "run_id" == .str (Investigation.name run)) "The causal request belongs to a different investigation run"
  let receipt ← Investigation.read Investigation.reviewReceipt (request / "receipt.json")
  let verdict ← filedVerdict request.toString bound
  IO.ofExcept (Investigation.reviewed (Investigation.name run) (text (get receipt "review_run"))
    (← fileDigest (request / "request.json")) (text (get verdict "verdict")) bound)

def assess (run request : System.FilePath) : IO Unit := do
  let judged ← assessment run request
  Investigation.store (run / "assessment.json") judged
  IO.println judged.compress

/-- Refuses an assessment in the run that differs from what the clerk filed. -/
def assessed (run : System.FilePath) : IO Unit := do
  if ← (run / "assessment.json").pathExists then
    let stored ← load (run / "assessment.json").toString
    demand (stored == (← assessment run (run / "causal-request")))
      "assessment.json differs from the review that the clerk filed. Run flow investigation assess again"

def act : List String → IO Unit
  | "authorize" :: repository :: role :: unit :: feature :: domain :: authority :: rest => do
    demand (rest.length ≤ 2) "Unknown native review operation"
    IO.println (← authorize repository role unit feature domain authority (rest.getD 0 "") (rest.getD 1 ""))
  | ["capture", run] => capture run
  | ["freeze", run] => freeze run
  | ["check-plan"] => checkPlan
  | ["prepare", run, phase] => prepare run phase
  | ["consume", directory] => consume directory
  | ["published", directory] => published directory
  | ["complete", directory] => complete directory
  | ["premises", run] => premises run
  | ["review-bind", directory] => reviewBind directory
  | ["obtain", directory] => obtain directory
  | ["review-issue", directory, reviewer] => reviewIssue directory reviewer
  | ["assess", run, request] => assess run request
  | ["complete-mathematical", run] => completeMathematical run
  | _ => refused "Unknown native review operation"

def main (arguments : List String) : IO UInt32 := do
  try
    act arguments
    return 0
  catch problem =>
    if let some code := Stage.after "\x00" (toString problem) then return (code.toNat?.getD 1).toUInt32
    IO.eprintln problem
    return 1

end OpenMath.Review
