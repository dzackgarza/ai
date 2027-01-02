import Driver
import Ownership

open Lean

namespace OpenMath.Owners

open Wire Orchestrator Ownership

/-- One branch of the project's push remote holds the table of open runs, since that remote is the only
place that all worktrees, clones and machines share. Each change is a commit on the tip that it was read
from, so the remote takes one of two changes made at once and refuses the other. -/
def branch : String := "refs/heads/unit-owners"

/-- A run without a sign of life for this many seconds loses its work to the next start: its container can
be gone. A run that comes back meanwhile keeps the work when nobody took it. -/
def patience : Nat := 6 * 3600

def owning : List String :=
  ["owner-sdd", "writing", "source-transfer", "mathematical-monograph", "research-task", "workflow-design",
   "decompose", "research-plan", "statement-construction", "systemic-investigation"]

def taskWork : List String := ["owner-sdd", "research-task"]

def git (arguments : List String) (input : String := "") : IO (Except String String) := do
  let out ← IO.Process.output { cmd := "git", args := arguments.toArray, env := #[("GIT_TERMINAL_PROMPT", some "0")] }
    (some input)
  return if out.exitCode == 0 then .ok (strip out.stdout) else .error (strip out.stderr)

def moment (seconds : Nat) : IO String := do
  let out ← IO.Process.output { cmd := "date", args := #["-u", "-d", s!"@{seconds}", "+%Y-%m-%dT%H:%M:%SZ"] }
  return strip out.stdout

def clock : IO Nat := do
  match (← Driver.moment "+%s").toNat? with
  | some seconds => return seconds
  | none => throw (IO.userError "The clock gives no time.")

/-- The work that a run of this workflow owns. An investigation exists beside the run that it examines. -/
def entry (workflow identity : String) (feature : Option String) (tasks : List String) (run : String) (at_ : Nat) :
    Entry :=
  let byTask := taskWork.contains workflow && !tasks.isEmpty
  { identity := if workflow == "systemic-investigation" then s!"investigation of {identity}" else identity,
    feature := if byTask then feature.getD "" else "", tasks := if byTask then tasks else [], run, at_ }

def row (found : Entry) : Json :=
  Json.mkObj [("run", .str found.run), ("identity", .str found.identity), ("feature", .str found.feature),
    ("tasks", toJson found.tasks), ("at", toJson found.at_)]

def read (found : Json) : Except String Entry := do
  let at_ ← (← found.getObjVal? "at").getNat?
  let tasks : List String ← fromJson? (← found.getObjVal? "tasks")
  return { identity := text (get found "identity"), feature := text (get found "feature"), tasks,
           run := text (get found "run"), at_ }

def tipOf (url : String) : IO (Except String String) := do
  return (← git ["ls-remote", url, branch]).map fun listed => (listed.splitOn "\t").headD ""

def tableOf (url tip : String) : IO (Except String (List Entry)) := do
  if tip.isEmpty then return .ok []
  if let .error _ ← git ["cat-file", "-e", tip] then
    if let .error problem ← git ["fetch", "--quiet", "--no-tags", "--no-write-fetch-head", url, branch] then
      return .error problem
  let shown ← git ["show", "-s", "--format=%b", tip]
  return do
    let content ← shown
    (← (← Json.parse content).getArr?).toList.mapM read

def write (url tip subject : String) (held : List Entry) : IO (Except String Unit) := do
  let .ok tree ← git ["mktree"] | return .error "git mktree failed"
  let content := s!"{subject} [skip ci]\n\n{(Json.arr (held.map row).toArray).compress}\n"
  match ← git (["commit-tree", tree] ++ (if tip.isEmpty then [] else ["-p", tip])) content with
  | .error problem => return .error problem
  | .ok commit =>
    return (← git ["push", "--quiet", "--no-verify", url, s!"{commit}:{branch}"]).map fun _ => ()

inductive Outcome where
  | held
  | owned (other : Entry)
  | unknown (reason : String)

/-- Changes the table on the remote: reads it, decides, and writes it on the tip that it read; when another
change came first, again from the start. -/
partial def change (url subject : String) (next : List Entry → IO (Except Entry (Option (List Entry)))) : IO Outcome := do
  match ← tipOf url with
  | .error problem => return .unknown problem
  | .ok tip =>
    match ← tableOf url tip with
    | .error problem => return .unknown problem
    | .ok held =>
      match ← next held with
      | .error other => return .owned other
      | .ok none => return .held
      | .ok (some changed) =>
        match ← write url tip subject changed with
        | .ok _ => return .held
        | .error problem =>
          match ← tipOf url with
          | .ok now => if now == tip then return .unknown problem else change url subject next
          | .error problem => return .unknown problem

def notice (what : String) (reason : String) : IO Unit :=
  IO.eprintln (s!"{what} is not entered in the table of owners on the push remote, so a run in another clone "
    ++ s!"can take the same work: {reason}")

def described (other : Entry) : IO String := do
  let scope := if other.tasks.isEmpty then other.identity else s!"{other.identity}, {other.feature}:{",".intercalate other.tasks}"
  return s!"run {other.run} ({scope}; last sign of life {← moment other.at_})"

/-- A run of this clone that is over, although its entry is still in the table. -/
def over (run : String) : IO Bool := do
  match ← (IO.FS.readFile ((".specify/workflows/runs" : System.FilePath) / run / "state.json")).toBaseIO with
  | .ok content => return match Json.parse content with
    | .ok state => ["completed", "aborted"].contains (text (get state "status"))
    | .error _ => false
  | .error _ => return false

def hold (url : String) (mine : Entry) (replaces : List String) : IO Outcome :=
  change url s!"{mine.run} owns {mine.identity}" fun held => do
    let ended := replaces ++ (← (held.map (·.run)).filterM over)
    let rule : Ownership.Rule := { ended, now := mine.at_, patience }
    return (take rule mine held).map fun changed => if stale rule mine held then some changed else none

/-- Enters the work of a new run before the run exists, or refuses the start. -/
def admit (url : String) (mine : Entry) (replaces : List String) : IO Unit := do
  match ← hold url mine replaces with
  | .held => return
  | .unknown reason => notice s!"Run {mine.run}" reason
  | .owned other =>
    throw (IO.userError (s!"\x01Another worktree, clone or machine owns this work: {← described other}. "
      ++ "Continue that run where it is. If its place no longer exists, this start succeeds from "
      ++ s!"{← moment (other.at_ + patience)} on, when its entry lapses; take other ready work until then."))

/-- Before a run changes the project it still owns its work, and its entry shows that it is alive. -/
def keep (url : String) (mine : Entry) : IO Unit := do
  match ← hold url mine [] with
  | .held => return
  | .unknown reason => notice s!"Run {mine.run}" reason
  | .owned other =>
    throw (IO.userError (s!"Run {mine.run} no longer owns this work: {← described other} took it, since this run "
      ++ "gave no sign of life for too long. Nothing of this run goes to main. Push what is worth keeping to a work "
      ++ s!"branch, name that branch to the owner of {other.run}, and end this run."))

def drop (url run : String) : IO Unit := do
  let ended := fun (held : List Entry) => pure (f := IO) <| Except.ok (if held.any (·.run == run) then some (release run held) else none)
  if let .unknown reason ← change url s!"{run} ended" ended then
    IO.eprintln s!"Run {run} ended, and its entry in the table of owners stays until it lapses: {reason}"

/-- A finished unit stays off main until its milestone is complete. Its commits are on this branch of the push
remote meanwhile, so that they outlive the checkout that made them. -/
def waiting (run : String) : String := s!"refs/heads/held-units/{run}"

def store (url run commit : String) : IO (Except String Unit) := do
  let ref := waiting run
  if let .error reason ← git ["push", "--quiet", "--no-verify", url, s!"{commit}:{ref}"] then
    return .error reason
  match ← git ["ls-remote", url, ref] with
  | .error reason => return .error reason
  | .ok listed =>
    if listed == s!"{commit}\t{ref}" then return .ok ()
    return .error s!"Remote did not confirm {commit} at {ref}."

/-- The commits are on main now. -/
def unstore (url run published : String) : IO Unit := do
  let ref := waiting run
  let .ok listed ← git ["ls-remote", url, ref] | return
  if listed.isEmpty then return
  let [tip, _] := listed.splitOn "\t" | return
  if let .error _ ← git ["merge-base", "--is-ancestor", tip, published] then
    IO.eprintln s!"Run {run} still has work on {ref} outside the published history. Reconcile {tip}."
    return
  if let .error reason ← git ["push", "--quiet", "--no-verify", s!"--force-with-lease={ref}:{tip}", url, s!":{ref}"] then
    IO.eprintln s!"The commits of {run} are on main, and the branch {waiting run} that kept them is no longer needed: {reason}"

def fresh : IO String := do
  let bytes ← IO.getRandomBytes 4
  return String.join (bytes.toList.map fun byte =>
    let digits := Nat.toDigits 16 byte.toNat
    String.ofList (if digits.length == 1 then '0' :: digits else digits))

end OpenMath.Owners
