import RegisterDesk
import SpeckitBase

open Lean
open OpenMath.Wire

/-! The gate that accepts a contribution. The program computes what is reviewed from the run and the
history. It reads the answer only from the clerk's register, so the agent that did the work supplies
neither the subject nor the verdict. -/

namespace OpenMath.Contribution

open OpenMath.Proof (refused)

def gates : List String := ["audit-contribution", "independent-review"]

/-- The run and the runs that it continues. -/
partial def runsOf (run : String) (seen : List String := []) : IO (List String) := do
  if seen.contains run || !(← Stage.isFile (Stage.runs / run / "state.json")) then return seen
  let earlier := text (get (get (← Stage.stateOf run) "inputs") "supersedes")
  if earlier.isEmpty then return seen ++ [run]
  runsOf earlier (seen ++ [run])

/-- The commits in a range that name one of the runs. In a repository without native delivery a commit
has no such line, so there every commit since the first run started belongs to the work. -/
def commitsOf (runs range : List String) : IO (List String) := do
  if (← Stage.destination).isNone then
    let some first := runs.getLast? | return []
    let started := text (get (← Stage.stateOf first) "created_at")
    return Stage.outputLines (← Stage.git (["rev-list", "--reverse", s!"--since={started}"] ++ range))
  let log ← Stage.git (["log", "--reverse",
    "--format=%H %(trailers:key=Spec-Kit-Run,valueonly,separator=%x2C)"] ++ range)
  return (Stage.outputLines log).filterMap fun line => match line.splitOn " " with
    | [commit, run] => if runs.contains run then some commit else none
    | _ => none

def locator (value : String) : String :=
  match Speckit.issueOf value with
  | some (slug, number) => s!"https://github.com/{slug}/issues/{number}"
  | none => value

def subject (run : String) : IO Json := do
  let state ← Stage.stateOf run
  let claim ← Stage.runContext run state
  let runs ← runsOf run
  let named ← Stage.destination
  let remote := named.getD "origin"
  let repository := Stage.remoteSlug (← Stage.git ["remote", "get-url", "--push", remote])
  let commits ← commitsOf runs ["HEAD"]
  let request := Stage.runs / run / "request.md"
  let digest ← if ← Stage.isFile request then pure (Json.str (← Orchestrator.fileDigest request)) else pure .null
  let tasks := if claim.tasks.isEmpty then "" else ":" ++ ",".intercalate claim.tasks
  let place := (claim.feature.map (· ++ tasks)).getD ""
  let stated := [locator claim.identity, place, locator (text (get (get state "inputs") "plan_authority"))]
  let revision ← if commits.isEmpty then pure Json.null else pure (.str (← Stage.git ["rev-parse", "HEAD"]))
  return Json.mkObj [("phase", "contribution"), ("repository", .str repository), ("runs", toJson runs),
    ("unit", .str claim.identity), ("revision", revision),
    ("commits", if named.isSome || commits.isEmpty then .null else toJson commits),
    ("authority", toJson ((stated.filter (!blank ·)).eraseDups)), ("policies", .arr #[]), ("request", digest),
    ("files", Json.mkObj []), ("withheld", toJson (if digest == .null then [] else ["request.md"]))]

def settled (asked : Json) : List Json := ["phase", "repository", "runs", "unit", "request"].map (get asked)

/-- The newest filed review of this work, when no commit of the work came after the revision that it read. -/
def standing (asked : Json) : IO (Option (Json × Json)) := do
  let register ← Clerk.entriesOf (← Clerk.trusted.get)
  let runs := (rows (get asked "runs")).map text
  for entry in register.reverse do
    if get entry "form" != .str "request" || settled (get entry "subject") != settled asked then continue
    let some answer := Clerk.reviewOf register entry | continue
    match get (get entry "subject") "revision", get asked "revision" with
    | .null, .null => return some (entry, answer)
    | .str reviewed, .str _ =>
      if (← Stage.ancestor reviewed "HEAD") && (← commitsOf runs [s!"{reviewed}..HEAD"]).isEmpty then
        return some (entry, answer)
    | _, _ => continue
  return none

def report (run : String) (entry answer : Json) : Json :=
  let aligned := get answer "outcome" == .str "aligned"
  Json.mkObj [("request", get entry "number"), ("reviews", get answer "reviews"), ("outcome", get answer "outcome"),
    ("answer", get answer "answer"), ("unverified", get answer "unverified"),
    ("next", .str (if aligned then s!"speckit-flow advance {run} OCCURRENCE aligned"
      else s!"speckit-flow advance {run} OCCURRENCE tasks_appended, then correct the holding findings in execute"))]

/-- The command that requests the review of a run and shows the filed answer. -/
def review (run : String) : IO Json := do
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
