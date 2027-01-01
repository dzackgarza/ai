import ReviewClients
import Stage

open Lean
namespace OpenMath.ReviewMaterial
open Wire

def planning : List String :=
  (Stage.planningSteps ++ Stage.validatingSteps.map Stage.suffix).eraseDups

def generated := ["spec-kit/workflows/formal/manifest.json", "spec-kit/workflows/breaches.tsv",
  "spec-kit/workflows/run-laws.tsv"]

def rules := json% {
  "planning_steps": $planning, "merge_step": $(Stage.mergeStep), "timing": $(Stage.timing),
  "generated": $generated, "kinds": {
    "unit": "delivers the bound tasks and records their IDs in the execution receipt",
    "planning": "a planning step of the workflow, such as repair-artifacts",
    "correction": "the correction of a unit that the checks of the push refused",
    "merge": "the workflow merged the remote main, also to deliver a held unit",
    "other": "a commit of no step named here"}}

inductive Kind where
  | unit | planning | correction | merge | other
  deriving BEq, DecidableEq, ToJson

def classify (parents : Nat) (steps : String) : Kind :=
  if parents > 1 then if parents == 2 && steps == Stage.mergeStep then .merge else .other
  else
    let step := ((steps.splitOn ",").filter fun s =>
      (s.startsWith "git-commit-" || s.startsWith "git-push-") && !(Stage.suffix s).isEmpty).getLast?.getD ""
    if step.startsWith "git-push-" then .correction
    else if step == "git-commit-execute" then .unit
    else if planning.contains (Stage.suffix step) then .planning
    else .other

inductive Source where
  | workflow | feature | other
  deriving BEq, DecidableEq

def source (_kind : Kind) (step feature status path : String) : Source :=
  if generated.contains path ||
      (!step.isEmpty && status == "A" && path.startsWith (Stage.timing ++ "/") && path.endsWith ".jsonl") then .workflow
  else if !feature.isEmpty && path.startsWith (feature ++ "/") then .feature
  else .other

theorem workflow_merge (parents : Nat) (step : String) :
    classify parents step = .merge ↔ parents = 2 ∧ step = Stage.mergeStep := by
  unfold classify
  split
  · simp
  · have h : parents ≠ 2 := by omega
    simp [h]
    intro wrong
    split at wrong
    · contradiction
    split at wrong
    · contradiction
    split at wrong <;> contradiction

theorem outside_feature (k : Kind) (step feature status path : String)
    (h : path.startsWith (feature ++ "/") = false) :
    source k step feature status path ≠ .feature := by
  simp [source, h]
  split <;> simp

theorem generated_by_workflow (k : Kind) (step feature status path : String)
    (h : generated.contains path = true) :
    source k step feature status path = .workflow := by
  simp only [source, h, Bool.true_or, ↓reduceIte]

def repoName (s : String) : Bool :=
  !s.isEmpty && !s.startsWith "." && s.all (fun (c : Char) => c.isAlphanum || "_.-".contains c)

def repository (s : String) := s.startsWith "dzackgarza/" && repoName (s.drop 11).toString

def issue (url : String) : Option String := do
  let ["https:", "", "github.com", "dzackgarza", name, "issues", tail] := url.splitOn "/" | none
  let n := String.ofList (tail.toList.takeWhile Char.isDigit)
  guard (repoName name && !n.isEmpty)
  return s!"dzackgarza/{name}/issues/{n}"

structure Work where
  folder : System.FilePath
  env : List (String × String)
  untilMs : Nat

def Work.run (w : Work) (args : List String) : IO String := do
  let remaining := (w.untilMs - (← IO.monoMsNow)) / 1000
  if remaining == 0 then throw (IO.userError "The evidence took too long.")
  let result ← ReviewClients.call args w.folder w.env "" remaining
  if result.late || result.code != 0 then throw (IO.userError "Could not collect review evidence.")
  return result.out

def Work.git (w : Work) (args : List String) : IO String :=
  w.run (["git", "--git-dir=../candidate", "-c",
    "credential.https://github.com.helper=!/usr/bin/gh auth git-credential"] ++ args)

def snapshot (w : Work) (sha dest : String) : IO Unit := do
  let archive := (w.folder / "../source.tar").toString
  discard <| w.git ["archive", "--output=" ++ archive, sha]
  discard <| w.run ["tar", "-xf", archive, "-C", dest]
  IO.FS.removeFile archive
  discard <| w.run ["find", dest, "-type", "l", "-delete"]
  discard <| w.run ["find", dest, "(", "-name", "opencode.json", "-o", "-name", "opencode.jsonc",
    "-o", "-name", ".opencode", "-o", "-name", "AGENTS.md", "-o", "-name", "CLAUDE.md", ")",
    "-prune", "-exec", "mv", "-T", "{}", "{}.candidate", ";"]

def describe (w : Work) (unit sha : String) (own : Bool) : IO (Option Json) := do
  let trailer := fun key => "%(trailers:key=Spec-Kit-" ++ key ++ ",valueonly,separator=%x2C)"
  let format := "--format=%P%x00" ++ trailer "Step" ++ "%x00" ++ trailer "Feature" ++ "%x00"
  let [parents, step, stated, _] := (← w.git ["show", "-s", format, sha]).splitOn "\x00"
    | throw (IO.userError "Invalid commit metadata.")
  let parentCount := ((parents.splitOn " ").filter (!·.isEmpty)).length
  if !own && parentCount ≤ 1 then return none
  let feature := if stated.isEmpty then ((unit.splitOn ":").head! |>.splitOn "@").head! else stated
  let feature := if feature.startsWith "specs/" then (feature.dropSuffix "/").toString else ""
  let kind := classify parentCount step
  let current ← w.git ["show", "--format=", "--name-status", "--no-renames", "-z", sha]
  let paths := (current.splitOn "\x00").toArray
  let mut files := #[]
  for i in [:paths.size / 2] do
    let path := paths[2*i+1]!
    files := files.push (source kind step feature paths[2*i]! path, path)
  let listed := fun who => (files.filter (·.1 == who)).map Prod.snd
  return some (json% {"commit": $sha, "kind": $kind, "step": $step,
    "workflow_paths": $(listed .workflow), "feature_paths": $(listed .feature), "other_paths": $(listed .other)})

def authority (w : Work) (url : String) : IO Bool := do
  let some place := issue url | return false
  let path := w.folder / "authority" / (place.replace "/" "-" ++ ".json")
  try
    let main ← w.run ["gh", "api", "repos/" ++ place, "--jq",
      "{url: .html_url, title, author: .user.login, created_at, updated_at, state, body}"]
    let comments ← w.run ["gh", "api", "--paginate", "repos/" ++ place ++ "/comments?per_page=100",
      "--jq", ".[] | {url: .html_url, author: .user.login, created_at, updated_at, body}"]
    IO.FS.writeFile path (main ++ comments)
    return true
  catch _ => return false

def prepare (folder : System.FilePath) (env : List (String × String)) (entry : Json) : IO String := do
  let w : Work := ⟨folder, env, (← IO.monoMsNow) + 900000⟩
  let subject := get entry "subject"
  let facts := get entry "facts"
  let repo := text (get subject "repository")
  let revision := text (get subject "revision")
  let base := text (get facts "base")
  let commits := (rows (get facts "commits")).map text
  let others := (rows (get facts "others")).map text
  let hashes := [revision, base].filter (!·.isEmpty) ++ commits ++ others
  unless repository repo && hashes.all (fun sha => sha.length == 40 && sha.all Contract.lowerHex) do
    throw (IO.userError "Invalid repository or revision.")
  for name in ["authority", "evidence", "before", "after"] do IO.FS.createDir (folder / name)
  IO.FS.writeFile (folder / "subject.json") (subject.pretty ++ "\n")
  IO.FS.writeFile (folder / "facts.json") (facts.pretty ++ "\n")
  discard <| w.run ["git", "init", "-q", "--bare", "../candidate"]
  discard <| w.git ["remote", "add", "origin", "https://github.com/" ++ repo]
  discard <| w.git ["fetch", "-q", if base.isEmpty then "--depth=1" else "--filter=blob:none",
    "origin", if revision.isEmpty then "HEAD" else revision]
  let head := (← w.git ["rev-parse", "--verify", "FETCH_HEAD^{commit}"]).trimAscii.toString
  let base := if base.isEmpty then head else base
  IO.FS.writeFile (folder / "evidence/base") (base ++ "\n")
  IO.FS.writeFile (folder / "evidence/revision") (head ++ "\n")
  snapshot w base "before"
  let patch ← IO.FS.Handle.mk (folder / "contribution.patch") .write
  let mut described := #[]
  for sha in commits ++ others do
    let own := commits.contains sha
    if own then patch.putStr (← w.git ["show", "--format=fuller", sha])
    if let some row ← describe w (text (get subject "unit")) sha own then
      described := described.push row
  patch.flush
  IO.FS.writeFile (folder / "workflow-output.json") ((json% {"rules": $rules, "commits": $described}).pretty ++ "\n")
  if get subject "phase" == .str "contribution" || truthy (get subject "policies") then
    let other ← IO.FS.Handle.mk (folder / "others.txt") .write
    for sha in others do
      other.putStr (← w.git ["show", "--stat",
        "--format=commit %H%nrun %(trailers:key=Spec-Kit-Run,valueonly,separator=%x2C)%n%n%B", sha])
    other.flush
    if head == base then discard <| w.run ["cp", "-al", "before/.", "after/"]
    else snapshot w head "after"
  for locator in (rows (get subject "authority")).map text do
    unless ← authority w locator do
      let log ← IO.FS.Handle.mk (folder / "authority/not-read.txt") .append
      log.putStrLn locator
  return head

end OpenMath.ReviewMaterial
