import Lean

/-! Native workflow installation and timing publication. Only the test recorder writes
    fixture events. The Git hooks, staging command, archive publisher and reader are real. -/
open Lean System
namespace NativeCases

abbrev Env := Array (String × Option String)

def expect (ok : Bool) (what : String) : IO Unit :=
  unless ok do throw (IO.userError what)

def command (cwd : FilePath) (env : Env) (cmd : String) (args : Array String) : IO String := do
  let output ← IO.Process.output {cmd, args, cwd := some cwd, env}
  expect (output.exitCode == 0) s!"{cmd} {args} failed: {output.stderr}\n{output.stdout}"
  return output.stdout.trimAscii.toString

def validate (root : FilePath) (only : Option String) : IO Unit := IO.FS.withTempDir fun dir => do
  IO.FS.createDir (dir / ".specify")
  let files := (← (root / "spec-kit/workflows").readDir).filter fun file =>
    file.path.extension == some "yml" && only.all (fun id => file.fileName == id ++ ".yml")
  expect (!files.isEmpty) "No workflow definitions found"
  for file in files.qsort (·.fileName < ·.fileName) do
    discard <| command dir #[("SPECIFY_INIT_DIR", some dir.toString)] "timeout"
      #["30", "specify", "workflow", "add", file.path.toString, "--dev"]
  IO.println s!"Installed {files.size} definitions"

structure Repo where
  root : FilePath
  work : FilePath
  env : Env
  flow : String

def runId := "0123abcd"
def Repo.runs (r : Repo) := r.work / ".specify/workflows/runs" / runId
def Repo.archive (r : Repo) := r.work.parent.getD "." / "archive/dzackgarza/fixture"
def Repo.git (r : Repo) := command r.work r.env "git"

def Repo.store (r : Repo) : IO FilePath := do
  let common ← r.git #["rev-parse", "--path-format=absolute", "--git-common-dir"]
  return FilePath.mk common / "ai-review-ci/timing/pending"

def records (dir : FilePath) : IO (List String) := do
  if !(← dir.pathExists) then return []
  return (← dir.readDir).toList.filterMap fun file =>
    if file.path.extension == some "jsonl" then file.path.fileStem else none

def Repo.pending (r : Repo) : IO (List String) := do records (← r.store)

def Repo.published (r : Repo) := records r.archive

def setup (root dir : FilePath) : IO Repo := do
  let work := dir / "work"
  let hosted := dir / "hosted.git"
  let fixtures := root / "scripts/tests/fixtures/native-git"
  let flow := (root / "spec-kit/workflows/formal/.lake/build/bin/flow").toString
  let clear := ((← IO.Process.run {cmd := "env", args := #["-0"]}).splitOn "\x00").filterMap
    fun entry => do
      let key ← (entry.splitOn "=").head?
      guard (key.startsWith "SPECKIT_" || key.startsWith "GIT_" ||
        ["AI_REVIEW_CI_TIMING_RUN", "TRACEPARENT", "TRACESTATE"].contains key)
      return (key, none)
  let env : Env := clear.toArray ++ #[
    ("GIT_SSH_COMMAND", some (fixtures / "ssh-transport").toString),
    ("FIXTURE_HOSTED", some hosted.toString),
    ("FIXTURE_RUNNER", some (← IO.appPath).toString), ("FIXTURE_FLOW", some flow),
    ("GIT_AUTHOR_NAME", some "fixture"), ("GIT_AUTHOR_EMAIL", some "fixture@example.invalid"),
    ("GIT_COMMITTER_NAME", some "fixture"), ("GIT_COMMITTER_EMAIL", some "fixture@example.invalid"),
    ("GIT_CONFIG_COUNT", some "0"), ("GIT_CONFIG_GLOBAL", some "/dev/null"),
    ("AI_REVIEW_CI_TIMING_ARCHIVE", some (dir / "archive").toString)]
  let r : Repo := {root, work, env, flow}
  discard <| command dir env "git" #["init", "-q", "-b", "main", work.toString]
  discard <| command dir env "git" #["init", "-q", "--bare", "-b", "main", hosted.toString]
  discard <| r.git #["config", "core.hooksPath", ".git/hooks"]
  discard <| r.git #["remote", "add", "origin", "git@github.com:dzackgarza/fixture.git"]
  IO.FS.writeFile (work / ".git/info/exclude") ".specify/\n"
  IO.FS.writeFile (work / "src.txt") "base\n"
  discard <| r.git #["add", "src.txt"]
  discard <| r.git #["commit", "-q", "-m", "Base"]
  discard <| r.git #["push", "-q", "origin", "main"]
  discard <| command work env "install"
    #["-m", "755", (fixtures / "pre-commit-timing").toString, ".git/hooks/pre-commit"]
  discard <| r.git #["config", "speckit.nativeGit", "true"]
  IO.FS.createDirAll r.runs
  return r

/-- Write a schema-2 command span. An open span names the actual process holding the
    checkpoint open, including its Linux start time to distinguish reuse of a PID. -/
def record (r : Repo) (name : String) (live := false) : IO String := do
  let dir ← r.store
  IO.FS.createDirAll dir
  let pid := (← IO.Process.getPID).toNat
  let stat ← IO.FS.readFile s!"/proc/{pid}/stat"
  let fields := ((stat.splitOn ") ").getLast?.getD "").splitOn " "
  let some ticks := fields[19]?.bind String.toNat? | throw (IO.userError "No owner start time")
  let start ← IO.monoNanosNow
  let run := s!"{start}-{pid}"
  let stamp ← command r.work r.env "date" #["-u", "+%Y-%m-%dT%H:%M:%S.%6NZ"]
  let event := fun (kind : String) (data : Json) =>
    ((json% {"schema": 2, "run": $run, "type": $kind, "event": $kind, "at": $stamp,
      "process": $run}).mergeObj data).compress ++ "\n"
  let path := dir / (run ++ ".jsonl")
  let opened := event "run" (json% {"owner": {"pid": $pid, "start_ticks": $ticks}}) ++
    event "start" (json% {"span": $run, "name": $name, "monotonic_ns": $start,
      "operation": {"kind": "command", "argv": ["true", $name]}})
  IO.FS.writeFile path opened
  if !live then
    discard <| command r.work r.env "true" #[name]
    let elapsed := (← IO.monoNanosNow) - start
    IO.FS.withFile path .append fun h => h.putStr <|
      event "end" (json% {"span": $run, "duration_ns": $elapsed, "result": {"exit": 0}}) ++
      event "close" (json% {"capture": "complete"})
  return run

def stage (r : Repo) (step : String) : IO IO.Process.Output :=
  IO.Process.output {
    cmd := r.flow, args := #["stage", "commit"], cwd := some r.work,
    env := r.env ++ #[("SPECKIT_GIT_RUN", some runId), ("SPECKIT_GIT_STEP", some step)]}

def checkpoint (r : Repo) (revise := false) (change := true) (listing := false) :
    IO IO.Process.Output := do
  let step := if revise then "git-commit-revise-spec" else "git-commit-plan"
  let inputs := if revise then json% {"task_ids": "T004"} else json% {}
  IO.FS.writeFile (r.runs / "state.json") (json% {
    "run_id": $runId, "workflow_id": "owner-sdd", "status": "running",
    "current_step_id": $("plan-stage:" ++ step), "inputs": $inputs, "step_results": {}}).compress
  if change then
    IO.FS.withFile (r.work / "src.txt") .append fun h => do h.putStrLn s!"{← IO.monoNanosNow}"
    discard <| r.git #["add", "src.txt"]
  if change || !revise then IO.FS.writeFile (r.runs / "commit-message.json") (json% {"message": "Checkpoint"}).compress
  if listing then IO.FS.writeFile (r.runs / "commit-paths.json") (toJson ["src.txt"]).compress
  stage r step

def result (out : IO.Process.Output) : IO Json := do
  expect (out.exitCode == 0) out.stderr
  IO.ofExcept ((Json.parse out.stdout).bind (·.getObjVal? "commit"))

def committed (out : IO.Process.Output) : IO String := do
  IO.ofExcept (← result out).getStr?

def noRecords (r : Repo) (commit : String) : IO Unit := do
  expect ((← r.git #["ls-tree", "-r", "--name-only", commit, "--", "records/timing"]).isEmpty)
    "Timing records entered the commit"
  expect (!(← (r.work / "records").pathExists)) "Timing records entered the checkout"

def same (got wanted : List String) : IO Unit :=
  expect (got.mergeSort == wanted.mergeSort) s!"Expected {wanted}, got {got}"

def hookRuns (r : Repo) : IO (List String) := do
  let before ← r.pending
  discard <| committed (← checkpoint r)
  let hooks := (← r.pending).filter (!before.contains ·)
  expect (hooks.length == 1) s!"Expected one new hook record, got {hooks}"
  return hooks

def copyIgnore (r : Repo) : IO Unit := do
  IO.FS.writeFile (r.work / ".gitignore") (← IO.FS.readFile (r.root / ".gitignore"))
  discard <| r.git #["add", ".gitignore"]

def finalized (r : Repo) : IO Unit := do
  let a ← record r "first"
  let b ← record r "second"
  let active ← record r "live" true
  noRecords r (← committed (← checkpoint r))
  same (← r.published) [a, b]
  let pending ← r.pending
  expect (pending.contains active && !pending.contains a && !pending.contains b) s!"Pending {pending}"

def worktrees (r : Repo) : IO Unit := do
  let other := r.work.parent.getD "." / "other"
  discard <| r.git #["worktree", "add", "-q", "--detach", other.toString]
  let a ← record r "here"
  let b ← record {r with work := other} "there"
  discard <| committed (← checkpoint r)
  same (← r.published) [a, b]
  expect (!(← r.pending).any ([a, b].contains ·)) "A worktree record stayed pending"

def listed (r : Repo) : IO Unit := do
  let id ← record r "listed"
  let commit ← committed (← checkpoint r true true true)
  expect ((← r.git #["show", "--name-only", "--format=", commit]) == "src.txt") "Wrong path list"
  expect ((← r.published).contains id) "Listed paths blocked timing"
  expect (!(← r.git #["show", "-s", "--format=%B", commit]).contains "Spec-Kit-Undeclared")
    "Publication counted as an undeclared path"
  expect (!(← (r.runs / "commit-paths.json").pathExists)) "Path list left over"

def postCut (r : Repo) : IO Unit := do
  let hooks ← hookRuns r
  expect (!(← r.published).any (hooks.contains ·)) "Published a post-cut hook"

def nextCut (r : Repo) : IO Unit := do
  let hooks ← hookRuns r
  discard <| committed (← checkpoint r)
  let published ← r.published
  expect (hooks.all (published.contains ·) && !(← r.pending).any (hooks.contains ·))
    "Next checkpoint missed a hook"

def untouched (r : Repo) (id : String) : IO Unit := do
  same (← r.published) []
  expect ((← r.pending).contains id) "Lost pending record"
  expect (!(← (r.work / "records/timing").pathExists)) "Timing records in checkout"

def trivialCommit (r : Repo) : IO Unit := do
  let id ← record r "trivial"
  IO.FS.writeFile (r.work / "src.txt") "trivial\n"
  discard <| r.git #["add", "src.txt"]
  discard <| command r.work (r.env.push ("SPECKIT_TRIVIAL", some "1")) "git"
    #["commit", "-q", "-m", "Trivial"]
  untouched r id

def idle (r : Repo) : IO Unit := do
  let id ← record r "idle"
  for revise in [true, false] do
    expect ((← result (← checkpoint r revise false)) == .null) "Empty step created a commit"
  untouched r id

def ignored (r : Repo) : IO Unit := do
  copyIgnore r
  let id ← record r "archived"
  noRecords r (← committed (← checkpoint r))
  expect ((← r.published).contains id) "No archived record"
  expect ((← r.git #["status", "--porcelain", "--ignored", "--", "records"]).isEmpty)
    "Ignored timing records in checkout"

def fresh (r : Repo) : IO Unit := do
  copyIgnore r
  let ids ← ["fresh-first", "fresh-second"].mapM fun name => do pure (name, ← record r name)
  discard <| committed (← checkpoint r)
  discard <| r.git #["push", "-q", "origin", "main"]
  let dir := r.work.parent.getD "." / "fresh"
  discard <| r.git #["clone", "-q", (dir.parent.getD "." / "hosted.git").toString, dir.toString]
  let some home ← IO.getEnv "HOME" | throw (IO.userError "No HOME")
  let output ← command dir r.env "uv" #["run", "--quiet",
    home ++ "/ai-review-ci/tool-artifacts/scripts/pytest_history.py", r.archive.toString, "fresh-"]
  for (name, id) in ids do
    expect ((output.splitOn ("true " ++ name ++ "\n")).length == 2 &&
      (output.splitOn ((id.splitOn "-").headD "")).length == 2) output
  expect (!output.contains "(pending)") output

def retry (r : Repo) : IO Unit := do
  let ids ← ["moved-one", "moved-two"].mapM (record r ·)
  let blocker := (← r.store) / "zz-unreadable.jsonl"
  IO.FS.createDir blocker
  let head ← r.git #["rev-parse", "HEAD"]
  let failed ← checkpoint r
  expect (failed.exitCode != 0 && failed.stderr.contains "Timing publication failed") failed.stderr
  expect ((← r.git #["rev-parse", "HEAD"]) == head) "Failed publication advanced HEAD"
  expect ((← r.git #["diff", "--cached", "--name-only", "--", "records/timing"]).isEmpty)
    "Failed publication staged timing records"
  IO.FS.removeDir blocker
  let commit ← committed (← stage r "git-commit-plan")
  expect ((← r.git #["rev-parse", commit ++ "^"]) == head) "Wrong parent after retry"
  noRecords r commit
  let archive ← r.published
  let pending ← r.pending
  for id in ids do
    expect (archive.count id == 1 && !pending.contains id) s!"Failed to recover {id}"

def cases : List (String × (Repo → IO Unit)) :=
  [("cut_publishes_finalized_runs", finalized),
   ("cut_includes_other_run_and_worktree_records", worktrees),
   ("listed_paths_exclude_published_records", listed),
   ("post_cut_hook_records_stay_pending", postCut),
   ("next_checkpoint_publishes_prior_hook_records", nextCut),
   ("trivial_commit_publishes_none", trivialCommit),
   ("commit_step_without_commit_publishes_none", idle),
   ("checkpoint_writes_no_record_into_the_checkout", ignored),
   ("fresh_checkout_reads_archived_records", fresh),
   ("finalization_failure_keeps_pending", retry)]

#guard (cases.map Prod.fst).eraseDups.length == 10

def run (root : FilePath) (only : Option String) : IO Unit := do
  let selected := cases.filter fun (name, _) =>
    only.all fun arg => arg == "NativeTimingPublicationTest.test_" ++ name
  expect (!selected.isEmpty) s!"No timing case {only}"
  for (name, body) in selected do
    IO.FS.withTempDir fun dir => do body (← setup root dir)
    IO.println s!"Passed {name}"

end NativeCases

def main (args : List String) : IO Unit := do
  match args with
  | ["hook"] =>
    let cwd ← IO.currentDir
    let some flow ← IO.getEnv "FIXTURE_FLOW" | throw (IO.userError "Missing fixture flow")
    discard <| NativeCases.record ⟨cwd, cwd, #[], flow⟩ "pre-commit-hook"
  | ["validate", root] => NativeCases.validate root none
  | ["validate", root, id] => NativeCases.validate root (some id)
  | ["timing", root] => NativeCases.run root none
  | ["timing", root, name] => NativeCases.run root (some name)
  | _ => throw (IO.userError "Expected validate ROOT [ID] or timing ROOT [CASE]")
