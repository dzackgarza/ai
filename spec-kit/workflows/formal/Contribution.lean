import Planning
import Judged
import RegisterDesk
import SpeckitBase
import Design
import Table

open Lean
open OpenMath.Wire

/-! The gates that accept a contribution or the documents that authorize it. The program computes what is
reviewed from the run, its files and the history. It reads the answer only from the clerk's register, so
the agent that did the work supplies neither the subject nor the verdict. -/

namespace OpenMath.Contribution

open OpenMath.Proof (refused)

def gates : List String := ["audit-contribution", "independent-review"]

/-- A gate that accepts documents, with the results that need an aligned review, the result that returns the
documents to their author, the gate after its loop where the author can go on with open findings, and the step after
the loop that reads the filed review again. -/
structure Documents where
  gate : String
  phase : String
  accepts : List String
  returns : String
  closes : Option String := none
  confirms : Option String := none

def documents : List Documents := [
  ⟨"review-product-design", "design", ["accepted"], "redesign", none, some "confirm-design-review"⟩,
  ⟨"review-specification", "spec", ["aligned", "aligned_replan"], "repair", none, some "confirm-specification-review"⟩,
  ⟨"review-plan", "plan", ["approve"], "repair", none, some "confirm-plan-review"⟩,
  ⟨"analyze", "analysis", ["consistent"], "repair", some "analysis-not-converged",
    some "confirm-analysis-review"⟩,
  ⟨"review-decomposition", "decomposition", ["accepted"], "repair", none,
    some "confirm-decomposition-review"⟩,
  ⟨"evaluate", "definition", ["complete"], "revise", none, none⟩]

def kindAt (gate : String) : Option Documents :=
  documents.find? fun kind => kind.gate == gate || kind.closes == some gate || kind.confirms == some gate

/-- The reviews after which the author can close a loop of documents that no review accepted. -/
def rounds : Nat := Clerk.documentLimit

/-- The run and the runs that it continues. -/
partial def runsOf (run : String) (seen : List String := []) : IO (List String) := do
  if seen.contains run || !(← Stage.isFile (Stage.runs / run / "state.json")) then return seen
  let earlier := text (get (get (← Stage.stateOf run) "inputs") "supersedes")
  if earlier.isEmpty then return seen ++ [run]
  runsOf earlier (seen ++ [run])

/-- Keep the complete native history. A merge without a trailer that integrates the tip of a run
also contributes its conflict resolutions. Its first parent is the independent receiving branch. -/
private def history (runs log : List String) : List String × Bool := Id.run do
  let rows := log.map (·.splitOn "|")
  let named := rows.filterMap fun row => match row with
    | [commit, run, _] => if runs.contains run then some commit else none
    | _ => none
  let covered := rows.filterMap fun row => match row with
    | [commit, run, parents] =>
      let integrates := run.isEmpty && ((parents.splitOn " ").drop 1).any named.contains
      if runs.contains run || integrates then some commit else none
    | _ => none
  return (covered, covered != named)

private def trial := ["start|prior|base", "other|elsewhere|base", "tip|run|start",
  "merge||other tip", "follow||merge", "unrelated||tip other", "assigned|elsewhere|other tip"]

#guard history ["run", "prior"] trial == (["start", "tip", "merge"], true)
#guard history ["prior"] trial == (["start"], false)
#guard history ["absent"] trial == ([], false)

/-- Send the full list when Git trailers alone miss an integration or the repository does not use
native delivery. The clerk checks every listed commit against the published history. -/
private def commitsOf (runs range : List String) : IO (List String × Bool) := do
  if (← Stage.destination).isNone then
    let some first := runs.getLast? | return ([], false)
    let started := text (get (← Stage.stateOf first) "created_at")
    return (Stage.outputLines (← Stage.git (["rev-list", "--reverse", s!"--since={started}"] ++ range)), true)
  let log ← Stage.git (["log", "--reverse",
    "--format=%H|%(trailers:key=Spec-Kit-Run,valueonly,separator=%x2C)|%P"] ++ range)
  return history runs (Stage.outputLines log)

def locator (value : String) : String :=
  match Speckit.issueOf value with
  | some (slug, number) => s!"https://github.com/{slug}/issues/{number}"
  | none => value

/-- Starting an exact unit replaces the issue in work_unit by feature:tasks. The
published issue still belongs to the review, alongside the precise scope. -/
private def sources (identity place plan issue : String) (divided : String := "") : List String :=
  ([locator identity, divided, place, locator plan, locator issue].filter (!blank ·)).eraseDups

#guard sources "specs/001:T001" "specs/001:T001" "" "owner/project#3" ==
  ["specs/001:T001", "https://github.com/owner/project/issues/3"]
#guard sources "owner/project#3" "specs/001" "owner/project#3" "" ==
  ["https://github.com/owner/project/issues/3", "specs/001"]

private def needsCommissionIssue (claim : Stage.Claim) : Bool :=
  claim.workflow == "owner-sdd" && (Speckit.issueOf claim.identity).isNone

#guard needsCommissionIssue
  ⟨"owner-sdd", "design:specs/002-task-bound-commits:expired-lease", none, [], none⟩
#guard needsCommissionIssue ⟨"owner-sdd", "specs/001:T001", some "specs/001", ["T001"], none⟩
#guard !needsCommissionIssue ⟨"owner-sdd", "owner/project#3", none, [], none⟩
#guard !needsCommissionIssue ⟨"review", "review:fixture", none, [], none⟩

private def authority (claim : Stage.Claim) (state : Json) (place : String) (divided : String := "") : IO Json := do
  let plan := text (get (get state "inputs") "plan_authority")
  let issue ← if needsCommissionIssue claim then do
      let found ← Stage.findMatching true claim
      pure (text (get (get (found.closed.getD .null) "commission") "issue"))
    else pure ""
  return toJson (sources claim.identity place plan issue divided)

/-- A document in the directory of a run is private. It leaves this host for the reviewer, so it does not carry
the words of the request. -/
def ownWords (run name content : String) : IO Unit := do
  let request := Stage.runs / run / "request.jsonl"
  if !(← Stage.isFile request) then return
  for line in (← Records.requestText request).splitOn "\n" do
    let words := line.trimAscii.toString
    if words.length ≥ 60 && words.contains ' ' && ((content.splitOn words).length > 1 ||
        (Json.parse content).toOption.any (fun j => (Planning.statements j).any (within words))) then
      refused (s!"{name} repeats a line of request.jsonl: \"{(words.take 40).toString}\". The reviewed text leaves "
        ++ "this host, and request.jsonl can hold private words of the owner. State the goal in your own words.")

/-- The run whose work a decomposition divides, which holds the request and the report of the implementer. -/
def dividedBy (run : String) : IO String := do
  return text (get (get (← Stage.stateOf run) "inputs") "parent_run")

/-- The division of a unit and the report of the agent that did not land it. -/
def division (run : String) : IO (List (String × String)) := do
  let parent ← dividedBy run
  let tasks := text (get (get (← Stage.stateOf run) "inputs") "task_ids")
  let report := s!"too-large-{if tasks.isEmpty then "unit" else tasks}.json"
  let mut found : List (String × String) := []
  for (name, path) in [("decomposition.json", Stage.runs / run / "decomposition.json"),
      ("too-large.json", Stage.runs / parent / report)] do
    if !(← Stage.isFile path) then refused s!"{path} is missing. The review of a decomposition reads it."
    let content ← IO.FS.readFile path
    let raw ← IO.ofExcept (Json.parse content)
    discard <| IO.ofExcept raw.getObj?
    if name == "decomposition.json" then
      let proposal ← IO.ofExcept (Tasks.Division.parse raw)
      let step := get (get (← Stage.stateOf run) "step_results") "plan-decomposition"
      unless get (get step "output") "choice" == .str proposal.outcome do
        refused "The planner's choice and proposal disagree"
    ownWords parent name content
    found := found ++ [(name, content)]
  return found

/-- The checkout whose workflow definitions every run on this host uses. -/
def library : IO String := do return (← Design.home) ++ "/ai"

/-- The definition that the run installed. -/
def definitionName (run : String) : IO String := do
  return text (get (get (get (get (get (← Stage.stateOf run) "step_results") "installed") "output") "data") "name")

/-- A definition as it stands in that checkout and as it stood when the work began, the questions of the laws as
the run read them before the plan, the rows that the build computes for the definition from the conduct
that its author declared, and what the author's plan says of the bound decision. The run records each of them from a
program, so its author states nothing here. The plan and the feature stay out: their repository can be private. -/
def definition (run : String) : IO (List (String × String)) := do
  let state ← Stage.stateOf run
  let data := fun step => get (get (get (get state "step_results") step) "output") "data"
  let name ← definitionName run
  let place ← Design.definitionOf name
  if name.isEmpty || !(← Stage.isFile place) then refused s!"Run {run} has no installed definition. The review reads it."
  let root ← library
  let git := fun arguments => Design.git (#["-C", root] ++ arguments)
  let path := s!"spec-kit/workflows/{name}.yml"
  let started := text (get (← Stage.stateOf ((← runsOf run).getLastD run)) "created_at")
  let earlier := (← git #["rev-list", "-1", s!"--before={started}", "HEAD"]).trimAscii.toString
  let before ← if earlier.isEmpty || blank (← git #["ls-tree", "--name-only", earlier, "--", path]) then pure []
    else (fun content => [("before.yml", content)]) <$> git #["show", s!"{earlier}:{path}"]
  let list := (← IO.FS.readFile (root ++ "/spec-kit/workflows/breaches.tsv")).splitOn "\n"
  let listed := list.zipIdx.filterMap fun (line, index) =>
    if index == 0 || (line.splitOn "\t")[1]? == some name then some line else none
  let plan := Json.mkObj (("route", get (get (get (get state "step_results") "plan") "output") "choice")
    :: ["name", "decision", "before", "shortcut", "refused_by", "not_done", "standard"].map
      fun key => (key, get (data "proposal") key))
  for key in ["shortcut", "standard"] do ownWords run "work.json" (text (get (data "proposal") key))
  let questions := get (data "authority") "questions"
  let laws := root ++ "/docs/workflow-laws.md"
  unless get questions "sha256" == .str (← Orchestrator.fileDigest laws) do
    refused s!"Run {run} needs the current workflow laws before review."
  return before ++ [("after.yml", ← IO.FS.readFile place), ("standard.json", (questions.setObjVal! "path" (.str "docs/workflow-laws.md")).pretty ++ "\n"), ("breaches.tsv", "\n".intercalate listed ++ "\n"), ("design.json", plan.pretty ++ "\n")]

/-- A run that starts at the analysis writes no specification, plan, checklist and tasks, and no reviewer reads them
before the analysis. Only the author says that these documents are current, so the reviewer of the analysis gets this
statement with them. -/
def startAtAnalysis (run : String) : IO (List (String × String)) := do
  let results := get (← Stage.stateOf run) "step_results"
  if get (get (get results "intake") "output") "choice" != .str "analyze" then return []
  let place := Stage.runs / run / "intake.json"
  let seen ← if ← Stage.isFile place then IO.ofExcept (Json.parse (← IO.FS.readFile place)) else pure Json.null
  let content := (Json.mkObj [("entry", .str "analysis"), ("intake", seen)]).pretty
  ownWords run "run-start.json" content
  return [("run-start.json", content)]

def filesOf (run phase : String) (feature : Option String) : IO (List (String × String)) := do
  if phase == "definition" then return ← definition run
  let design := Stage.runs / run / "product.json"
  let mut found ← if phase == "decomposition" then division run else pure []
  if ← Stage.isFile design then
    let content := (← Product.load run).record.review.pretty
    ownWords run "product.json" content
    found := found ++ [("product.json", content)]
  if phase == "analysis" then found := found ++ (← startAtAnalysis run)
  if phase != "design" then
    if let some directory := feature then
      let names := Stage.outputLines (← Stage.git ["ls-files", "--cached", "--others", "--exclude-standard", "--",
        directory ++ "/*.json"])
      for name in names.eraseDups do
        let some path := Stage.after (directory ++ "/") name | continue
        if ← Stage.isFile name then
          let content ← IO.FS.readFile name
          let _ ← IO.ofExcept (Json.parse content)
          ownWords run name content
          found := found ++ [(path.replace "/" "__", content)]
  if found.isEmpty then
    refused s!"Run {run} has no product.json and no document of a feature. Write the document first."
  return found

/-- The review that a gate asks for: documents at a gate of documents, the contribution at any other gate where the
clerk has the work reviewed, and none at any other gate. A gate inside a loop carries the name of the loop and a
count. A step that commits or pushes for a gate asks for what the gate asks for, because a push after a later commit
needs the review of the present contribution. -/
def asksFor (gate : String) : Option String :=
  let parts := (gate.splitOn ":").map Stage.suffix
  ((parts.findSome? kindAt).map (·.phase)).orElse fun _ =>
    if parts.any (Table.clerkReviews.flatMap (·.2)).contains then some "contribution" else none

#guard asksFor "design-specification-loop:review-product-design:1" == some "design"
#guard asksFor "analyze" == some "analysis"
#guard asksFor "audit-contribution" == some "contribution"
#guard asksFor "independent-review" == some "contribution"
#guard asksFor "design-specification-loop:proposed-design:1" == none
#guard asksFor "execute" == none
#guard asksFor "git-push-audit-contribution" == some "contribution"
#guard asksFor "git-push-execute" == none

/-- The review that the pending gate of the run asks for. At a gate that asks for none, nothing is filed. -/
def phaseOf (run : String) : IO String := do
  let gate := text (get (← Stage.stateOf run) "current_step_id")
  let some phase := asksFor gate
    | refused (s!"Run {run} waits at {gate}. That gate asks for no review, so nothing is filed. "
        ++ s!"speckit-flow next {run} shows what the gate asks.")
  return phase

structure Asked where
  subject : Json
  files : List (String × String) := []

def documentsAsked (run phase : String) : IO Asked := do
  let state ← Stage.stateOf run
  let claim ← Stage.runContext run state
  let remote := (← Stage.destination).getD "origin"
  let shared := phase == "definition"
  let repository := Stage.remoteSlug (← if shared then Design.git #["-C", ← library, "remote", "get-url", "--push", "origin"]
    else Stage.git ["remote", "get-url", "--push", remote])
  let files ← filesOf run phase claim.feature
  if phase == "plan" && claim.workflow == "owner-sdd" then
    discard <| Planning.inspect run files ["check"] (text (Stage.route state))
  if claim.workflow == "owner-sdd" then
    if let some page := Planning.Evidence.atReview (text (Stage.route state)) phase then
      discard <| Planning.Evidence.inspect page run files ["check"]
  let owner ← if phase == "decomposition" then dividedBy run else pure run
  let request := Stage.runs / owner / "request.jsonl"
  let divided ← if owner == run then pure "" else (locator ·.identity) <$> (Stage.stateOf owner >>= Stage.runContext owner)
  let digest ← if ← Stage.isFile request then pure (Json.str (← Orchestrator.fileDigest request)) else pure .null
  let stated ← if shared then pure (toJson ["docs/workflow-laws.md"])
    else authority claim state (claim.feature.getD "") divided
  let subject := Json.mkObj [("phase", .str phase), ("repository", .str repository), ("runs", toJson (← runsOf run)),
    ("unit", .str claim.identity), ("revision", .null), ("commits", .null),
    ("authority", stated), ("policies", .arr #[]), ("request", digest),
    ("files", Json.mkObj (← files.mapM fun (name, content) => do return (name, Json.str (← Orchestrator.sha256 content)))),
    ("withheld", toJson (if digest == .null then [] else ["request.jsonl"]))]
  return { subject, files }

def subject (run : String) : IO Json := do
  let state ← Stage.stateOf run
  let claim ← Stage.runContext run state
  let runs ← runsOf run
  let named ← Stage.destination
  let remote := named.getD "origin"
  let repository := Stage.remoteSlug (← Stage.git ["remote", "get-url", "--push", remote])
  let (commits, listCommits) ← commitsOf runs ["HEAD"]
  let request := Stage.runs / run / "request.jsonl"
  let digest ← if ← Stage.isFile request then pure (Json.str (← Orchestrator.fileDigest request)) else pure .null
  let tasks := if claim.tasks.isEmpty then "" else ":" ++ ",".intercalate claim.tasks
  let place := (claim.feature.map (· ++ tasks)).getD ""
  let stated ← authority claim state place
  let revision ← if commits.isEmpty then pure Json.null else pure (.str (← Stage.git ["rev-parse", "HEAD"]))
  return Json.mkObj [("phase", "contribution"), ("repository", .str repository), ("runs", toJson runs),
    ("unit", .str claim.identity), ("revision", revision),
    ("commits", if listCommits && !commits.isEmpty then toJson commits else .null),
    ("authority", stated), ("policies", .arr #[]), ("request", digest),
    ("files", Json.mkObj []), ("withheld", toJson (if digest == .null then [] else ["request.jsonl"]))]

/-- The contribution of a run is its commits. A run without a commit has none that a reviewer can read. -/
def contribution (run : String) : IO Json := do
  let asked ← subject run
  if get asked "revision" == .null then
    refused (s!"No commit names run {run} in its Spec-Kit-Run trailer, so the run has no contribution to review. "
      ++ "Select tasks_appended and commit the work in execute, or record with speckit-flow block why the run "
      ++ "delivers no commit.")
  return asked

def settled (asked : Json) : List Json := ["phase", "repository", "runs", "unit", "request"].map (get asked)

/-- A correction can come from another run. Both readers must see the new evidence. -/
private def evidenceChanged (answer : Json) (paths : List String) : Bool :=
  (rows (get answer "answer")).any fun review =>
    ["requirements", "findings", "earlier"].any fun field =>
      (rows (get review field)).any fun item => paths.contains (text (get item "path"))

private def citations := json% {"answer": [
  {"requirements": [{"path": "src/Check.lean"}]},
  {"findings": [{"path": "specs/unit/plan.json"}], "earlier": [{"path": "proof.txt"}]}]}

#guard evidenceChanged citations ["specs/unit/plan.json"]
#guard evidenceChanged citations ["src/Check.lean"]
#guard evidenceChanged citations ["proof.txt"]
#guard !evidenceChanged citations ["other/plan.json"]
#guard !evidenceChanged citations []

/-- Reuse a review across unrelated commits only while the work and its cited evidence stand. -/
def standing (asked : Json) : IO (Option (Json × Json)) := do
  let register ← Clerk.readRegister
  let runs := (rows (get asked "runs")).map text
  for entry in register.reverse do
    if get entry "form" != .str "request" || settled (get entry "subject") != settled asked then continue
    let some answer := Clerk.reviewOf register entry | continue
    if Clerk.dismissed register entry then return none
    match get (get entry "subject") "revision", get asked "revision" with
    | .null, .null => return some (entry, answer)
    | .str reviewed, .str current =>
      if !(← Stage.ancestor reviewed current) then continue
      if get asked "commits" != .null && get asked "commits" != get (get entry "facts") "commits" then return none
      if !(← commitsOf runs [s!"{reviewed}..{current}"]).1.isEmpty then return none
      if reviewed != current then
        let changed ← Stage.git ["diff", "--name-only", "--no-renames", "-z", reviewed, current, "--"]
        if evidenceChanged answer (Stage.parts changed) then return none
      return some (entry, answer)
    | _, _ => continue
  return none

def judgedPages : String := "spec-kit/workflows/definition-reviews"

/-- The reviews of definitions that the pages of a directory hold. A page is the request and its reviews, each with
the signature of the clerk, so a page that anybody else wrote or changed is refused. -/
def judgements (directory : System.FilePath) : IO (List Laws.FiledReview) := do
  if !(← directory.isDir) then return []
  let trust ← Clerk.trusted.get
  let names := ((← directory.readDir).toList.map (·.fileName)).mergeSort fun a b => !Decidable.decide (b < a)
  names.mapM fun (name : String) => do
    let entries ← (rows (← Orchestrator.load (directory / name))).mapM fun page => do
      try Clerk.opened trust page catch problem => refused s!"{directory / name} is no review: {problem}"
    let request := entries.headD .null
    let subject := get request "subject"
    let outcome := (Clerk.reviewOf entries request).map (get · "outcome")
    if get subject "phase" != .str "definition" || outcome != some (.str "aligned") then
      refused s!"{directory / name} holds no accepted review of a workflow definition."
    let read := fun file => text (get (get subject "files") file)
    return { text := read "after.yml", rows := read "breaches.tsv", number := Clerk.natural (get request "number") }

def matchingDocuments (register : List Json) (asked : Json) : Option (Json × Json) := do
  let entry ← Clerk.requestOf register asked
  guard (!Clerk.dismissed register entry)
  return (entry, ← Clerk.reviewOf register entry)

def standingDocuments (asked : Json) : IO (Option (Json × Json)) := do
  return matchingDocuments (← Clerk.readRegister) asked

/-- Copies the accepted review of the definition of this run, as the clerk signed it, to the place where the build
reads it. -/
def publishDefinition (run : String) : IO Unit := do
  let asked ← documentsAsked run "definition"
  let accepted := (← standingDocuments asked.subject).filter fun (_, answer) => get answer "outcome" == .str "aligned"
  let some (request, answer) := accepted
    | refused "The register has no accepted review of the present definition. 'speckit-flow review' asks for one."
  let trust ← Clerk.trusted.get
  let pages ← Clerk.withRegister trust fun snapshot =>
    (get request "number" :: rows (get answer "reviews")).mapM fun number => do
      let path := (snapshot.register / "entries" / Clerk.entryName (Clerk.natural number)).toString
      return Clerk.carried (← IO.FS.readFile path) (← IO.FS.readFile (path ++ ".asc"))
  let directory : System.FilePath := (← library) ++ "/" ++ judgedPages
  IO.FS.createDirAll directory
  let place := directory / s!"{← definitionName run}.json"
  IO.FS.writeFile place ((toJson pages).pretty ++ "\n")
  discard <| judgements directory
  IO.println place

/-- A third adverse decision obliges the later review to settle the findings. The author
    cannot start another round or substitute an earlier approval. -/
def documentExits (kind : Documents) (finished : Nat) (adverse : Bool) : List String :=
  if adverse then
    if Clerk.directReview kind.phase && rounds ≤ finished then ["not_converged"] else [kind.returns]
  else kind.accepts

theorem adverse_exit_forced (kind : Documents) (direct : Clerk.directReview kind.phase = true)
    {finished : Nat} (limit : rounds ≤ finished) :
    documentExits kind finished true = ["not_converged"] := by
  simp [documentExits, direct, limit]

/-- Use the newest adverse decision at the limit even when the author has since corrected
    the text. An approval always requires the present text. -/
def documentHistory (register : List Json) (asked : Json) : Nat × Option (Json × Json) :=
  if !Clerk.directReview (text (get asked "phase")) then (0, none) else
  let finished := (Clerk.documentRequests register asked).filterMap fun entry =>
    (Clerk.reviewOf register entry).map ((entry, ·))
  let last := finished.getLast?.filter fun pair => get pair.2 "outcome" == .str "adverse"
  (finished.length, if rounds ≤ finished.length then last else none)

private def documentDecision (run : String) (register : List Json) (asked : Json)
    (matching : List Json → Json → Option (Json × Json)) : IO (Nat × Option (Json × Json)) := do
  let (count, closing) := documentHistory register asked
  let current := closing <|> matching register asked
  if current.isSome || get asked "phase" != .str "design" then return (count, current)
  let some latest := (Clerk.documentRequests register asked).getLast? | return (count, none)
  let subject := get latest "subject"
  unless get subject "withheld" == toJson ["request.md"] do return (count, none)
  let request := Stage.runs / run / "request.md"
  let design := Stage.runs / run / "product-design.md"
  unless (← Stage.isFile request) && (← Stage.isFile design) do return (count, none)
  let markdown := (← Product.load run).record.document
  unless markdown == (← IO.FS.readFile design) do return (count, none)
  let legacy := asked.mergeObj (Json.mkObj [
    ("request", .str (← Orchestrator.fileDigest request)), ("withheld", toJson ["request.md"]),
    ("files", Json.mkObj [("product-design.md", .str (← Orchestrator.sha256 markdown))])])
  let accepted := (matching register legacy).filter fun (entry, answer) =>
    entry == latest && get answer "outcome" == .str "aligned"
  return (count, accepted)

def reportDocuments (run : String) (kind : Documents) (asked : Json) : IO (Option Json) := do
  let register ← Clerk.readRegister
  let (count, decision) ← documentDecision run register asked matchingDocuments
  let some (entry, answer) := decision
    | do
      if count ≥ rounds then refused "The last review was aligned. Restore the reviewed text."
      return none
  let words := " or ".intercalate (documentExits kind count (get answer "outcome" == .str "adverse"))
  return some <| Json.mkObj [("request", get entry "number"), ("reviews", get answer "reviews"), ("outcome", get answer "outcome"),
    ("answer", get answer "answer"), ("unverified", get answer "unverified"), ("next", .str s!"speckit-flow advance {run} OCCURRENCE {words}")]

def reviewDocuments (run : String) (kind : Documents) : IO Json := do
  let asked ← documentsAsked run kind.phase
  if let some report ← reportDocuments run kind asked.subject then return report
  Clerk.obtain (Json.mkObj [("subject", asked.subject),
    ("files", Json.mkObj (asked.files.map fun (name, content) => (name, Json.str content)))]) s!"speckit-flow review {run}"
  match ← reportDocuments run kind asked.subject with
  | some report => return report
  | none => refused "The register holds no review of these documents. Run the command again."

/-- The verdicts on documents of this phase in the present run. -/
def verdictsOn (run phase : String) : IO Nat := do
  let register ← Clerk.readRegister
  return (register.filter fun entry => get entry "form" == .str "request"
    && get (get entry "subject") "phase" == .str phase && (rows (get (get entry "subject") "runs")).contains (.str run)
    && (Clerk.reviewOf register entry).isSome).length

/-- The newest finished review of the same documents for the same work. The gate for the design comes before the run
has a feature, and a later request names that feature in its authority, so the authority is left out here. -/
def matchingText (register : List Json) (asked : Json) : Option (Json × Json) :=
  register.reverse.findSome? fun entry =>
    let subject := get entry "subject"
    if get entry "form" == .str "request" && settled subject == settled asked
        && get subject "files" == get asked "files" && !Clerk.dismissed register entry then
      (Clerk.reviewOf register entry).map ((entry, ·))
    else none

def standingText (asked : Json) : IO (Option (Json × Json)) := do
  return matchingText (← Clerk.readRegister) asked

/-- A submitted result is a claim about the register. Check it before writing the gate input. -/
def requireDocuments (run : String) (kind : Documents) (result : String)
    (matching : List Json → Json → Option (Json × Json) := matchingDocuments) : IO Unit := do
  if !Clerk.directReview kind.phase && result == kind.returns then return
  let asked := (← documentsAsked run kind.phase).subject
  let register ← Clerk.readRegister
  let (count, decision) ← documentDecision run register asked matching
  if let some (entry, answer) := decision then
    let adverse := get answer "outcome" == .str "adverse"
    let exits := documentExits kind count adverse
    if exits.contains result then return
    if adverse then
      refused s!"The review of request {(get entry "number").compress} was adverse. The register requires {exits}."
    refused s!"The review was aligned. The register requires {exits}."
  if result == "not_converged" then
    refused s!"The register has {count} finished reviews. not_converged needs {rounds} and a final adverse decision."
  if count ≥ rounds then refused "The register has no review of the present documents. Restore the aligned text."
  if result == kind.returns && Clerk.canRequestDocument register asked then return
  refused s!"The register has no review of the present documents. Run speckit-flow review {run}."

/-- Going on with open findings needs the reviews that show them, or an aligned review after the last correction. -/
def requireClosed (run : String) (kind : Documents)
    (standing : Json → IO (Option (Json × Json)) := standingDocuments) : IO Unit := do
  let found ← standing (← documentsAsked run kind.phase).subject
  if (found.map fun (_, answer) => get answer "outcome") == some (.str "aligned") then return
  let answers := get (← Stage.stateOf run) "step_results"
  if get (get (get answers "authorization") "output") "choice" == .str "plan_only"
      && !(Clerk.judgedAgain (.str "analysis")).contains kind.phase then
    refused (s!"This run ends with its plan, so no later review reads the open findings. Correct them and request the "
      ++ s!"review again with speckit-flow review {run}, or end the run as not complete with speckit-flow block.")
  let filed ← verdictsOn run kind.phase
  if filed < rounds then
    refused (s!"The register has {filed} finished reviews of this kind for the run and no aligned review of the present "
      ++ s!"documents. Request it with speckit-flow review {run}, correct its holding findings and request it again. "
      ++ s!"continue needs an aligned review or {rounds} finished ones.")

/-- The documents that this run passed at its gate are still the text that the filed review read, and HEAD holds that
text. The gate asked for the review before the run went on; here the loop has ended, and the next step reads the
documents. At a refusal the run stands at the step `kind.confirms`, so `speckit-flow review` asks for a review of the
present text. -/
def confirmed (run : String) (kind : Documents) : IO Json := do
  let state ← Stage.stateOf run
  let choice := fun (step : String) =>
    Stage.filled (text (get (get (get (get state "step_results") step) "output") "choice"))
  let some chosen := choice kind.gate | refused s!"Run {run} has not passed {kind.gate}."
  let closed := kind.closes.bind choice
  try
    if chosen == kind.returns && closed.isSome then requireClosed run kind standingText
    else requireDocuments run kind chosen matchingText
  catch problem => refused (s!"{problem}\nThe run has passed the gate, so no result can be selected here. Restore the "
    ++ s!"text that the review accepted, or request the review of the present text with speckit-flow review {run}. "
    ++ s!"Then run speckit-flow resume {run}.")
  if !["design", "decomposition"].contains kind.phase then
    if let some directory := (← Stage.runContext run state).feature then
      let changed := (Stage.outputLines (← Stage.git ["status", "--porcelain", "--untracked-files=all", "--", directory ++ "/*.json"]))
      if !changed.isEmpty then
        refused ("HEAD does not hold the reviewed text of these documents. Commit the corrected text, or restore the committed text, and request its "
          ++ s!"review with speckit-flow review {run}, then run speckit-flow resume {run}.\n" ++ "\n".intercalate changed)
  return Json.mkObj [("gate", .str kind.gate), ("choice", .str (closed.getD chosen))]

/-- The tasks are written from the division that a review accepted. -/
def requireDivision (run : String) : IO Unit := do
  let register ← Clerk.readRegister
  let reviewed := register.reverse.find? fun entry => get entry "form" == .str "request"
    && get (get entry "subject") "phase" == .str "decomposition"
    && (rows (get (get entry "subject") "runs")).contains (.str run) && (Clerk.reviewOf register entry).isSome
  let present ← Orchestrator.fileDigest (Stage.runs / run / "decomposition.json")
  let holds := reviewed.any fun entry =>
    ((Clerk.reviewOf register entry).map (get · "outcome")) == some (.str "aligned")
      && get (get (get entry "subject") "files") "decomposition.json" == .str present
  if !holds then
    refused ("decomposition.json is not the text that the review accepted. Restore that text, or record with "
      ++ "speckit-flow block why the division has to change.")

def report (run : String) (entry answer : Json) : Json :=
  let aligned := get answer "outcome" == .str "aligned"
  Json.mkObj [("request", get entry "number"), ("reviews", get answer "reviews"), ("outcome", get answer "outcome"),
    ("answer", get answer "answer"), ("unverified", get answer "unverified"),
    ("next", .str (if aligned then s!"speckit-flow advance {run} OCCURRENCE aligned"
      else s!"speckit-flow advance {run} OCCURRENCE tasks_appended, then correct the holding findings in execute"))]

/-- The command that requests the review of a run and shows the filed answer. -/
def review (run : String) : IO Json := do
  let phase ← phaseOf run
  if let some kind := documents.find? (·.phase == phase) then return ← reviewDocuments run kind
  let asked ← contribution run
  if let some (entry, answer) ← standing asked then return report run entry answer
  Clerk.obtain (Json.mkObj [("subject", asked), ("files", Json.mkObj [])]) s!"speckit-flow review {run}"
  match ← standing asked with
  | some (entry, answer) => return report run entry answer
  | none => refused "The review is filed for a revision that this checkout no longer has. Request it again."

/-- What `aligned` needs. No other result of the gate needs anything. -/
def require (run : String) : IO Unit := do
  let asked ← contribution run
  let some (entry, answer) ← standing asked
    | refused (s!"The register has no review of the present contribution. Request it with speckit-flow review {run}. "
        ++ "tasks_appended and block need no review.")
  if get answer "outcome" != .str "aligned" then
    refused (s!"The review of request {(get entry "number").compress} was adverse. Select tasks_appended and correct "
      ++ "its holding findings, or record why the work stops with speckit-flow block.")
  let changed := (← Stage.quietly ["diff", "--cached", "--quiet"]).exitCode
  if changed != 0 || (← Stage.isFile (Stage.runs / run / "commit-paths.json")) then
    refused ("The index or commit-paths.json holds a change that the reviewer did not read. Select tasks_appended to "
      ++ "commit it in execute, or unstage it.")

/-- The publication after an accepting gate asks the register again. The recorded choice of the gate is a
file in the checkout of the author. -/
def publication : IO Unit := do
  let step := Stage.suffix ((← IO.getEnv "SPECKIT_GIT_STEP").getD "")
  if gates.contains step then
    IO.Process.setCurrentDir (← Stage.git ["rev-parse", "--show-toplevel"])
    let run := (← IO.getEnv "SPECKIT_GIT_RUN").getD ""
    let choice := get (get (get (get (← Stage.stateOf run) "step_results") step) "output") "choice"
    if choice == .str "aligned" then require run

end OpenMath.Contribution
