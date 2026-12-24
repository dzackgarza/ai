import Stage

/-!
Program steps that look at a fact which an agent has just claimed at a gate. The gate takes the word of
the agent, and the step after it reads the repository. A step here prints what it found and fails
where the claim does not hold, so that the run cannot go on with the claim alone.

An observer reads only what a commit or a remote holds. A file that the agent leaves for the
observer proves nothing.
-/

namespace OpenMath.Observe

open Lean (Json)
open Wire (dumps)
open Orchestrator (strip)
open Stage

/-- What a look at one file finds: the blob at HEAD, and the tracked or untracked changes since. -/
structure Kept where
  blob : Option String
  changes : String

/-- Why the file cannot count as retained. `none` is the only answer that passes. -/
def Kept.refusal (kept : Kept) : Option String :=
  if kept.blob.isNone then some "is not at HEAD, so there was nothing to retain"
  else if !kept.changes.isEmpty then some "differs from the version at HEAD, so it was not retained"
  else none

/-- A retained file exists at HEAD, and the worktree holds that same version. -/
theorem Kept.retained {kept : Kept} (ok : kept.refusal = none) :
    kept.blob.isSome ∧ kept.changes.isEmpty := by
  unfold Kept.refusal at ok
  split at ok
  · cases ok
  · split at ok
    · cases ok
    · simp_all [Option.isSome_iff_ne_none]

def kept (path : String) : IO Kept := do
  let found ← quietly ["rev-parse", "--verify", "--quiet", "HEAD:" ++ path]
  return {
    blob := if found.exitCode == 0 then filled (strip found.stdout) else none
    changes := ← git ["status", "--porcelain", "--untracked-files=all", "--", path] }

/-- The feature that the run names, or else each feature whose task list belongs to the issue of the run. -/
def features (claim : Claim) : IO (List String) := do
  if let some feature := claim.feature then return [normal feature]
  let lists ← git ["ls-tree", "-r", "--name-only", "HEAD", "--", "specs"]
  ((lists.splitOn "\n").filter (·.endsWith "/tasks.md")).filterMapM fun path => do
    let feature := parentOf path
    return if (← derivedIssue "" (some feature)) == some claim.identity then some feature else none

/-- The run says that the file of its feature stays as it is. -/
def retained (run file : String) : IO Json := do
  let found ← features (← runContext run (← stateOf run))
  if found.isEmpty then
    throw (IO.userError (s!"Run {run} names no feature directory, so no {file} can have been retained. "
      ++ "Start the run again with the input feature_directory, or answer that the file changed."))
  let blobs ← found.mapM fun feature => do
    let path := feature ++ "/" ++ file
    let seen ← kept path
    if let some reason := seen.refusal then
      throw (IO.userError (s!"{path} {reason}. Restore the version at HEAD and resume the run, "
        ++ "or start the run again and answer that the file changed."))
    return (path, Json.str (seen.blob.getD ""))
  return Json.mkObj [("retained", Json.mkObj blobs)]

/-- The run says that its result is delivered: the remote branch holds HEAD, and no tracked change is
left behind. Without an owned remote there is no publication to look at, as for the push steps. -/
def published : IO Json := do
  let some remote ← destination
    | return Json.mkObj [("published", .null), ("skipped", .str "the repository has no owned push remote")]
  let left ← git ["status", "--porcelain", "--untracked-files=no"]
  if !left.isEmpty then
    throw (IO.userError s!"The delivery leaves uncommitted changes:\n{left}")
  let revision ← git ["rev-parse", "HEAD"]
  let url ← git ["remote", "get-url", "--push", remote]
  discard <| git ["fetch", "--quiet", url, "refs/heads/main"]
  if !(← ancestor revision "FETCH_HEAD") then
    throw (IO.userError s!"{revision} is not on main of the remote, so nothing with it is delivered.")
  return Json.mkObj [("published", .str revision)]

def run (arguments : List String) : IO Json := do
  let name ← setting "SPECKIT_GIT_RUN"
  if !currentRun name then throw (IO.userError "An observer needs the current native run.")
  IO.Process.setCurrentDir (← git ["rev-parse", "--show-toplevel"])
  match arguments with
  | ["retained", "spec"] => retained name "spec.md"
  | ["retained", "plan"] => retained name "plan.md"
  | ["published"] => published
  | _ => throw (IO.userError "usage: flow observe retained spec|plan | flow observe published")

def main (arguments : List String) : IO UInt32 := do
  match ← (run arguments).toBaseIO with
  | .ok found =>
    IO.println (dumps found)
    return 0
  | .error problem =>
    IO.eprintln (toString problem)
    return 1

end OpenMath.Observe
