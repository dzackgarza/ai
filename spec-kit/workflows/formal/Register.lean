import Contract
import Orchestrator
import Forms

/-! The register of requests and reviews. The clerk is a user of its own on the review host. It alone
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

structure Requirement where
  met : Bool
  shown : Bool
deriving DecidableEq, Repr

/-- What a reviewer returned. `shown` holds when the clerk found the cited file in the reviewed
revision. -/
structure Answer where
  aligned : Bool
  requirements : List Requirement
  holding : Bool
deriving Repr

def judge (answer : Answer) : Outcome :=
  if answer.aligned && !answer.holding && !answer.requirements.isEmpty
      && answer.requirements.all fun found => found.met && found.shown then .aligned
  else .adverse

/-- One subject has one request, and one request has at most one review. -/
structure Situation where
  requested : Bool
  review : Option Outcome
deriving Repr

inductive Move where
  | request
  | wait
  | correct
  | accept
deriving DecidableEq, Repr

def decide (found : Situation) : Move :=
  if !found.requested then .request else
  match found.review with
  | none => .wait
  | some .adverse => .correct
  | some .aligned => .accept

inductive Role where
  | worker
  | reviewer
deriving DecidableEq, Repr

inductive Form where
  | request
  | review
deriving DecidableEq, Repr

/-- The reviewer files reviews. Every other user files requests. -/
def files : Role → Form → Bool
  | .worker, .request => true
  | .reviewer, .review => true
  | _, _ => false

/-- A review passes only when the reviewer says so, holds nothing back, and shows each requirement in
the reviewed files. -/
theorem aligned_shown {answer : Answer} (passes : judge answer = .aligned) :
    answer.aligned = true ∧ answer.holding = false ∧ answer.requirements ≠ []
      ∧ ∀ found ∈ answer.requirements, found.met = true ∧ found.shown = true := by
  unfold judge at passes
  split at passes
  · rename_i good
    simp only [Bool.and_eq_true, Bool.not_eq_true', List.isEmpty_eq_false_iff, List.all_eq_true] at good
    exact ⟨good.1.1.1, good.1.1.2, good.1.2, good.2⟩
  · cases passes

theorem accepted_iff (found : Situation) :
    decide found = .accept ↔ found.requested = true ∧ found.review = some .aligned := by
  unfold decide
  cases found.requested <;> simp
  split <;> simp_all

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
  reviewer : List String
  pause : UInt32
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

def requestOf (register : List Json) (subject : Json) : Option Json :=
  register.find? fun entry => get entry "form" == .str "request" && get entry "subject" == subject

def reviewOf (register : List Json) (request : Json) : Option Json :=
  register.find? fun entry => get entry "form" == .str "review" && get entry "request" == get request "number"
    && get entry "unfinished" == .null

def outcomeOf (review : Json) : Outcome := if get review "outcome" == .str "aligned" then .aligned else .adverse

def situation (register : List Json) (subject : Json) : Situation :=
  match requestOf register subject with
  | none => { requested := false, review := none }
  | some request => { requested := true, review := (reviewOf register request).map outcomeOf }

def ownRepository : Schema := .text "GitHub repository of the owner" fun value =>
  value.startsWith "dzackgarza/" && (value.splitOn "/").length == 2
    && (value.drop 11).toString.all fun (c : Char) => c.isAlphanum || "._-".contains c

def runName : Schema := .text "run" fun value => !value.isEmpty && value.all fun (c : Char) => c.isAlphanum || "_-".contains c

def fileName : String → Bool := fun value =>
  !value.isEmpty && !value.startsWith "." && value.all fun (c : Char) => c.isAlphanum || "._-".contains c

def subjectForm : Schema := .record "subject" true [
  need "phase" (among ["contribution", "design", "spec", "plan", "statement", "result", "delivery", "causal"]),
  need "repository" ownRepository, need "runs" (.list runName), need "unit" stated, need "revision" (.optional revision),
  need "commits" (.optional (.list revision)), need "authority" (.list stated), need "policies" (.list stated),
  need "request" (.optional sha), need "files" (.map sha), need "withheld" (.list stated)]

def requestForm : Schema := .record "request" true [need "subject" subjectForm, need "files" (.map string)]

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

structure Desk where
  trust : Trust
  home : System.FilePath
  source : String
  filer : String
  role : Role

def lines (value : String) : List String := (value.splitOn "\n").filter fun line => !blank line

/-- The commits of a contribution are those that name one of its runs. The clerk reads them from GitHub. -/
def observed (desk : Desk) (subject : Json) : IO Json := do
  let repository := text (get subject "repository")
  let some revision := (get subject "revision").getStr?.toOption | return .null
  let git ← mirror desk.home desk.source repository
  let (code, _, problem) ← ran "git" (git ++ ["fetch", "-q", dashes ++ "filter=blob:none", "origin", revision])
  demand (code == 0) (s!"GitHub does not have commit {revision} of {repository}. Push the branch that holds it, then "
    ++ s!"repeat the command. {strip problem}")
  let commits ← match get subject "commits" with
    | .arr listed => do
      for commit in listed.toList.map text do
        demand ((← ran "git" (git ++ ["merge-base", dashes ++ "is-ancestor", commit, revision])).1 == 0)
          s!"Commit {commit} is not in the history of {revision}."
      pure (listed.toList.map text)
    | _ => do
      let runs := (rows (get subject "runs")).map text
      let log ← done "git" (git ++ ["log", dashes ++ "reverse",
        dashes ++ "format=%H %(trailers:key=Spec-Kit-Run,valueonly,separator=%x2C)", revision])
      let named := (lines log).filterMap fun line => match line.splitOn " " with
        | [commit, run] => if runs.contains run then some commit else none
        | _ => none
      demand (!named.isEmpty) (s!"No commit up to {revision} names one of the runs {", ".intercalate runs} in its "
        ++ "Spec-Kit-Run trailer. A review reads the commits of the work; commit through the workflow first.")
      pure named
  let base ← match commits.head? with
    | some first => do pure (strip (← done "git" (git ++ ["rev-parse", first ++ "^"])))
    | none => pure revision
  let others := (lines (← done "git" (git ++ ["rev-list", s!"{base}..{revision}"]))).filter fun found => !commits.contains found
  return Json.mkObj [("base", .str base), ("commits", toJson commits), ("others", toJson others)]

def present (desk : Desk) (subject : Json) (path : String) : IO Bool := do
  let some revision := (get subject "revision").getStr?.toOption | return path.isEmpty
  if path.isEmpty || path.startsWith "-" then return false
  let git ← mirror desk.home desk.source (text (get subject "repository"))
  return (← ran "git" (git ++ ["cat-file", "-e", s!"{revision}:{path}"])).1 == 0

def answered (desk : Desk) (subject answer : Json) : IO (Json × Outcome) := do
  if get subject "phase" != .str "contribution" then
    let found ← IO.ofExcept (check Forms.policies.schema answer)
    let judged := rows (get found "policies")
    demand (judged.map (get · "policy") == rows (get subject "policies"))
      "Judge each policy of the request once, in the order of policies.json."
    for entry in judged do
      demand (!(rows (get entry "evidence")).isEmpty) s!"{text (get entry "policy")} has no evidence locator."
      demand (get entry "result" == .str "pass" || !blank (text (get entry "finding")))
        s!"{text (get entry "policy")} failed without a finding."
    return (found, if judged.all fun entry => get entry "result" == .str "pass" then .aligned else .adverse)
  let found ← IO.ofExcept (check Forms.contribution.schema answer)
  let mut requirements : List Requirement := []
  for entry in rows (get found "requirements") do
    let shown ← present desk subject (text (get entry "path"))
    requirements := requirements ++ [{ met := get entry "status" == .str "met", shown }]
  let holding := (rows (get found "findings")).any fun finding => get finding "holding" == .bool true
  return (found, judge { aligned := get found "verdict" == .str "aligned", requirements, holding })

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

def request (desk : Desk) (register : List Json) (form : Json) : IO Nat := do
  let found ← IO.ofExcept (check requestForm form)
  let subject := get found "subject"
  if let some earlier := requestOf register subject then
    return natural (get earlier "number")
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
  let earlier := register.filter fun entry => get entry "form" == .str "request"
    && (rows (get (get entry "subject") "runs")).any runs.contains
  append desk register [("form", .str "request"), ("subject", subject), ("facts", facts),
    ("earlier", .arr (earlier.map (get · "number")).toArray)]

def review (desk : Desk) (register : List Json) (form : Json) : IO Nat := do
  demand ((entries form).all fun field => ["request", "reviewer", "answer", "unfinished"].contains field.1)
    "A review form holds request, reviewer and answer, or request and unfinished."
  let some asked := register.find? fun entry => get entry "form" == .str "request"
      && get entry "number" == get form "request"
    | refused s!"The register has no request {(get form "request").compress}."
  demand (reviewOf register asked).isNone
    s!"Request {(get form "request").compress} already has its review. A request takes one review."
  if get form "answer" == .null then
    demand (!blank (text (get form "unfinished"))) "Say why the review did not finish."
    return ← append desk register [("form", .str "review"), ("request", get form "request"),
      ("unfinished", get form "unfinished")]
  let reviewer ← IO.ofExcept (check reviewerForm (get form "reviewer"))
  let (answer, outcome) ← answered desk (get asked "subject") (get form "answer")
  append desk register [("form", .str "review"), ("request", get form "request"), ("reviewer", reviewer),
    ("answer", answer), ("outcome", .str (if outcome == .aligned then "aligned" else "adverse"))]

def startReviewer : String :=
  "The orchestrator starts the reviewer with: sudo -n -u agent-reviewer /usr/local/bin/review-request NUMBER"

/-- The clerk's command. It takes the name of the form and reads the form from its input. The user that
called it decides which form it takes. -/
def serve (desk : Desk) (arguments : List String) : IO Unit := do
  let kind ← match arguments with
    | ["request"] => pure Form.request
    | ["review"] => pure Form.review
    | _ => refused "Use clerk request or clerk review, with the form as JSON on its input."
  demand (files desk.role kind) s!"{desk.filer} does not file this form."
  let form ← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd))
  IO.Process.setCurrentDir desk.home
  let lock ← IO.FS.Handle.mk (desk.home / "lock") .append
  lock.lock
  let register ← entriesOf desk.trust
  let number ← match kind with
    | .request => request desk register form
    | .review => review desk register form
  lock.unlock
  IO.println number

end OpenMath.Clerk
