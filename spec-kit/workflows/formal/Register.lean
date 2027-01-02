import Contract
import Orchestrator
import Forms
import Tasks
import PlanClient

/-! The register of requests, reviews and assignments. The clerk is a user of its own on the review host. It alone
holds the signing key and writes the register. Every other user hands in a form through the clerk's
command. The clerk checks the form, observes the facts, files the entry and signs it. A gate reads the
register and nothing else. -/

open Lean

namespace OpenMath.Clerk

open Wire Contract Orchestrator
open Forms (stated)

inductive Outcome where
  | aligned
  | adverse
deriving DecidableEq, Repr

/-- Why a reviewer could not see whether a requirement holds. -/
inductive Unseen where
  | command
  | place
deriving DecidableEq, Repr

inductive Found where
  | shown
  | unmet
  | unverified (why : Unseen)
deriving DecidableEq, Repr

/-- What a reviewer returned. A requirement is `shown` when the clerk found the cited file in the reviewed
revision. `earlier` has one value for each holding finding of the earlier reviews of the same unit: whether
the reviewer shows in the reviewed files that it is settled. -/
structure Answer where
  aligned : Bool
  requirements : List Found
  holding : Bool
  earlier : List Bool
deriving Repr

def judge (answer : Answer) : Outcome :=
  if answer.aligned && !answer.holding && answer.earlier.all id && answer.requirements.contains .shown
      && !answer.requirements.contains .unmet then .aligned
  else .adverse

/-- Who looks at what the reviewer could not see. -/
def Unseen.checker : Unseen → String
  | .command => "The orchestrator runs the command at the reviewed revision, or reads its hosted run."
  | .place => "The orchestrator reads the place outside the repository that the requirement names."

/-- One subject has one request. The reviews of a request are by different models. -/
structure Situation where
  requested : Bool
  reviews : List (String × Outcome)
deriving Repr

def Situation.models (found : Situation) : Nat := (found.reviews.map Prod.fst).eraseDups.length

/-- One model misses what another finds. -/
def reviewers : Nat := 2

inductive Move where
  | request
  | wait
  | correct
  | accept
deriving DecidableEq, Repr

def decide (found : Situation) : Move :=
  if !found.requested then .request
  else if found.models < reviewers then .wait
  else if found.reviews.all fun review => review.2 == .aligned then .accept
  else .correct

inductive Role where
  | worker
  | reviewer
deriving DecidableEq, Repr

inductive Form where
  | request
  | review
  | assignment
  | supervision
deriving DecidableEq, Repr

/-- The reviewer files reviews. Every other user files the other forms. -/
def files : Role → Form → Bool
  | .worker, .request => true
  | .worker, .assignment => true
  | .worker, .supervision => true
  | .reviewer, .review => true
  | _, _ => false

/-- A review passes only when the reviewer says so, holds nothing back, settles each earlier finding, shows a
requirement in the reviewed files and finds none unmet. -/
theorem aligned_shown {answer : Answer} (passes : judge answer = .aligned) :
    answer.aligned = true ∧ answer.holding = false ∧ (∀ settled ∈ answer.earlier, settled = true)
      ∧ .shown ∈ answer.requirements ∧ .unmet ∉ answer.requirements := by
  unfold judge at passes
  split at passes
  · rename_i good
    simp only [Bool.and_eq_true, Bool.not_eq_true', List.all_eq_true, id_eq, List.contains_eq_mem,
      decide_eq_true_eq, decide_eq_false_iff_not] at good
    exact ⟨good.1.1.1.1, good.1.1.1.2, good.1.1.2, good.1.2, good.2⟩
  · cases passes

/-- What a reviewer cannot see does not refuse the work. -/
theorem unverified_passes {answer : Answer} (why : Unseen) (passes : judge answer = .aligned) :
    judge { answer with requirements := answer.requirements ++ [.unverified why] } = .aligned := by
  have found := aligned_shown passes
  simp [judge, found.1, found.2.1, found.2.2.2.1, found.2.2.2.2]
  exact fun open_ => Bool.noConfusion (found.2.2.1 false open_)

theorem accepted_by_all {found : Situation} (accepts : decide found = .accept) :
    found.requested = true ∧ reviewers ≤ found.models ∧ ∀ review ∈ found.reviews, review.2 = .aligned := by
  unfold decide at accepts
  split at accepts
  · cases accepts
  · split at accepts
    · cases accepts
    · split at accepts
      · rename_i asked enough all
        exact ⟨by simpa using asked, Nat.not_lt.mp enough, by simpa using all⟩
      · cases accepts

/-- One adverse review is enough to refuse the work, whatever the others say. -/
theorem adverse_refuses {found : Situation} {review : String × Outcome} (filed : review ∈ found.reviews)
    (against : review.2 = .adverse) : decide found ≠ .accept := by
  intro accepts
  have := (accepted_by_all accepts).2.2 review filed
  rw [against] at this
  cases this

theorem author_files_no_review : files .worker .review = false := rfl

theorem review_from_reviewer {role : Role} (allowed : files role .review = true) : role = .reviewer := by
  cases role with
  | worker => cases allowed
  | reviewer => rfl

structure Filed where
  digest : String
  number : Nat
  previous : String
deriving Repr

/-- The entries are numbered from one, and each names the digest of the entry before it. The clerk signs
every entry, so the signature of the last entry covers all of them. -/
def linked : Nat → String → List Filed → Bool
  | _, _, [] => true
  | number, previous, entry :: rest =>
    entry.number == number && entry.previous == previous && linked (number + 1) entry.digest rest

/-- When the digests are the same, two linked registers with the same last entry count the same
entries. An entry that is added, changed or taken out before the last one breaks the link. -/
theorem linked_append {number : Nat} {previous : String} {front back : List Filed} :
    linked number previous (front ++ back) = true ↔
      linked number previous front = true
        ∧ linked (number + front.length) ((front.getLast?.map (·.digest)).getD previous) back = true := by
  induction front generalizing number previous with
  | nil => simp [linked]
  | cons entry rest ih =>
    simp only [List.cons_append, linked, Bool.and_eq_true, ih, List.length_cons]
    have shift : number + 1 + rest.length = number + (rest.length + 1) := by omega
    rw [shift]
    cases rest with
    | nil => simp [and_assoc]
    | cons next more => simp [and_assoc, List.getLast?_cons]

structure Trust where
  register : System.FilePath
  key : String
  clerk : List String
  pause : UInt32
  /-- Milliseconds that a command waits for the verdicts of its request. -/
  patience : Nat
deriving Inhabited

def refused {α : Type} (message : String) : IO α := throw (IO.userError message)

def demand (condition : Bool) (message : String) : IO Unit := if condition then pure () else refused message

def dashes : String := String.ofList ['-', '-']

def ran (cmd : String) (args : List String) (input : String := "") : IO (UInt32 × String × String) := do
  let child ← IO.Process.spawn
    { cmd := cmd, args := args.toArray, stdin := .piped, stdout := .piped, stderr := .piped }
  let (stream, child) ← child.takeStdin
  let output ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let problem ← IO.asTask child.stderr.readToEnd Task.Priority.dedicated
  try
    stream.putStr input
    stream.flush
  catch _ => pure ()
  let code ← child.wait
  return (code, ← IO.ofExcept output.get, ← IO.ofExcept problem.get)

def done (cmd : String) (args : List String) (input : String := "") : IO String := do
  let (code, output, problem) ← ran cmd args input
  if code != 0 then
    let line := " ".intercalate (cmd :: args.take 6)
    refused s!"'{line}' ended with status {code}. {strip problem}"
  return output

def temporary {α : Type} (work : System.FilePath → IO α) : IO α := do
  let directory := strip (← done "mktemp" ["-d", "-t", "clerk-XXXXXX"])
  try work directory finally IO.FS.removeDirAll directory

def natural (value : Json) : Nat := value.getNat?.toOption.getD 0

def entryName (number : Nat) : String :=
  let digits := toString number
  String.ofList (List.replicate (6 - digits.length) '0') ++ digits ++ ".json"

/-- An entry of the register that travels with its signature, so that a machine without the register can
check it. -/
def carried (entry signature : String) : Json := Json.mkObj [("entry", .str entry), ("signature", .str signature)]

def signed (trust : Trust) (path : System.FilePath) : IO Bool := temporary fun directory => do
  let ring := (directory / "clerk.gpg").toString
  discard <| done "gpg" [dashes ++ "homedir", directory.toString, dashes ++ "batch", dashes ++ "quiet",
    dashes ++ "output", ring, dashes ++ "dearmor"] trust.key
  return (← ran "gpgv" [dashes ++ "keyring", ring, path.toString ++ ".asc", path.toString]).1 == 0

/-- The whole register, or a refusal that names the first file that the clerk did not file. -/
def entriesOf (trust : Trust) : IO (List Json) := do
  let folder := trust.register / "entries"
  demand (← folder.isDir) (s!"This machine has no register of reviews at {folder}. The clerk keeps it on the review "
    ++ "host; docs/review-register.md says how to file from another machine.")
  let names := (((← folder.readDir).toList.map (·.fileName)).filter (·.endsWith ".json")).mergeSort
    fun a b => !Decidable.decide (b < a)
  let mut found : List (Filed × Json) := []
  for (name, index) in names.zipIdx do
    let path := folder / name
    let entry ← load path
    let filed : Filed := ⟨← fileDigest path, natural (get entry "number"), text (get entry "previous")⟩
    let before := (found.head?.map (·.1.digest)).getD ""
    demand (name == entryName (index + 1) && linked (index + 1) before [filed])
      (s!"{path} does not follow the entry before it. The clerk did not file it in this place, so no gate reads "
        ++ "this register until the clerk's copy is restored.")
    found := (filed, entry) :: found
  if let some last := names.getLast? then
    demand (← signed trust (folder / last)) (s!"{folder / last} does not carry the clerk's signature. The clerk did "
      ++ "not file it, so no gate reads this register until the clerk's copy is restored.")
  return (found.map (·.2)).reverse

/-- The content of a carried entry, or a refusal when the clerk did not sign it. -/
def opened (trust : Trust) (token : Json) : IO Json := temporary fun directory => do
  let path := directory / "entry.json"
  IO.FS.writeFile path (text (get token "entry"))
  IO.FS.writeFile (path.toString ++ ".asc") (text (get token "signature"))
  demand (← signed trust path) "The clerk did not sign this entry."
  load path

/-- The newest request for a subject. -/
def requestOf (register : List Json) (subject : Json) : Option Json :=
  register.reverse.find? fun entry => get entry "form" == .str "request" && get entry "subject" == subject

def reviewsOf (register : List Json) (request : Json) : List Json :=
  register.filter fun entry => get entry "form" == .str "review" && get entry "request" == get request "number"
    && get entry "unfinished" == .null

def outcomeOf (review : Json) : Outcome := if get review "outcome" == .str "aligned" then .aligned else .adverse

def modelOf (review : Json) : String := text (get (get review "reviewer") "model")

def situation (register : List Json) (request : Json) : Situation :=
  { requested := true, reviews := (reviewsOf register request).map fun review => (modelOf review, outcomeOf review) }

/-- One judgement of each policy from the reviews of one request. A policy that one of them fails is failed. -/
def jointPolicies (answers : List Json) : Json :=
  let judged := answers.map fun answer => rows (get answer "policies")
  let policies := (judged.headD []).zipIdx.map fun (first, index) =>
    let same := judged.filterMap (·[index]?)
    let failed := same.filter fun entry => get entry "result" != .str "pass"
    Json.mkObj [("policy", get first "policy"), ("result", .str (if failed.isEmpty then "pass" else "fail")),
      ("evidence", .arr ((same.flatMap fun entry => rows (get entry "evidence")).eraseDups).toArray),
      ("finding", .str (" ".intercalate ((failed.map fun entry => text (get entry "finding")).eraseDups)))]
  Json.mkObj [("policies", .arr policies.toArray),
    ("publication", ((answers.map (get · "publication")).find? (· != .null)).getD .null)]

/-- What the reviews of a request say together, once enough models have answered. -/
def reviewOf (register : List Json) (request : Json) : Option Json :=
  let filed := reviewsOf register request
  let outcome : Option Outcome := match decide (situation register request) with
    | .accept => some .aligned
    | .correct => some .adverse
    | _ => none
  outcome.map fun outcome =>
    let answers := filed.map (get · "answer")
    Json.mkObj [("reviews", .arr (filed.map (get · "number")).toArray),
      ("outcome", .str (if outcome == .aligned then "aligned" else "adverse")),
      ("answer", if (rows (get (get request "subject") "policies")).isEmpty then .arr answers.toArray
        else jointPolicies answers),
      ("unverified", .arr (filed.flatMap fun review => rows (get review "unverified")).toArray)]

def ownRepository : Schema := .text "GitHub repository of the owner" fun value =>
  value.startsWith "dzackgarza/" && (value.splitOn "/").length == 2
    && (value.drop 11).toString.all fun (c : Char) => c.isAlphanum || "._-".contains c

def runName : Schema := .text "run" fun value => !value.isEmpty && value.all fun (c : Char) => c.isAlphanum || "_-".contains c

def fileName : String → Bool := fun value =>
  !value.isEmpty && !value.startsWith "." && value.all fun (c : Char) => c.isAlphanum || "._-".contains c

/-- What a reader is given: the commits up to a revision, or the files of the form. A contribution is its commits, so
files do not stand for it. -/
def readable (subject : Json) : Bool :=
  (get subject "revision").getStr?.toOption.isSome
    || (!(get subject "phase" == .str "contribution") && !(entries (get subject "files")).isEmpty)

/-- No request for a contribution is readable without the revision that holds its commits. -/
theorem contribution_names_revision (subject : Json) (holds : readable subject = true)
    (contribution : (get subject "phase" == .str "contribution") = true) :
    (get subject "revision").getStr?.toOption.isSome = true := by
  simpa [readable, contribution] using holds

def unreadable : String := "The request names nothing that a reader can read: no revision, and no file in place of one. "
  ++ "A contribution is read from its commits. Commit the work of the run through the workflow, then request the review."

def subjectForm : Schema := .refine (.record "subject" true [
  need "phase" (among ["contribution", "design", "spec", "plan", "analysis", "decomposition", "definition", "statement", "result", "delivery", "causal"]),
  need "repository" ownRepository, need "runs" (.list runName), need "unit" stated, need "revision" (.optional revision),
  need "commits" (.optional (.list revision)), need "authority" (.list stated), need "policies" (.list stated),
  need "request" (.optional sha), need "files" (.map sha), need "withheld" (.list stated)])
  fun subject => if readable subject then none else some unreadable

def requestForm : Schema := .record "request" true [need "subject" subjectForm, need "files" (.map string)]

/-- What the clerk saw of the commits of a request. -/
def factsForm : Schema := .record "facts" true [need "base" revision, need "commits" (.list revision),
  need "others" (.list revision), need "writers" (.list string)]

/-- A request as the clerk files it. The facts are absent only where the request names no revision, and then its
files are what is read. -/
def requestEntry : Schema := .refine (.record "request entry" true [need "form" (among ["request"]),
  need "subject" subjectForm, need "facts" (.optional factsForm), need "earlier" (.list (.integer 1))])
  fun entry => if get entry "facts" == .null && get (get entry "subject") "revision" != .null
    then some "The request names a revision, and the entry holds no facts of its commits." else none

def reviewerForm : Schema := .record "reviewer" true [need "model" stated, need "started" stated, need "ended" stated,
  need "transcript" sha, need "prompt" sha]

/-- The clerk's own copy of the reviewed repository. -/
def mirror (home : System.FilePath) (source repository : String) : IO (List String) := do
  let place := home / "repositories" / (repository.replace "/" "-")
  if !(← place.isDir) then
    IO.FS.createDirAll place
    discard <| done "git" ["init", "-q", dashes ++ "bare", place.toString]
    discard <| done "git" ["-C", place.toString, "remote", "add", "origin", source ++ repository]
  return ["-C", place.toString]

inductive Place where
  | issue (path : String)
  | file (revision path : String)

/-- Where a published authority stands in its repository: an issue, a comment on one, or a file at a commit. -/
def placed (repository locator : String) : Option Place :=
  let numeral := fun (value : String) => !value.isEmpty && value.all Char.isDigit
  (locator.dropPrefix? s!"https://github.com/{repository}/").bind fun rest =>
    match rest.toString.splitOn "/" with
    | ["issues", place] => match place.splitOn "#issuecomment-" with
      | [number] => if numeral number then some (.issue s!"issues/{number}") else none
      | [number, comment] => if numeral number && numeral comment then some (.issue s!"issues/comments/{comment}") else none
      | _ => none
    | "blob" :: commit :: parts =>
      let path := (("/".intercalate parts).splitOn "#").headD ""
      if (check revision (.str commit)).isOk && !path.isEmpty then some (.file commit path) else none
    | _ => none

def treePath : Schema := .text "path in the repository" fun value =>
  (value.splitOn "/").all fun part => !["", ".", ".."].contains part

def assignmentForm : Schema := .record "assignment" true [
  need "repository" ownRepository, need "role" (among ["task", "planner"]), need "work_unit" stated,
  need "feature" treePath, need "domain" stated, need "authority" stated,
  need "tasks" (.list (.text "task" taskId)), need "plan_revision" (.optional revision)]

/-- What an assignment binds. A planning assignment without tasks binds no revision. -/
def bound (repository role unit feature domain authority : String) (tasks : List String) (plan : String) : Json :=
  Json.mkObj ([("repository", .str repository.toLower), ("role", .str role), ("work_unit", .str unit),
    ("feature", .str feature), ("domain", .str domain), ("authority", .str authority)]
    ++ if tasks.isEmpty then [] else [("tasks", toJson tasks), ("plan_revision", .str plan)])

structure Desk where
  trust : Trust
  home : System.FilePath
  source : String
  api : String
  filer : String
  role : Role

def fetched (git : List String) (repository revision : String) : IO Unit := do
  let (code, _, problem) ← ran "git" (git ++ ["fetch", "-q", dashes ++ "filter=blob:none", "origin", revision])
  demand (code == 0) (s!"GitHub does not have {revision} of {repository}. Push the branch that holds it, then "
    ++ s!"repeat the command. {strip problem}")

def lines (value : String) : List String := (value.splitOn "\n").filter fun line => !blank line

/-- The name in a credit line, without the address. -/
def writer (credit : String) : String := strip ((credit.splitOn "<").headD "")

def plain (name : String) : String := String.ofList ((name.toList.filter Char.isAlphanum).map Char.toLower)

/-- Whether a commit credits the model as one of its writers. -/
def wrote (writers : List String) (model : String) : Bool :=
  let short := plain ((model.splitOn "/").getLastD "")
  writers.any fun name => !short.isEmpty && ((plain name).splitOn short).length > 1

/-- The commits up to a revision that name one of the runs, the oldest first. -/
def commitsNaming (git : List String) (runs : List String) (revision : String) : IO (List String) := do
  let log ← done "git" (git ++ ["log", dashes ++ "reverse",
    dashes ++ "format=%H %(trailers:key=Spec-Kit-Run,valueonly,separator=%x2C)", revision])
  return (lines log).filterMap fun line => match line.splitOn " " with
    | [commit, run] => if runs.contains run then some commit else none
    | _ => none

/-- What GitHub holds of the work. Documents name no revision: the clerk takes the default branch, and `base` is the
state before the first commit of their runs, so that a rule that the run changed is no standard for it. -/
def observed (desk : Desk) (subject : Json) : IO Json := do
  let repository := text (get subject "repository")
  let documents := (rows (get subject "policies")).isEmpty && get subject "phase" != .str "contribution"
  let runs := (rows (get subject "runs")).map text
  let some asked := (get subject "revision").getStr?.toOption <|> (if documents then some "HEAD" else none) | return .null
  let git ← mirror desk.home desk.source repository
  fetched git repository asked
  let revision ← if documents then done "git" (git ++ ["rev-parse", "FETCH_HEAD"]) else pure asked
  let revision := strip revision
  let commits ← match get subject "commits" with
    | .arr listed => do
      for commit in listed.toList.map text do
        demand ((← ran "git" (git ++ ["merge-base", dashes ++ "is-ancestor", commit, revision])).1 == 0)
          s!"Commit {commit} is not in the history of {revision}."
      pure (listed.toList.map text)
    | _ => do
      let named ← commitsNaming git runs revision
      demand (documents || !named.isEmpty) (s!"No commit up to {revision} names one of the runs {", ".intercalate runs} in its "
        ++ "Spec-Kit-Run trailer. A review reads the commits of the work; commit through the workflow first.")
      pure named
  let credits ← if commits.isEmpty then pure "" else done "git" (git ++ ["show", dashes ++ "no-patch",
    dashes ++ "format=%(trailers:key=Co-Authored-By,valueonly)"] ++ commits)
  let base ← match commits.head? with
    | some first => do pure (strip (← done "git" (git ++ ["rev-parse", first ++ "^"])))
    | none => pure revision
  let others := (lines (← done "git" (git ++ ["rev-list", s!"{base}..{revision}"]))).filter fun found => !commits.contains found
  return Json.mkObj [("base", .str base), ("commits", toJson commits), ("others", toJson others),
    ("writers", toJson ((lines credits).map writer).eraseDups)]

def present (desk : Desk) (subject : Json) (path : String) : IO Bool := do
  if !(entries (get subject "files")).isEmpty then
    return (entries (get subject "files")).any (·.1 == path)
  let some revision := (get subject "revision").getStr?.toOption | return path.isEmpty
  if path.isEmpty || path.startsWith "-" then return false
  let git ← mirror desk.home desk.source (text (get subject "repository"))
  return (← ran "git" (git ++ ["cat-file", "-e", s!"{revision}:{path}"])).1 == 0

def unseen (reason : String) : Option Unseen :=
  match reason with
  | "command" => some .command
  | "place" => some .place
  | _ => none

/-- A holding finding of an earlier review: the number of its request, the number of its review, its id and
    its text. -/
structure Raised where
  request : Json
  review : Nat
  id : String
  finding : Json

/-- The holding findings that the reviews of the earlier requests raised. -/
def raised (register : List Json) (asked : Json) : List Raised :=
  let requests := rows (get asked "earlier")
  (register.filter fun entry => get entry "form" == .str "review" && requests.contains (get entry "request")).flatMap
    fun review => ((rows (get (get review "answer") "findings")).filter fun finding => get finding "holding" == .bool true).map
      fun finding => ⟨get review "request", natural (get review "number"), text (get finding "id"), finding⟩

/-- What an answer says of one earlier finding. -/
def saidOf (answer : Json) (review : Nat) (id : String) : List Json :=
  (rows (get answer "earlier")).filter fun entry => get entry "review" == toJson review && get entry "id" == .str id

/-- The reviewers of a later one of the earlier requests all answered that the finding is settled. One reviewer
    does not settle it for the next request, and a reviewer that left it out said nothing. -/
def settledSince (register : List Json) (asked : Json) (found : Raised) : Bool :=
  (rows (get asked "earlier")).any fun request =>
    let answers := (register.filter fun entry => get entry "form" == .str "review" && get entry "request" == request
      && get entry "answer" != .null).map (get · "answer")
    natural request > natural found.request && answers.length ≥ reviewers
      && answers.all fun answer => (saidOf answer found.review found.id).any (get · "settled" == .bool true)

/-- The earlier findings that the reviewer of this request answers: the holding findings of the earlier reviews
    that the reviewers of no later request settled. -/
def owed (register : List Json) (asked : Json) : List Raised :=
  (raised register asked).filter fun found => !settledSince register asked found

theorem owed_raised (register : List Json) (asked : Json) (found : Raised) (member : found ∈ owed register asked) :
    found ∈ raised register asked := (List.mem_filter.mp member).1

/-- A finding stays owed until the reviewers of a later request settle it. -/
theorem owed_until_settled (register : List Json) (asked : Json) (found : Raised)
    (member : found ∈ raised register asked) (open_ : settledSince register asked found = false) :
    found ∈ owed register asked := List.mem_filter.mpr ⟨member, by simp [open_]⟩

def held (register : List Json) (asked : Json) : List (Nat × String) :=
  (owed register asked).map fun found => (found.review, found.id)

/-- The owed findings that an answer leaves out. An answer that leaves one out is not complete, which differs
    from an answer that calls the finding open. -/
def leftOut (owing : List (Nat × String)) (answer : Json) : List (Nat × String) :=
  owing.filter fun (review, id) => (saidOf answer review id).isEmpty

theorem complete_answers_each (owing : List (Nat × String)) (answer : Json) (complete : leftOut owing answer = [])
    (review : Nat) (id : String) (member : (review, id) ∈ owing) : (saidOf answer review id).isEmpty = false := by
  have none := List.filter_eq_nil_iff.mp complete (review, id) member
  simpa using none

def incomplete (left : List (Nat × String)) : String :=
  s!"The answer leaves out {left.length} of the findings in earlier-findings.json: "
    ++ ", ".intercalate (left.map fun (review, id) => s!"{id} of review {review}")
    ++ ". Answer each one under earlier, with settled true and the path that shows it, or with settled false."

/-- The answer covers the findings that the reader handed to the reviewer. -/
def covers (handed : List Json) (answer : Json) : Except String Unit :=
  let left := leftOut (handed.map fun found => (natural (get found "review"), text (get found "id"))) answer
  if left.isEmpty then .ok () else .error (incomplete left)

/-- The owed findings as the reader hands them to the reviewer. A research request has none. -/
def forReviewer (register : List Json) (asked : Json) : List Json :=
  if !(rows (get (get asked "subject") "policies")).isEmpty then []
  else (owed register asked).map fun found => found.finding.setObjVal! "review" (toJson found.review)

/-- An adverse review whose answer names nothing against the work: the verdict is aligned, no finding holds, no
    earlier finding is called open and no requirement is unmet. The clerk filed such a review when the answer
    left out an earlier finding. -/
def unexplained (review : Json) : Bool :=
  let answer := get review "answer"
  get review "outcome" == .str "adverse" && get answer "verdict" == .str "aligned"
    && (rows (get answer "findings")).all (get · "holding" != .bool true)
    && (rows (get answer "earlier")).all (get · "settled" == .bool true)
    && !(rows (get answer "requirements")).isEmpty
    && (rows (get answer "requirements")).all fun entry => get entry "status" == .str "met"
      || (get entry "status" == .str "unverified" && (unseen (text (get entry "unseen"))).isSome)

def checkAnswer (policies : List Json) (answer : Json) : Except String Json := do
  if policies.isEmpty then return ← check Forms.contribution.schema answer
  let found ← check Forms.policies.schema answer
  let judged := rows (get found "policies")
  unless judged.map (get · "policy") == policies do
    throw "Judge each policy of the request once, in the order of policies.json."
  for entry in judged do
    if (rows (get entry "evidence")).isEmpty then throw s!"{text (get entry "policy")} has no evidence locator."
    if get entry "result" != .str "pass" && blank (text (get entry "finding")) then
      throw s!"{text (get entry "policy")} failed without a finding."
  return found

/-- What a reviewer answers on the single requirements, without its judgement of the whole. -/
private def parts : Json := Json.mkObj [("verdict", .str "aligned"), ("findings", .arr #[]),
  ("requirements", .arr #[Json.mkObj [("requirement", .str "one product"), ("source", .str "authority/issue.json"),
    ("status", .str "met"), ("path", .str "product-design.md"), ("line", toJson (1 : Nat))]])]

/-- The judgement of the whole, as a reviewer writes it. -/
private def whole : Json := .str "It is one product, and its user gets what the request asks for."

#guard (checkAnswer [] (parts.mergeObj (Json.mkObj [("assessment", whole)]))).toOption.map (get · "assessment") == some whole
#guard (checkAnswer [] parts).toOption.map (get · "assessment") == some (.str "")
#guard (checkAnswer [] (parts.mergeObj (Json.mkObj [("opinion", whole)]))).toOption.isNone

/-- The answer, its outcome, and what somebody else still has to look at. -/
def answered (desk : Desk) (register : List Json) (asked answer : Json) : IO (Json × Outcome × List Json) := do
  let subject := get asked "subject"
  let policies := rows (get subject "policies")
  let found ← IO.ofExcept (checkAnswer policies answer)
  if !policies.isEmpty then
    let judged := rows (get found "policies")
    return (found, if judged.all fun entry => get entry "result" == .str "pass" then .aligned else .adverse, [])
  let mut requirements : List Found := []
  let mut remaining : List Json := []
  for entry in rows (get found "requirements") do
    match get entry "status", unseen (text (get entry "unseen")) with
    | .str "met", _ =>
      requirements := requirements ++ [if ← present desk subject (text (get entry "path")) then .shown else .unmet]
    | .str "unverified", some why =>
      requirements := requirements ++ [.unverified why]
      remaining := remaining ++ [Json.mkObj [("requirement", get entry "requirement"), ("source", get entry "source"),
        ("check", .str why.checker)]]
    | _, _ => requirements := requirements ++ [.unmet]
  let owing := held register asked
  let left := leftOut owing found
  demand left.isEmpty (incomplete left)
  let mut earlier : List Bool := []
  for (review, id) in owing do
    let settling := (saidOf found review id).find? fun entry => get entry "settled" == .bool true
    earlier := earlier ++ [← match settling with
      | some entry => present desk subject (text (get entry "path"))
      | none => pure false]
  let holding := (rows (get found "findings")).any fun finding => get finding "holding" == .bool true
  return (found, judge { aligned := get found "verdict" == .str "aligned", requirements, holding, earlier }, remaining)

def now : IO String := do return strip (← done "date" ["-u", "+%FT%TZ"])

def append (desk : Desk) (register : List Json) (body : List (String × Json)) : IO Nat := do
  let number := register.length + 1
  let folder := desk.trust.register / "entries"
  let previous ← if register.isEmpty then pure "" else fileDigest (folder / entryName register.length)
  let entry := Json.mkObj (body ++ [("number", toJson number), ("previous", .str previous), ("filer", .str desk.filer),
    ("filed", .str (← now))])
  let draft := desk.home / "draft.json"
  IO.FS.writeFile draft (canonical entry ++ "\n")
  let signature := desk.home / "draft.json.asc"
  if ← signature.pathExists then IO.FS.removeFile signature
  discard <| done "gpg" [dashes ++ "homedir", (desk.home / ".gnupg").toString, dashes ++ "batch", dashes ++ "quiet",
    dashes ++ "armor", dashes ++ "output", signature.toString, dashes ++ "detach-sign", draft.toString]
  let place := folder / entryName number
  discard <| done "install" ["-m", "644", signature.toString, place.toString ++ ".asc"]
  discard <| done "install" ["-m", "644", draft.toString, place.toString ++ ".new"]
  IO.FS.rename (place.toString ++ ".new") place
  return number

/-- Whether a request of the register names one of the runs of `subject`. -/
def ofRuns (subject entry : Json) : Bool :=
  (rows (get (get entry "subject") "runs")).any (rows (get subject "runs")).contains

/-- The phases in which a review reads documents before anything is built from them. -/
def documentPhases : List String := ["design", "spec", "plan", "analysis", "decomposition"]

/-- The requests for the documents of these runs in one phase, when the newest finished review of the phase refused
them. The run went on, so its findings are open. -/
def openIn (register : List Json) (subject : Json) (phase : String) : List Json :=
  let asked := register.filter fun entry => get entry "form" == .str "request"
    && get (get entry "subject") "phase" == .str phase && ofRuns subject entry
  match asked.reverse.findSome? (reviewOf register) with
  | some newest => if get newest "outcome" == .str "adverse" then asked else []
  | none => []

/-- The phases whose open findings a review of the phase `phase` settles: the contribution comes after all documents,
and the analysis reads the design, the specification and the plan together with the tasks. -/
def judgedAgain (phase : Json) : List String :=
  if phase == .str "contribution" then documentPhases
  else if phase == .str "analysis" then ["design", "spec", "plan"] else []

/-- The earlier requests whose holding findings the reviewer of `subject` answers: those for the same work, and those
for its documents with open findings. So the author can go on with an open finding, and a reviewer settles it later. -/
def precedingFor (register : List Json) (subject : Json) : List Json :=
  let alike := fun entry => !(rows (get subject "policies")).isEmpty
    || get (get entry "subject") "phase" == get subject "phase"
  let same := register.filter fun entry => get entry "form" == .str "request" && alike entry
    && (ofRuns subject entry
      || ["repository", "unit", "phase"].all fun key => get (get entry "subject") key == get subject key)
  (judgedAgain (get subject "phase")).flatMap (openIn register subject) ++ same

/-- The reviews of a request do not stand: one of them is adverse without a reason in its answer. The author has
    nothing to correct, so the same work is read again. -/
def dismissed (register : List Json) (request : Json) : Bool := (reviewsOf register request).any unexplained

/-- The request that stands for a subject, so that asking again files nothing. None stands when the subject was
    never asked, and when a review of its newest request is adverse without a reason in its answer. -/
def stands (register : List Json) (subject : Json) : Option Nat := do
  let earlier ← requestOf register subject
  if dismissed register earlier then none else some (natural (get earlier "number"))

/-- These two gates have a direct not_converged exit in the shared design loop. -/
def directReview (phase : String) : Bool := phase == "design" || phase == "spec"

def documentLimit : Nat := 3

/-- Count each request once, including pending requests for admission. A successor lists
    itself first, then its predecessors. A sibling is not one of those predecessors. -/
def documentRequests (register : List Json) (subject : Json) : List Json :=
  register.filter fun entry =>
    let prior := get entry "subject"
    get entry "form" == .str "request" &&
      ["repository", "unit", "phase"].all (fun k => get prior k == get subject k) &&
      (rows (get prior "runs")).head?.any (rows (get subject "runs")).contains &&
      !dismissed register entry

def canRequestDocument (register : List Json) (subject : Json) : Bool :=
  !directReview (text (get subject "phase")) || (documentRequests register subject).length < documentLimit

def request (desk : Desk) (register : List Json) (form : Json) : IO Nat := do
  let found ← IO.ofExcept (check requestForm form)
  let subject := get found "subject"
  if let some number := stands register subject then return number
  demand (canRequestDocument register subject)
    s!"This phase already has {documentLimit} requests. Use the filed decisions for this work."
  let runs := rows (get subject "runs")
  demand (!runs.isEmpty) "Name the run whose work is reviewed."
  let supplied := entries (get found "files")
  demand (supplied.map (·.1) == (entries (get subject "files")).map (·.1) && supplied.all (fileName ·.1))
    "The files of the form differ from the files that its subject names."
  let store := desk.trust.register / "files"
  for (name, content) in supplied do
    let actual ← sha256 (text content)
    demand (get (get subject "files") name == .str actual) s!"{name} does not have the digest that the subject names."
    let place := store / actual
    if !(← place.pathExists) then
      IO.FS.writeFile place (text content)
      discard <| done "chmod" ["644", place.toString]
  let facts ← observed desk subject
  let earlier := precedingFor register subject
  let body := [("form", Json.str "request"), ("subject", subject), ("facts", facts),
    ("earlier", .arr (earlier.map (get · "number")).toArray)]
  discard <| IO.ofExcept (check requestEntry (Json.mkObj body))
  append desk register body

/-- Two reviewers whose hours overlap are not known to be independent. -/
def apart (one other : Json) : Bool :=
  let hour := fun (review : Json) key => text (get review key)
  hour one "ended" <= hour other "started" || hour other "ended" <= hour one "started"

def review (desk : Desk) (register : List Json) (form : Json) : IO Nat := do
  demand ((entries form).all fun field => ["request", "reviewer", "answer", "unfinished"].contains field.1)
    "A review form holds request, reviewer and answer, or request and unfinished."
  let some asked := register.find? fun entry => get entry "form" == .str "request"
      && get entry "number" == get form "request"
    | refused s!"The register has no request {(get form "request").compress}."
  demand (reviewOf register asked).isNone
    s!"Request {(get form "request").compress} already has its reviews. A request takes {reviewers}."
  if get form "answer" == .null then
    demand (!blank (text (get form "unfinished"))) "Say why the review did not finish."
    return ← append desk register [("form", .str "review"), ("request", get form "request"),
      ("unfinished", get form "unfinished")]
  let reviewer ← IO.ofExcept (check reviewerForm (get form "reviewer"))
  let model := text (get reviewer "model")
  demand (!((reviewsOf register asked).map modelOf).contains model)
    s!"{model} already reviewed request {(get form "request").compress}. The next review is by another model."
  demand (!wrote ((rows (get (get asked "facts") "writers")).map text) model)
    s!"The commits of request {(get form "request").compress} credit {model}. A writer does not review the work."
  demand (((reviewsOf register asked).map (get · "reviewer")).all (apart reviewer))
    s!"{model} worked while another reviewer worked on request {(get form "request").compress}. Reviews follow one another."
  let (answer, outcome, remaining) ← answered desk register asked (get form "answer")
  let outcomeStr := if outcome == .aligned then "aligned" else "adverse"
  let entryNum ← append desk register [("form", .str "review"), ("request", get form "request"), ("reviewer", reviewer),
    ("answer", answer), ("outcome", .str outcomeStr),
    ("unverified", .arr remaining.toArray)]
  let subj := get asked "subject"
  let commits := (rows (get (get asked "facts") "commits")).map text
  for run in rows (get subj "runs") do
    OpenMath.Plan.syncVerdict (text (get subj "repository")) (text run) (text (get subj "revision"))
      model outcomeStr s!"clerk:entry:{entryNum}" commits
  return entryNum

/-- The text that the assignment names as its authority, as GitHub has it. -/
def authorityOf (desk : Desk) (repository role locator : String) : IO (String × Json) := do
  match placed repository locator with
  | some (.issue path) =>
    let (code, answer, problem) ← ran "curl" ["-fsSL", dashes ++ "max-time", "60", s!"{desk.api}repos/{repository}/{path}"]
    demand (code == 0) (s!"GitHub did not give {locator}. {strip problem}. Error 404: it does not exist or is not "
      ++ "public. Error 403: this host used its hourly limit; repeat the command later.")
    let found ← IO.ofExcept (Json.parse answer)
    demand (get found "html_url" == .str locator) s!"GitHub has another address for {locator}."
    return (text (get found "body"), Json.mkObj [("author", get (get found "user") "login"), ("updated", get found "updated_at")])
  | some (.file commit path) =>
    demand (role == "planner") (s!"{locator} is a file of the plan, not its acceptance. A task needs the issue comment that "
      ++ "accepts the plan revision.")
    let git ← mirror desk.home desk.source repository
    fetched git repository commit
    return (← done "git" (git ++ ["show", s!"{commit}:{path}"]), Json.mkObj [])
  | none => refused (s!"{locator} is not an issue, an issue comment or a file at a commit of {repository}. Publish the "
      ++ "acceptance of the plan as a comment on its issue and name the address of that comment.")

/-- An assignment names open tasks of a pushed plan and the published text that accepts this plan. The
clerk reads both from GitHub. -/
def assignment (desk : Desk) (register : List Json) (form : Json) : IO Nat := do
  let found ← IO.ofExcept (check assignmentForm form)
  let field := fun name => text (get found name)
  let tasks := (rows (get found "tasks")).map text
  let plan := field "plan_revision"
  demand (tasks.eraseDups.length == tasks.length && tasks.isEmpty == plan.isEmpty)
    "Name each task once, together with the revision of the plan that holds it."
  demand (field "role" != "task" || field "work_unit" == field "feature" ++ ":" ++ ",".intercalate tasks && !tasks.isEmpty)
    "The work unit of a task assignment is FEATURE:TASKS."
  let binding := bound (field "repository") (field "role") (field "work_unit") (field "feature") (field "domain")
    (field "authority") tasks plan
  if let some earlier := register.find? fun entry => get entry "form" == .str "assignment"
      && get entry "binding" == binding then
    return natural (get earlier "number")
  let (body, author) ← authorityOf desk (field "repository") (field "role") (field "authority")
  if !tasks.isEmpty then
    if field "role" != "planner" then
      let some decision := OpenMath.Plan.approval body
        | refused s!"{field "authority"} requires a complete speckit.approval.v1 JSON decision"
      demand (decision.decision == "accept" && decision.plan_revision == plan && decision.domain == field "domain")
        s!"{field "authority"} must approve the assigned domain and revision {plan}"
    let git ← mirror desk.home desk.source (field "repository")
    fetched git (field "repository") plan
    let raw ← done "git" (git ++ ["show", s!"{plan}:{field "feature"}/plan.json"])
    let p ← IO.ofExcept (OpenMath.Plan.parseText raw)
    demand (s!"specs/{p.feature}" == field "feature") "The selected plan belongs to another feature"
    let missing := tasks.filter fun task => !p.tasks.any (·.id == task)
    demand missing.isEmpty s!"Unknown tasks in {field "feature"}/plan.json at {plan}: {", ".intercalate missing}"
    let some states ← OpenMath.Plan.queryTaskStates (field "repository") p.feature
      | refused s!"Cannot read the workflow records for {field "feature"}"
    let closed := tasks.filter fun task => states.lookup task != some false
    demand closed.isEmpty s!"{", ".intercalate closed} must be open in workflow.task_states."
  append desk register [("form", .str "assignment"), ("binding", binding),
    ("accepted", author.mergeObj (Json.mkObj [("digest", .str (← sha256 body))]))]

/-- What the register says of a commit: the outcome of the newest finished review that read it. -/
def verdictOn (register : List Json) (repository commit : String) : Json :=
  let found := register.reverse.findSome? fun entry =>
    if get entry "form" == .str "request" && get (get entry "subject") "repository" == .str repository
        && (rows (get (get entry "facts") "commits")).contains (.str commit)
      then (reviewOf register entry).map fun answer => (get entry "number", get answer "outcome") else none
  Json.mkObj ([("commit", .str commit)] ++ match found with
    | some (number, outcome) => [("request", number), ("outcome", outcome)]
    | none => [("outcome", .str "not reviewed")])

/-- What a supervisor states of the session of a worker. The clerk reads the branch of the worker from GitHub and
enters the commits since the entry before, and in the last entry every commit of the session with its verdict. -/
def supervision (desk : Desk) (register : List Json) (form : Json) : IO Nat := do
  demand ((entries form).all fun field => ["run", "place", "kind", "answer"].contains field.1)
    "A supervision form holds run, place, kind and answer."
  let run ← IO.ofExcept (check runName (get form "run"))
  let place ← IO.ofExcept (check stated (get form "place"))
  let some kind := Forms.supervision.find? fun kind => get form "kind" == .str kind.id
    | refused s!"A supervision form is one of {", ".intercalate (Forms.supervision.map (·.id))}."
  let answer ← IO.ofExcept (check kind.schema (get form "answer"))
  let earlier := register.filter fun entry => get entry "form" == .str "supervision" && get entry "run" == run
  let opened := earlier.find? fun entry => get entry "kind" == .str Forms.opening.id
  demand (opened.isNone == (kind.id == Forms.opening.id))
    (if opened.isSome then s!"The supervision of {text run} is open already." else s!"File {Forms.opening.id} of {text run} first.")
  let terms := (opened.map (get · "answer")).getD answer
  demand (opened.all fun entry => get entry "filer" == .str desk.filer) s!"Another user supervises {text run}."
  let repository := text (← IO.ofExcept (check ownRepository (get terms "repository")))
  let branch := text (← IO.ofExcept (check treePath (get terms "branch")))
  let git ← mirror desk.home desk.source repository
  fetched git repository s!"refs/heads/{branch}"
  let revision := strip (← done "git" (git ++ ["rev-parse", "FETCH_HEAD"]))
  let whole := kind.id == Forms.settlement.id
  let start := text (get (((if whole then opened else earlier.getLast?)).getD .null) "revision")
  let commits ← if start.isEmpty then pure [] else
    lines <$> done "git" (git ++ ["rev-list", dashes ++ "reverse", s!"{start}..{revision}"])
  let kept ← if start.isEmpty then pure true else
    (·.1 == 0) <$> ran "git" (git ++ ["merge-base", dashes ++ "is-ancestor", start, revision])
  append desk register [("form", .str "supervision"), ("kind", .str kind.id), ("run", run), ("place", place), ("answer", answer),
    ("revision", .str revision), ("rewritten", .bool !kept),
    ("commits", if whole then .arr (commits.map (verdictOn register repository)).toArray else toJson commits)]

/-- Who reads a filed request, for the texts at the gates. -/
def reads : String :=
  "The service review-queue on rack reads each filed request by itself, with two models that the author does not choose."

/-- What a command says while its request is read. `again` is the command that waits for the same request. -/
def waiting (number again : String) : String :=
  s!"Request {number} is filed. {reads} This command waits for both verdicts, often 10 to 20 minutes. "
    ++ s!"If your harness stops it first, run {again}: it waits for the same request. Nobody has to start anything."

/-- The clerk's command. It takes the name of the form and reads the form from its input. The user that
called it decides which form it takes. -/
def serve (desk : Desk) (arguments : List String) : IO Unit := do
  let kind ← match arguments with
    | ["request"] => pure Form.request
    | ["review"] => pure Form.review
    | ["assign"] => pure Form.assignment
    | ["supervise"] => pure Form.supervision
    | _ => refused ("Use clerk request, clerk review, clerk assign or clerk supervise, with the form as JSON on its input.")
  demand (files desk.role kind) s!"{desk.filer} does not file this form."
  let form ← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd))
  IO.Process.setCurrentDir desk.home
  let lock ← IO.FS.Handle.mk (desk.home / "lock") .append
  lock.lock
  let register ← entriesOf desk.trust
  let number ← match kind with
    | .request => request desk register form
    | .review => review desk register form
    | .assignment => assignment desk register form
    | .supervision => supervision desk register form
  lock.unlock
  IO.println number

end OpenMath.Clerk
