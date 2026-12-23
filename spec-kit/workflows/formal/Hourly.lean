import Wire

open Lean

namespace OpenMath.Hourly

open Wire

def word (c : Char) : Bool := c.isAlphanum || c == '_' || c == '.' || c == '-'

def render (repo kind : String) (number : Nat) : String :=
  s!"https://github.com/{repo}/{kind}/{number}"

def candidate (url : String) : Option (String × Nat) :=
  match url.splitOn "/" with
  | ["https:", "", "github.com", owner, name, _, digits] =>
    if owner.all word && name.all word && owner != "" && name != "" then
      digits.toNat?.map fun number => (s!"{owner}/{name}", number)
    else none
  | _ => none

def locator (kind url : String) : Except String (String × Nat) :=
  match candidate url with
  | some (repo, number) =>
    if number != 0 && render repo kind number == url then .ok (repo, number)
    else .error s!"Expected a canonical GitHub {kind} URL: {url}"
  | none => .error s!"Expected a canonical GitHub {kind} URL: {url}"

theorem locator_canonical {kind url repo : String} {number : Nat}
    (ok : locator kind url = .ok (repo, number)) :
    url = render repo kind number ∧ number ≠ 0 := by
  unfold locator at ok
  cases found : candidate url with
  | none => simp [found] at ok
  | some pair =>
    obtain ⟨name, count⟩ := pair
    simp only [found] at ok
    split at ok
    · rename_i holds
      simp only [Except.ok.injEq, Prod.mk.injEq] at ok
      obtain ⟨rfl, rfl⟩ := ok
      simp only [Bool.and_eq_true, bne_iff_ne, ne_eq, beq_iff_eq] at holds
      exact ⟨holds.2.symm, holds.1⟩
    · cases ok

inductive Mode where
  | fresh | owned | transfer
  deriving DecidableEq, Repr

def Mode.name : Mode → String
  | .fresh => "fresh" | .owned => "owned" | .transfer => "transfer"

instance : ToJson Mode := ⟨fun mode => mode.name⟩

instance : FromJson Mode where
  fromJson? value := do
    match [Mode.fresh, .owned, .transfer].find? (·.name == text value) with
    | some mode => pure mode
    | none => throw "Unknown assignment mode"

structure Assignment where
  issue : String
  mode : Mode
  base : String
  existing_pr : Option String
  blocked_pr : Option String
  deriving FromJson

structure Baseline where
  head : String
  draft : Bool
  base : String
  deriving FromJson, ToJson

structure Bound where
  issue : String
  mode : Mode
  base : String
  existing_pr : Option String
  blocked_pr : Option String
  baselines : List (String × Baseline)

instance : ToJson Bound where
  toJson bound := Json.mkObj [
    ("issue", bound.issue), ("mode", toJson bound.mode), ("base", bound.base),
    ("existing_pr", toJson bound.existing_pr), ("blocked_pr", toJson bound.blocked_pr),
    ("baselines", Json.mkObj (bound.baselines.map fun (url, baseline) => (url, toJson baseline)))]

instance : FromJson Bound where
  fromJson? value := do
    let baselines ← (entries (get value "baselines")).mapM fun (url, baseline) => do
      return (url, ← fromJson? baseline)
    return {
      issue := ← value.getObjValAs? String "issue", mode := ← value.getObjValAs? Mode "mode",
      base := ← value.getObjValAs? String "base", existing_pr := ← fromJson? (get value "existing_pr"),
      blocked_pr := ← fromJson? (get value "blocked_pr"), baselines }

structure Access where
  viewerPermission : String
  isArchived : Bool
  deriving FromJson

structure Reference where
  url : String
  deriving FromJson

structure Head where
  nameWithOwner : String
  deriving FromJson

structure Pull where
  state : String
  isDraft : Bool
  headRefOid : String
  headRefName : String
  headRepository : Head
  baseRefName : String
  changedFiles : Nat
  closingIssuesReferences : List Reference
  body : String
  deriving FromJson

structure Listed where
  closingIssuesReferences : List Reference
  deriving FromJson

structure Receipt where
  pr : String
  head : String
  checkout : String
  evidence : String
  native_runs : List String
  trivial_reason : Option String
  deriving FromJson

structure Run where
  status : String
  workflow_id : String
  inputs : Json
  deriving FromJson

def writable (access : Access) : Bool :=
  !access.isArchived && ["ADMIN", "MAINTAIN", "WRITE"].contains access.viewerPermission

def linked (references : List Reference) (issue : String) : Bool :=
  references.any fun reference => reference.url.toLower == issue.toLower

def targets (a : Assignment) : List String :=
  ((a.existing_pr.toList ++ (if a.mode = .transfer then a.blocked_pr.toList else [])).filter
    (· != "")).eraseDups

def admit (a : Assignment) (deferred : List String) : Except String (String × Nat) := do
  let owner ← locator "issues" a.issue
  refuse [
    (a.base != "", "Required target branch is missing"),
    (!deferred.contains a.issue,
      "This issue was deferred in the current run; select another actionable issue"),
    (a.mode != .transfer || a.blocked_pr.isSome, "Transferred work names no blocked PR"),
    (a.mode != .fresh || a.existing_pr.isNone, "Fresh work must not take an existing PR")]
  discard <| (targets a).mapM (locator "pull")
  return owner

def numbered (value : Json) (number : Nat) : Bool :=
  match value.getNat? with
  | .ok found => found == number
  | .error _ => false

def owns (a : Assignment) (repo : String) (number : Nat) (claims : List (String × Json)) : Bool :=
  let existing := a.existing_pr.bind fun url => (locator "pull" url).toOption.map (·.2)
  claims.any fun (key, item) =>
    get item "owner" == .str "implementation" &&
    (get item "issue" == .str a.issue
      || (numbered (get item "issue") number && key.startsWith (repo ++ "#"))
      || (key == s!"{repo}#{number}" && get item "issue" == .null)) &&
    (a.existing_pr.isNone || get item "pr_url" == toJson a.existing_pr
      || existing.any (numbered (get item "pr")))

def transferred (a : Assignment) (claims : List (String × Json)) : Bool :=
  claims.any fun (_, item) =>
    get item "owner" == .str "implementation" && get item "repair_issue" == .str a.issue &&
    get item "blocked_pr" == toJson a.blocked_pr

structure Target where
  url : String
  repository : String
  access : Access
  pull : Pull

structure Facts where
  access : Access
  issueState : String
  claims : List (String × Json)
  pulls : List Target
  competing : List Listed

def bindChecks (a : Assignment) (repo : String) (number : Nat) (f : Facts) : List (Bool × String) :=
  [(writable f.access, s!"Repository {repo} is archived or not writable"),
   (f.issueState == "OPEN", "Issue is no longer open"),
   match a.mode with
   | .fresh => (a.existing_pr.isNone, "Fresh work must not take an existing PR")
   | .transfer => (transferred a f.claims,
       "No explicit implementation transfer for this issue and blocked PR")
   | .owned => (owns a repo number f.claims, "No implementation ownership for the existing work")] ++
  (f.pulls.flatMap fun target => [
    (writable target.access, s!"Repository {target.repository} is archived or not writable"),
    (target.pull.state == "OPEN", s!"PR is not open: {target.url}")]) ++
  [(a.mode != .fresh || f.competing.all fun pull => !linked pull.closingIssuesReferences a.issue,
    "An open PR already closes this issue")]

def bindable (a : Assignment) (repo : String) (number : Nat) (f : Facts) : Except String Bound := do
  refuse (bindChecks a repo number f)
  return {
    issue := a.issue, mode := a.mode, base := a.base, existing_pr := a.existing_pr,
    blocked_pr := if a.mode = .transfer then a.blocked_pr else none,
    baselines := f.pulls.map fun target =>
      (target.url, { head := target.pull.headRefOid, draft := target.pull.isDraft,
                     base := target.pull.baseRefName }) }

theorem bindable_checked {a : Assignment} {repo : String} {number : Nat} {f : Facts} {b : Bound}
    (ok : bindable a repo number f = .ok b) : refusal (bindChecks a repo number f) = none := by
  unfold bindable at ok
  cases checked : refuse (bindChecks a repo number f) with
  | error reason => simp [checked, bind, Except.bind] at ok
  | ok done => exact refuse_ok checked

theorem bound_is_open {a : Assignment} {repo : String} {number : Nat} {f : Facts} {b : Bound}
    (ok : bindable a repo number f = .ok b) :
    writable f.access = true ∧ f.issueState = "OPEN" ∧
      ∀ target ∈ f.pulls, writable target.access = true ∧ target.pull.state = "OPEN" := by
  have checked := bindable_checked ok
  refine ⟨accepted checked
    (check := (writable f.access, s!"Repository {repo} is archived or not writable"))
    (by simp [bindChecks]), ?_, ?_⟩
  · simpa using accepted checked (check := (f.issueState == "OPEN", "Issue is no longer open"))
      (by simp [bindChecks])
  · intro target member
    have inside : ∀ check ∈ [
        (writable target.access, s!"Repository {target.repository} is archived or not writable"),
        (target.pull.state == "OPEN", s!"PR is not open: {target.url}")],
        check ∈ bindChecks a repo number f := by
      intro check own
      simp only [bindChecks, List.mem_append, List.mem_flatMap]
      exact .inl (.inr ⟨target, member, own⟩)
    exact ⟨accepted checked (inside
        (writable target.access, s!"Repository {target.repository} is archived or not writable")
        (by simp)),
      by simpa using accepted checked (inside
        (target.pull.state == "OPEN", s!"PR is not open: {target.url}") (by simp))⟩

theorem fresh_is_new {a : Assignment} {repo : String} {number : Nat} {f : Facts} {b : Bound}
    (ok : bindable a repo number f = .ok b) (fresh : a.mode = .fresh) :
    a.existing_pr = none ∧ ∀ pull ∈ f.competing, linked pull.closingIssuesReferences a.issue = false := by
  have checked := bindable_checked ok
  constructor
  · have first := accepted checked
      (check := (a.existing_pr.isNone, "Fresh work must not take an existing PR"))
      (by simp [bindChecks, fresh])
    simpa using first
  · have last := accepted checked
      (check := (a.mode != .fresh || f.competing.all fun pull => !linked pull.closingIssuesReferences a.issue,
        "An open PR already closes this issue")) (by simp [bindChecks])
    simpa [fresh] using last

def hex40 (s : String) : Bool :=
  s.length == 40 && s.all fun c => c.isDigit || ('a' ≤ c && c ≤ 'f')

structure Remote where
  pull : Pull
  branch : String
  comments : List String

def deliveryChecks (b : Bound) (r : Receipt) (pullRepo issueRepo : String) (x : Remote) :
    List (Bool × String) :=
  let baseline := b.baselines.lookup r.pr
  [(hex40 r.head, "Expected exact tested commit SHA"),
   (x.pull.state == "OPEN" && !x.pull.isDraft, "Delivery must be an open non-draft PR"),
   (x.pull.headRefOid == r.head, "Remote PR head differs from the tested commit"),
   (decide (0 < x.pull.changedFiles) && x.pull.baseRefName == b.base,
     "PR has no changes or wrong target branch"),
   (x.pull.headRepository.nameWithOwner.toLower == pullRepo.toLower,
     "PR head is not in the owning repository"),
   (x.branch == r.head, "Remote branch differs from the tested commit"),
   (baseline.all fun old => r.head != old.head || (old.draft && !x.pull.isDraft),
     "Existing PR has neither a new tested head nor a draft-to-ready transition")] ++
  (if b.mode = .transfer ∧ b.blocked_pr = some r.pr then
    [(baseline.any fun old => r.head != old.head, "Transferred repair must advance the original PR"),
     (x.comments.any fun body => within r.head body && within r.pr body,
       "Repair issue does not link the new head and original PR")]
   else
    [(linked x.pull.closingIssuesReferences b.issue, "PR does not close the bound issue"),
     if b.mode = .transfer then
       (b.blocked_pr.any fun blocked => within blocked x.pull.body,
         "Separate repair PR does not link the blocked PR")
     else (pullRepo.toLower == issueRepo.toLower, "PR belongs to a different repository")]) ++
  [(b.existing_pr.all fun existing => existing == "" || existing == r.pr,
    "Delivery duplicates the bound existing PR")]

theorem delivered_commit {b : Bound} {r : Receipt} {pullRepo issueRepo : String} {x : Remote}
    (ok : refusal (deliveryChecks b r pullRepo issueRepo x) = none) :
    x.pull.state = "OPEN" ∧ x.pull.isDraft = false ∧ x.pull.headRefOid = r.head ∧
      x.branch = r.head ∧ x.pull.baseRefName = b.base ∧ 0 < x.pull.changedFiles := by
  have live := accepted ok
    (check := (x.pull.state == "OPEN" && !x.pull.isDraft, "Delivery must be an open non-draft PR"))
    (by simp [deliveryChecks])
  have head := accepted ok
    (check := (x.pull.headRefOid == r.head, "Remote PR head differs from the tested commit"))
    (by simp [deliveryChecks])
  have change := accepted ok
    (check := (decide (0 < x.pull.changedFiles) && x.pull.baseRefName == b.base,
      "PR has no changes or wrong target branch"))
    (by simp [deliveryChecks])
  have branch := accepted ok
    (check := (x.branch == r.head, "Remote branch differs from the tested commit"))
    (by simp [deliveryChecks])
  simp only [Bool.and_eq_true, beq_iff_eq, Bool.not_eq_true', decide_eq_true_eq] at live head change branch
  exact ⟨live.1, live.2, head, branch, change.2, change.1⟩

theorem existing_pull_reused {b : Bound} {r : Receipt} {pullRepo issueRepo : String} {x : Remote}
    {url : String} (ok : refusal (deliveryChecks b r pullRepo issueRepo x) = none)
    (bound : b.existing_pr = some url) (named : url ≠ "") : r.pr = url := by
  have same := accepted ok
    (check := (b.existing_pr.all fun existing => existing == "" || existing == r.pr,
      "Delivery duplicates the bound existing PR"))
    (by simp [deliveryChecks])
  simp only [bound, Option.all_some, Bool.or_eq_true, beq_iff_eq] at same
  exact (same.resolve_left named).symm

theorem existing_pull_advanced {b : Bound} {r : Receipt} {pullRepo issueRepo : String} {x : Remote}
    {old : Baseline} (ok : refusal (deliveryChecks b r pullRepo issueRepo x) = none)
    (known : b.baselines.lookup r.pr = some old) (ready : old.draft = false) : r.head ≠ old.head := by
  have moved := accepted ok
    (check := ((b.baselines.lookup r.pr).all fun old => r.head != old.head || (old.draft && !x.pull.isDraft),
      "Existing PR has neither a new tested head nor a draft-to-ready transition"))
    (by simp [deliveryChecks])
  simpa [known, ready] using moved

def owning := ["owner-sdd", "writing", "source-transfer", "mathematical-monograph", "research-task"]

def runName (s : String) : Bool := s != "" && s.all fun c => c.isAlphanum || c == '-'

structure Local where
  present : Bool
  head : String
  dirty : Bool
  runs : List (String × Run)

def localChecks (b : Bound) (r : Receipt) (identity : String) (l : Local) : List (Bool × String) :=
  [(l.present, "Retain the actual isolated checkout until verification"),
   (l.head == r.head, "Local checkout does not contain the tested commit"),
   (!l.dirty, "Tracked changes remain outside the published commit"),
   (!blank r.evidence, "Actual acceptance evidence locator is missing"),
   (!r.native_runs.isEmpty || !blank (r.trivial_reason.getD ""),
     "Owning native workflow completion or authorized trivial exception required")] ++
  l.runs.flatMap fun (id, run) => [
    (run.status == "completed", s!"Owning native run {id} is not complete"),
    (owning.contains run.workflow_id, "Not an implementation-owning native workflow"),
    (run.workflow_id == "research-task"
      || [identity, b.issue].contains (text (get run.inputs "work_unit")),
      "Native run owns a different issue")]

theorem local_commit {b : Bound} {r : Receipt} {identity : String} {l : Local}
    (ok : refusal (localChecks b r identity l) = none) :
    l.present = true ∧ l.head = r.head ∧ l.dirty = false ∧
      ∀ row ∈ l.runs, row.2.status = "completed" ∧ row.2.workflow_id ∈ owning := by
  have present := accepted ok
    (check := (l.present, "Retain the actual isolated checkout until verification"))
    (by simp [localChecks])
  have head := accepted ok
    (check := (l.head == r.head, "Local checkout does not contain the tested commit"))
    (by simp [localChecks])
  have clean := accepted ok
    (check := (!l.dirty, "Tracked changes remain outside the published commit"))
    (by simp [localChecks])
  simp only [beq_iff_eq, Bool.not_eq_true'] at head clean
  refine ⟨present, head, clean, ?_⟩
  intro row member
  have inside : ∀ check ∈ [
      (row.2.status == "completed", s!"Owning native run {row.1} is not complete"),
      (owning.contains row.2.workflow_id, "Not an implementation-owning native workflow"),
      (row.2.workflow_id == "research-task"
        || [identity, b.issue].contains (text (get row.2.inputs "work_unit")),
        "Native run owns a different issue")],
      check ∈ localChecks b r identity l := by
    intro check own
    simp only [localChecks, List.mem_append, List.mem_flatMap]
    exact .inr ⟨row, member, own⟩
  exact ⟨by simpa using accepted ok (inside
      (row.2.status == "completed", s!"Owning native run {row.1} is not complete") (by simp)),
    by simpa using accepted ok (inside
      (owning.contains row.2.workflow_id, "Not an implementation-owning native workflow") (by simp))⟩

abbrev Step := ExceptT String IO

def gh (α : Type) [FromJson α] (args : Array String) : Step α := do
  let out ← IO.Process.output { cmd := "timeout", args := #["20", "gh"] ++ args }
  if out.exitCode != 0 then
    throw s!"gh {" ".intercalate args.toList} exited {out.exitCode}: {out.stderr.trimAscii}"
  MonadExcept.ofExcept (Json.parse out.stdout >>= fromJson?)

def load (α : Type) [FromJson α] (path : System.FilePath) : Step α := do
  MonadExcept.ofExcept (Json.parse (← IO.FS.readFile path) >>= fromJson?)

def deferred (path : System.FilePath) : Step (List String) := do
  if ← path.pathExists then
    MonadExcept.ofExcept (fromJson? (get (← load Json path) "issues"))
  else
    return []

def pullFields :=
  "url,state,isDraft,headRefOid,headRefName,headRepository,baseRefName,changedFiles,closingIssuesReferences,body"

def view (url : String) : Step (String × Pull) := do
  let (repo, number) ← MonadExcept.ofExcept (locator "pull" url)
  return (repo, ← gh Pull #["pr", "view", toString number, "-R", repo, "--json", pullFields])

def access (repo : String) : Step Access :=
  gh Access #["repo", "view", repo, "--json", "viewerPermission,isArchived"]

def bind (directory : System.FilePath) : Step Json := do
  let a ← load Assignment (directory / "assignment.json")
  let (repo, number) ← MonadExcept.ofExcept (admit a (← deferred (directory / "deferred.json")))
  let issueAccess ← access repo
  let issue ← gh Json #["issue", "view", toString number, "-R", repo, "--json", "url,state"]
  let claims ← if a.mode = .fresh then pure [] else do
    let some home ← IO.getEnv "HOME" | throw "HOME is not set"
    pure (entries (← load Json (System.FilePath.mk home / ".local/state/hourly-pr-review/state.json")))
  let pulls ← (targets a).mapM fun url => do
    let (repository, pull) ← view url
    return ({ url, repository, access := ← access repository, pull } : Target)
  let competing ← if a.mode = .fresh then
      gh (List Listed) #["pr", "list", "-R", repo, "--state", "open", "--limit", "100", "--json",
        "url,closingIssuesReferences"]
    else pure []
  let bound ← MonadExcept.ofExcept (bindable a repo number
    { access := issueAccess, issueState := text (get issue "state"), claims, pulls, competing })
  IO.FS.writeFile (directory / "bound.json") ((toJson bound).pretty ++ "\n")
  return (toJson bound).setObjVal! "ready" true

def encode (branch : String) : String :=
  String.join (branch.toUTF8.toList.map fun byte =>
    let c := Char.ofNat byte.toNat
    if byte < 128 && (c.isAlphanum || "_.-~/".contains c) then c.toString
    else "%" ++ (String.ofList [Nat.digitChar (byte.toNat / 16), Nat.digitChar (byte.toNat % 16)]).toUpper)

def verify (directory : System.FilePath) : Step Json := do
  let bound ← load Bound (directory / "bound.json")
  let r ← load Receipt (directory / "delivery.json")
  let checkout : System.FilePath := r.checkout
  let present := checkout.isAbsolute && (← checkout.isDir)
  let git := fun (args : Array String) => do
    let out ← IO.Process.output { cmd := "timeout", args := #["20", "git", "-C", r.checkout] ++ args }
    if out.exitCode != 0 then throw (s!"git exited {out.exitCode}: {out.stderr.trimAscii}" : String)
    pure (toString out.stdout.trimAscii)
  let head ← if present then git #["rev-parse", "HEAD"] else pure ""
  let dirty ← if present then (do return (← git #["status", "--porcelain", "-uno"]) != "") else pure false
  unless r.native_runs.all runName do throw "Invalid native run ID"
  let runs ← if present then r.native_runs.mapM fun (id : String) => do
      return (id, ← load Run (checkout / ".specify/workflows/runs" / id / "state.json"))
    else pure []
  let (issueRepo, number) ← MonadExcept.ofExcept (locator "issues" bound.issue)
  MonadExcept.ofExcept (refuse (localChecks bound r s!"{issueRepo}#{number}" { present, head, dirty, runs }))
  unless hex40 r.head do throw "Expected exact tested commit SHA"
  let (pullRepo, pull) ← view r.pr
  let reference ← tryCatch
    (gh Json #["api", s!"repos/{pullRepo}/git/ref/heads/{encode pull.headRefName}"])
    fun _ => pure .null
  let comments ← if bound.mode = .transfer ∧ bound.blocked_pr = some r.pr then do
      let listed ← gh Json #["issue", "view", toString number, "-R", issueRepo, "--json", "comments"]
      pure ((rows (get listed "comments")).map fun comment => text (get comment "body"))
    else pure []
  MonadExcept.ofExcept (refuse (deliveryChecks bound r pullRepo issueRepo
    { pull, branch := text (get (get reference "object") "sha"), comments }))
  return Json.mkObj [("verified", true), ("pr", r.pr), ("head", r.head), ("issue", bound.issue),
    ("branch", pull.headRefName)]

def defer (directory : System.FilePath) : Step Json := do
  let bound ← load Bound (directory / "bound.json")
  let path := directory / "deferred.json"
  let issues ← deferred path
  if issues.contains bound.issue then throw "Issue already deferred in this run"
  IO.FS.writeFile path ((Json.mkObj [("issues", toJson (issues ++ [bound.issue]))]).pretty ++ "\n")
  return Json.mkObj [("deferred", bound.issue)]

def main : List String → IO UInt32
  | [operation, run] => do
    let some handler := [("bind", bind), ("verify", verify), ("defer", defer)].lookup operation
      | do IO.eprintln "usage: flow hourly bind|verify|defer RUN"; return 2
    let directory := System.FilePath.mk ".specify/workflows/runs" / run
    let result ← try (handler directory).run catch error => pure (.error (toString error))
    match result with
    | .ok value =>
      IO.println value.compress
      return 0
    | .error reason =>
      if operation == "defer" then
        IO.eprintln reason
        return 1
      IO.println (Json.mkObj [
        (if operation == "bind" then "ready" else "verified", false), ("reason", reason)]).compress
      return 0
  | _ => do
    IO.eprintln "usage: flow hourly bind|verify|defer RUN"
    return 2

end OpenMath.Hourly
