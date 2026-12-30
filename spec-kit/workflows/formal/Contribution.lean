import RegisterDesk
import SpeckitBase

open Lean
open OpenMath.Wire

/-! The gates that accept a contribution or the documents that authorize it. The program computes what is
reviewed from the run, its files and the history. It reads the answer only from the clerk's register, so
the agent that did the work supplies neither the subject nor the verdict. -/

namespace OpenMath.Contribution

open OpenMath.Proof (refused)

def gates : List String := ["audit-contribution", "independent-review"]

/-- A gate that accepts documents, with the results that need an aligned review and the result that
returns the documents to their author. -/
structure Documents where
  gate : String
  phase : String
  accepts : List String
  returns : String

def documents : List Documents := [
  ⟨"review-product-design", "design", ["accepted"], "redesign"⟩,
  ⟨"review-specification", "spec", ["aligned", "aligned_replan"], "repair"⟩,
  ⟨"review-plan", "plan", ["approve"], "repair"⟩]

/-- The reviews after which the author can close a loop of documents that no review accepted. -/
def rounds : Nat := 3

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
private def sources (identity place plan issue : String) : List String :=
  ([locator identity, place, locator plan, locator issue].filter (!blank ·)).eraseDups

#guard sources "specs/001:T001" "specs/001:T001" "" "owner/project#3" ==
  ["specs/001:T001", "https://github.com/owner/project/issues/3"]
#guard sources "owner/project#3" "specs/001" "owner/project#3" "" ==
  ["https://github.com/owner/project/issues/3", "specs/001"]

private def authority (claim : Stage.Claim) (state : Json) (place : String) : IO Json := do
  let plan := text (get (get state "inputs") "plan_authority")
  let issue ← if claim.workflow == "owner-sdd" && !claim.tasks.isEmpty && (Speckit.issueOf claim.identity).isNone then do
      let found ← Stage.findMatching false claim
      pure (text (get (get (found.closed.getD .null) "commission") "issue"))
    else pure ""
  return toJson (sources claim.identity place plan issue)

/-- The design is a private file of the run. It leaves this host for the reviewer, so it does not carry the
words of the request. -/
def ownWords (run design : String) : IO Unit := do
  let request := Stage.runs / run / "request.md"
  if !(← Stage.isFile request) then return
  for line in (← IO.FS.readFile request).splitOn "\n" do
    let words := line.trimAscii.toString
    if words.length ≥ 60 && words.contains ' ' && (design.splitOn words).length > 1 then
      refused (s!"product-design.md repeats a line of request.md: \"{(words.take 40).toString}\". The reviewed text leaves "
        ++ "this host, and request.md can hold private words of the owner. State the goal in your own words.")

/-- The documents of a review: the design of the run and, after the design, each text of its feature. A
name in the request has no directory, so `a/b.md` becomes `a__b.md`. -/
def filesOf (run phase : String) (feature : Option String) : IO (List (String × String)) := do
  let design := Stage.runs / run / "product-design.md"
  let mut found : List (String × String) := []
  if ← Stage.isFile design then
    let content ← IO.FS.readFile design
    ownWords run content
    found := [("product-design.md", content)]
  if phase != "design" then
    if let some directory := feature then
      let names := Stage.outputLines (← Stage.git ["ls-files", "--cached", "--others", "--exclude-standard", "--",
        directory ++ "/*.md", directory ++ "/plan.json"])
      for name in names.eraseDups do
        let some path := Stage.after (directory ++ "/") name | continue
        if ← Stage.isFile name then found := found ++ [(path.replace "/" "__", ← IO.FS.readFile name)]
  if found.isEmpty then
    refused s!"Run {run} has no product-design.md and no document of a feature. Write the document first."
  return found

/-- The review that the pending gate of the run asks for. -/
def phaseOf (run : String) : IO String := do
  let gate := text (get (← Stage.stateOf run) "current_step_id")
  return ((documents.find? fun kind => (gate.splitOn ":").contains kind.gate).map (·.phase)).getD "contribution"

structure Asked where
  subject : Json
  files : List (String × String) := []

def documentsAsked (run phase : String) : IO Asked := do
  let state ← Stage.stateOf run
  let claim ← Stage.runContext run state
  let remote := (← Stage.destination).getD "origin"
  let repository := Stage.remoteSlug (← Stage.git ["remote", "get-url", "--push", remote])
  let files ← filesOf run phase claim.feature
  let request := Stage.runs / run / "request.md"
  let digest ← if ← Stage.isFile request then pure (Json.str (← Orchestrator.fileDigest request)) else pure .null
  let stated ← authority claim state (claim.feature.getD "")
  let subject := Json.mkObj [("phase", .str phase), ("repository", .str repository), ("runs", toJson (← runsOf run)),
    ("unit", .str claim.identity), ("revision", .null), ("commits", .null),
    ("authority", stated), ("policies", .arr #[]), ("request", digest),
    ("files", Json.mkObj (← files.mapM fun (name, content) => do return (name, Json.str (← Orchestrator.sha256 content)))),
    ("withheld", toJson (if digest == .null then [] else ["request.md"]))]
  return { subject, files }

def subject (run : String) : IO Json := do
  let state ← Stage.stateOf run
  let claim ← Stage.runContext run state
  let runs ← runsOf run
  let named ← Stage.destination
  let remote := named.getD "origin"
  let repository := Stage.remoteSlug (← Stage.git ["remote", "get-url", "--push", remote])
  let (commits, listCommits) ← commitsOf runs ["HEAD"]
  let request := Stage.runs / run / "request.md"
  let digest ← if ← Stage.isFile request then pure (Json.str (← Orchestrator.fileDigest request)) else pure .null
  let tasks := if claim.tasks.isEmpty then "" else ":" ++ ",".intercalate claim.tasks
  let place := (claim.feature.map (· ++ tasks)).getD ""
  let stated ← authority claim state place
  let revision ← if commits.isEmpty then pure Json.null else pure (.str (← Stage.git ["rev-parse", "HEAD"]))
  return Json.mkObj [("phase", "contribution"), ("repository", .str repository), ("runs", toJson runs),
    ("unit", .str claim.identity), ("revision", revision),
    ("commits", if listCommits && !commits.isEmpty then toJson commits else .null),
    ("authority", stated), ("policies", .arr #[]), ("request", digest),
    ("files", Json.mkObj []), ("withheld", toJson (if digest == .null then [] else ["request.md"]))]

def settled (asked : Json) : List Json := ["phase", "repository", "runs", "unit", "request"].map (get asked)

/-- A correction can come from another run. Both readers must see the new evidence. -/
private def evidenceChanged (answer : Json) (paths : List String) : Bool :=
  (rows (get answer "answer")).any fun review =>
    ["requirements", "findings", "earlier"].any fun field =>
      (rows (get review field)).any fun item => paths.contains (text (get item "path"))

private def citations := json% {"answer": [
  {"requirements": [{"path": "src/Check.lean"}]},
  {"findings": [{"path": "specs/unit/tasks.md"}], "earlier": [{"path": "proof.txt"}]}]}

#guard evidenceChanged citations ["specs/unit/tasks.md"]
#guard evidenceChanged citations ["src/Check.lean"]
#guard evidenceChanged citations ["proof.txt"]
#guard !evidenceChanged citations ["other/tasks.md"]
#guard !evidenceChanged citations []

/-- Reuse a review across unrelated commits only while the work and its cited evidence stand. -/
def standing (asked : Json) : IO (Option (Json × Json)) := do
  let register ← Clerk.readRegister
  let runs := (rows (get asked "runs")).map text
  for entry in register.reverse do
    if get entry "form" != .str "request" || settled (get entry "subject") != settled asked then continue
    let some answer := Clerk.reviewOf register entry | continue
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

def standingDocuments (asked : Json) : IO (Option (Json × Json)) := do
  let register ← Clerk.readRegister
  let some entry := Clerk.requestOf register asked | return none
  return (Clerk.reviewOf register entry).map ((entry, ·))

def reportDocuments (run : String) (kind : Documents) (entry answer : Json) : Json :=
  let words := if get answer "outcome" == .str "aligned" then " or ".intercalate kind.accepts else kind.returns
  Json.mkObj [("request", get entry "number"), ("reviews", get answer "reviews"), ("outcome", get answer "outcome"),
    ("answer", get answer "answer"), ("unverified", get answer "unverified"), ("next", .str s!"speckit-flow advance {run} OCCURRENCE {words}")]

def reviewDocuments (run : String) (kind : Documents) : IO Json := do
  let asked ← documentsAsked run kind.phase
  if let some (entry, answer) ← standingDocuments asked.subject then return reportDocuments run kind entry answer
  Clerk.obtain (Json.mkObj [("subject", asked.subject),
    ("files", Json.mkObj (asked.files.map fun (name, content) => (name, Json.str content)))])
  match ← standingDocuments asked.subject with
  | some (entry, answer) => return reportDocuments run kind entry answer
  | none => refused "The register holds no review of these documents. Run the command again."

/-- The verdicts on documents of this phase in the present run. -/
def verdictsOn (run phase : String) : IO Nat := do
  let register ← Clerk.readRegister
  return (register.filter fun entry => get entry "form" == .str "request"
    && get (get entry "subject") "phase" == .str phase && (rows (get (get entry "subject") "runs")).contains (.str run)
    && (Clerk.reviewOf register entry).isSome).length

/-- What a result of a gate for documents needs. The result that returns them needs nothing. -/
def requireDocuments (run : String) (kind : Documents) (result : String) : IO Unit := do
  if kind.accepts.contains result then
    let some (entry, answer) ← standingDocuments (← documentsAsked run kind.phase).subject
      | refused (s!"The register has no review of the present documents. Request it with speckit-flow review {run}. "
          ++ s!"{kind.returns} and block need no review.")
    if get answer "outcome" != .str "aligned" then
      refused (s!"The review of request {(get entry "number").compress} was adverse. Select {kind.returns} and correct "
        ++ "its holding findings.")
  if result == "not_converged" then
    let filed ← verdictsOn run kind.phase
    if filed < rounds then
      refused (s!"The register has {filed} finished reviews of this kind for the run. not_converged needs {rounds}. "
        ++ s!"Select {kind.returns}, or request a review with speckit-flow review {run}.")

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
  let asked ← subject run
  if let some (entry, answer) ← standing asked then return report run entry answer
  Clerk.obtain (Json.mkObj [("subject", asked), ("files", Json.mkObj [])])
  match ← standing asked with
  | some (entry, answer) => return report run entry answer
  | none => refused "The review is filed for a revision that this checkout no longer has. Request it again."

/-- What `aligned` needs. No other result of the gate needs anything. -/
def require (run : String) : IO Unit := do
  let asked ← subject run
  let some (entry, answer) ← standing asked
    | refused (s!"The register has no review of the present contribution. Request it with speckit-flow review {run}. "
        ++ "tasks_appended and block need no review.")
  if get answer "outcome" != .str "aligned" then
    refused (s!"The review of request {(get entry "number").compress} was adverse. Select tasks_appended and correct "
      ++ "its holding findings, or record why the work stops with speckit-flow block.")
  let changed := (← Stage.quietly ["diff", "--cached", "--quiet"]).exitCode
  if changed != 0 || (← Stage.isFile (Stage.runs / run / "commit-paths.txt")) then
    refused ("The index or commit-paths.txt holds a change that the reviewer did not read. Select tasks_appended to "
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
