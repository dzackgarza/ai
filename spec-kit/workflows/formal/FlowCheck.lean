import Investigation
import ReviewQueue
import ReviewRequest
import PlanningCases
import Lean.Elab.Command
import PlanClient
import Stage

/-! The workflow program as an agent runs it: a checkout, a commission and a run on disk. Each case
    runs the built program. What the recorded observations select has theorems in `Intake`; these
    cases show that the program reads the record at its gates. -/

open Lean OpenMath

namespace FlowCheck

open OpenMath.Plan in
run_cmd do
  for (caller, callee) in [
      (``Stage.bind, ``bindUnitInStore),
      (``Stage.recordRelease, ``releaseRunInStore),
      (``Stage.performWrites, ``completeRunInStore),
      (``releaseRunInStore, ``OpenMath.Structured.request),
      (``bindUnitInStore, ``OpenMath.Structured.request),
      (``completeRunInStore, ``OpenMath.Structured.request),
      (``OpenMath.Structured.request, ``OpenMath.Structured.stored),
      (``OpenMath.Structured.stored, ``Db.bindUnit),
      (``OpenMath.Structured.stored, ``Db.complete),
      (``OpenMath.Structured.stored, ``Db.release),
      (``OpenMath.Structured.stored, ``Db.expire),
      (``Db.bindUnit, ``Lease.bind),
      (``Db.bindUnit, ``Db.transition),
      (``Db.bindUnit, ``Index.eligible),
      (``Db.expire, ``Db.transition),
      (``Db.complete, ``Db.transition),
      (``Db.release, ``Db.transition),
      (``Db.transition, ``Lease.step)] do
    let decl ← getConstInfo caller
    unless decl.value?.any (fun body => (body.find? (·.isConstOf callee)).isSome) do
      throwError "{caller} does not call {callee}"

structure World where
  root : String
  flow : String
  policy : String
  workspace : System.FilePath

abbrev Check := StateT (Array String) IO

def must (label : String) (ok : Bool) : Check Unit := modify fun failed => if ok then failed else failed.push label

def mentions (s x : String) : Bool := (s.splitOn x).length > 1
def state (output : IO.Process.Output) : Json := (Json.parse output.stdout).toOption.getD .null
def field (j : Json) (key : String) : String := (j.getObjValD key).getStr?.toOption.getD ""

def World.run (w : World) (args : List String) : IO IO.Process.Output :=
  IO.Process.output {
    cmd := w.flow, args := args.toArray, cwd := some w.workspace,
    env := #[("GIT_INDEX_FILE", none), ("SPECKIT_GIT_RUN", none), ("SPECKIT_GIT_STEP", none),
      ("SPECKIT_COMMIT_MESSAGE_FILE", none)] }

def World.runs (w : World) (run : String) : System.FilePath := w.workspace / ".specify" / "workflows" / "runs" / run

/-- An investigation of the work unit with a sealed commission for `owner-sdd`, as an accepted
    assessment leaves it. -/
def World.commission (w : World) (identity : String) : IO Unit := do
  let started ← w.run ["start", "--workflow", "systemic-investigation", identity]
  unless started.exitCode == 0 do throw (IO.userError started.stderr)
  let investigation := field (state started) "run_id"
  let issue := "dzackgarza/fixture#1"
  let checkout := (← IO.FS.realPath w.workspace).toString
  let conclusion := json% {"kind": "narrative", "conclusion": $(s!"Commission owner-sdd for {issue}"),
    "premise": $(s!"The owner-sdd repair for {issue} is owned by its declared workflow")}
  let owner := json% {"kind": "workflow", "locator": $issue}
  let evidence := json% [$(issue ++ " fixture causal evidence")]
  let order := json% {
    "issue": $issue, "assignment": {"issue": $issue, "feature": null, "tasks": []},
    "admission": {"kind": "accepted-independent-assessment", "investigation_run": $investigation,
      "review_run": "deadbeef", "review_workflow": "review", "review_status": "completed",
      "request_sha256": $("".pushn '0' 64), "conclusion": $conclusion, "owner": $owner, "evidence": $evidence},
    "conclusion": $conclusion, "owner": $owner, "evidence": $evidence, "repository": "dzackgarza/fixture",
    "checkout": $checkout, "repair_workflow": "owner-sdd",
    "route": {"kind": "start", "workflow": "owner-sdd", "work_unit": $issue, "feature": null, "tasks": []},
    "delivery": {"kind": "existing-workflow-delivery", "workflow": "owner-sdd"},
    "original_operation": {"operation": ["speckit-flow", "assign", "dzackgarza/fixture"],
      "expected_evidence": [$(issue ++ " assignment")]},
    "red_regression": null, "enforcement": "pending"}
  let digest ← Investigation.stamp order
  IO.FS.writeFile (w.runs investigation / "commission.json") (json% {"commission": $order, "sha256": $digest}).compress
  if ← (w.runs investigation / "invalidation.json").pathExists then
    IO.FS.removeFile (w.runs investigation / "invalidation.json")

/-- The observations of an assignment with every document current, and the given differences. -/
def observed (differences : List (String × Json)) : String :=
  (differences.foldl (fun j (key, value) => j.setObjVal! key value) (json% {
    "authorization": "implementation", "defect": false, "research": false, "product_behavior": true,
    "evidence": "fixture assignment", "specification": "current", "plan": "current", "checklist": "current",
    "tasks": "current"})).compress

/-- A request for a plan alone starts at its earliest document that is not current, and its
    authorization admits the plan alone. -/
def planning (w : World) : Check Unit := do
  let identity := "prepare a fixture plan"
  w.commission identity
  let started ← w.run ["start", identity]
  must "the run starts" (started.exitCode == 0)
  let run := field (state started) "run_id"
  let place := field (state started) "occurrence_id"
  let record := w.runs run / "intake.json"
  let plan := ("authorization", Json.str "planning")
  let source := ("product_behavior", Json.bool false)
  IO.FS.writeFile record (observed [source, plan, ("specification", "missing"), ("plan", "stale")])
  must "a missing specification comes before the tasks"
    (mentions (← w.run ["advance", run, place, "tasks"]).stderr "select feature, not tasks")
  IO.FS.writeFile record (observed [source, plan, ("plan", "stale")])
  must "a stale plan comes before the tasks"
    (mentions (← w.run ["advance", run, place, "tasks"]).stderr "select plan, not tasks")
  IO.FS.writeFile record (observed [plan, ("specification", "missing")])
  let feature ← w.run ["advance", run, place, "feature"]
  must "the missing specification is accepted as the route" (feature.exitCode == 0)
  must "the authorization follows" (field (state feature) "current_step_id" == "authorization")
  let gate := field (state feature) "occurrence_id"
  let refused ← w.run ["advance", run, gate, "implement"]
  must "implementation is refused" (refused.exitCode != 0 && mentions refused.stderr "plan_only")
  must "the plan alone is accepted" ((← w.run ["advance", run, gate, "plan_only"]).exitCode == 0)

/-- The command that the policy router prints for a recorded run reads that run at its open gate. -/
def resume (w : World) : Check Unit := do
  let identity := "recover the assigned gate"
  w.commission identity
  let started ← w.run ["start", identity]
  must "the run starts" (started.exitCode == 0)
  let run := field (state started) "run_id"
  let guide := json% {"guide": {
    "assignment": {"first": {"bucket": "resumeAndFinishWork", "operation": "recover", "run": $run}},
    "yes": ["namedByRequest", "ownerDecided"],
    "no": ["privateMessage", "exampleMarker", "continuationMarker",
      "planConflictsWithHigherRule"]}}
  let child ← IO.Process.spawn { cmd := w.policy, args := #["route"], stdin := .piped, stdout := .piped, stderr := .null }
  let (input, child) ← child.takeStdin
  input.putStr guide.compress
  input.flush
  let routed := (Json.parse (← child.stdout.readToEnd)).toOption.getD .null
  discard <| child.wait
  let commands := ((routed.getObjValD "ready").getObjValD "runs").getArr?.toOption.getD #[]
  must "the router names one command" (commands == #[Json.str s!"speckit-flow next {run}"])
  let words := ((commands[0]?.getD Json.null).getStr?.toOption.getD "").splitOn " "
  must "the command is the workflow program" (words.head? == some "speckit-flow")
  let resumed ← w.run (words.drop 1)
  must "the command succeeds" (resumed.exitCode == 0)
  must "the command returns the open gate"
    (field (state resumed) "occurrence_id" == field (state started) "occurrence_id" && !run.isEmpty)

/-- The readings that the queue started, in their order, as the stand-in reader wrote them down. -/
def started (place : System.FilePath) : IO (List String) := do
  let log := place / "started"
  if !(← log.pathExists) then return []
  return ((← IO.FS.readFile log).splitOn "\n").filter (· != "")

/-- The queue of the review host reads the entries of a register from disk, starts the program that
    reads one request, and takes its end. The stand-in reader files both reviews. -/
def queue (w : World) : Check Unit := do
  let place := w.workspace / "register"
  IO.FS.createDirAll (place / "entries")
  let reader := place / "reader"
  IO.FS.writeFile reader ("#!/bin/sh\nplace=$(dirname \"$0\")\necho \"$1\" >> \"$place/started\"\n" ++
    "for model in one two; do\n  n=$(($(ls \"$place/entries\" | wc -l) + 1))\n" ++
    "  printf '{\"form\":\"review\",\"request\":%s,\"number\":%s,\"filed\":\"2026-12-31T00:00:00Z\",\"reviewer\":{\"model\":\"%s\"}}' " ++
    "\"$1\" \"$n\" \"$model\" > \"$place/entries/$(printf '%06d' \"$n\").json\"\ndone\n")
  discard <| IO.Process.run { cmd := "chmod", args := #["755", reader.toString] }
  let ask := fun (number : Nat) (unit : String) =>
    IO.FS.writeFile (place / "entries" / (ReviewQueue.padded number ++ ".json")) (json% {
      "form": "request", "number": $number, "filed": "2026-12-31T00:00:00Z",
      "facts": {"base": "b", "commits": ["c"], "others": [], "writers": []},
      "subject": {"repository": "o/r", "phase": "contribution", "runs": ["run"], "unit": $unit, "policies": []}}).compress
  let service : ReviewQueue.Service := { entries := place / "entries", after := 0, reader := reader.toString }
  let finish := fun (state : ReviewQueue.State) => do
    for (_, child) in state.running do discard child.wait
    pure state
  ask 1 "T001"
  let first ← finish (← ReviewQueue.step service {} 1798675200)
  must "the first look starts the reading of the request" ((← started place) == ["1"])
  let second ← finish (← ReviewQueue.step service first 1798675200)
  must "the same process does not read an answered request again" ((← started place) == ["1"])
  must "the ended reading is no longer running" second.running.isEmpty
  ask 4 "T002"
  discard <| finish (← ReviewQueue.step service {} 1798675200)
  must "a process that starts later reads only the new request" ((← started place) == ["1", "4"])
  discard <| finish (← ReviewQueue.step service {} 1798675200)
  must "a restart repeats no reading" ((← started place) == ["1", "4"])

/-- A stand-in for Lake. As Lake does, it leaves an executable alone whose trace says that it is current. -/
def lake : String := "#!/usr/bin/env bash
mkdir -p .lake/build/bin
if [ -x .lake/build/bin/flow ] && cmp -s source.lean .lake/build/trace; then exit 0; fi
cp source.lean .lake/build/bin/flow
chmod +x .lake/build/bin/flow
cp .lake/build/bin/flow .lake/build/bin/flow-fixture
cp source.lean .lake/build/trace
"

/-- A host whose production checkout an install also builds in, as the review host does: the published
    sources change, the install fetches them and builds, and the timer then starts production-sync. -/
def installed : String := "set -euo pipefail
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.org
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.org
unset AI_PRODUCTION_CHECKOUT
for name in ai openmath-status; do
  git init -q -b main \"$HOME/origin/$name\"
  echo .lake/ > \"$HOME/origin/$name/.gitignore\"
  git -C \"$HOME/origin/$name\" add -A
  git -C \"$HOME/origin/$name\" commit -q -m start
  git clone -q \"$HOME/origin/$name\" \"$HOME/Dropbox/repos/$name\"
done
publish() {
  mkdir -p \"$HOME/origin/ai/spec-kit/workflows/formal\"
  : > \"$HOME/origin/ai/spec-kit/workflows/formal/lakefile.toml\"
  printf %s \"$1\" > \"$HOME/origin/ai/spec-kit/workflows/formal/source.lean\"
  git -C \"$HOME/origin/ai\" add -A
  git -C \"$HOME/origin/ai\" commit -q -m change
}
formal=\"$HOME/Dropbox/repos/ai/spec-kit/workflows/formal\"
publish first
\"$SYNC\" 2> \"$HOME/first.log\"
publish second
git -C \"$HOME/Dropbox/repos/ai\" pull -q
(cd \"$formal\" && lake build flow)
\"$SYNC\" 2> \"$HOME/second.log\"
printf '%s %s' \"$(cat \"$formal/.lake/build/bin/flow\")\" \"$(cat \"$HOME/.local/state/production-sync/workflow/flow\")\"
"

/-- production-sync keeps the executable that an install built from newer sources. Its verified copy is
    of the sources before, and Lake would not build over it again. -/
def sync (w : World) : Check Unit := do
  let home := w.workspace / "home"
  IO.FS.createDirAll (home / "bin")
  IO.FS.writeFile (home / "bin" / "lake") lake
  discard <| IO.Process.run { cmd := "chmod", args := #["755", (home / "bin" / "lake").toString] }
  let path := (← IO.getEnv "PATH").getD ""
  let done ← IO.Process.output {
    cmd := "bash", args := #["-c", installed],
    env := #[("HOME", some home.toString), ("PATH", some s!"{home}/bin:{path}"),
      ("SYNC", some (w.root ++ "/scripts/production-sync")), ("GIT_INDEX_FILE", none), ("GIT_DIR", none),
      ("GIT_WORK_TREE", none)] }
  must s!"the install and both synchronisations succeed: {done.stderr}" (done.exitCode == 0)
  must s!"the checkout and the verified copy hold the build of the present sources, not '{done.stdout}'"
    (done.stdout == "second second")

def me : IO String := do
  return (← IO.Process.output { cmd := "id", args := #["-un"] }).stdout.trimAscii.toString

def refusal {α : Type} (found : Except String α) : String :=
  match found with
  | .error reason => reason
  | .ok _ => ""

/-- Run a script of a case. A commit hook names the index of the checkout that it checks, and a case
    that inherited it would write that index. -/
def bash (script : String) (cwd : System.FilePath) (env : Array (String × Option String) := #[]) : IO Bool := do
  let done ← IO.Process.output {
    cmd := "bash", args := #["-c", "unset $(git rev-parse --local-env-vars)\n" ++ script], cwd := some cwd
    env := #[("GIT_INDEX_FILE", none), ("GIT_DIR", none), ("GIT_WORK_TREE", none)] ++ env }
  unless done.exitCode == 0 do IO.eprintln done.stderr
  return done.exitCode == 0

/-- The reader takes the text of a file only when the opened file is a plain one of the owner alone and
    the name holds that file itself. -/
def reader (w : World) : Check Unit := do
  let place := w.workspace / "texts"
  IO.FS.createDirAll place
  must "the files of the case are made" (← bash ("umask 077; printf 'one\\n' > own; printf 'two\\n' > second; "
    ++ "printf x > open; chmod 664 open; ln -s own link; mkdir folder") place)
  let owner ← me
  let take := fun (names : List String) (owner : String) =>
    (ReviewChat.writtenAll (names.map fun (name : String) => place / name) owner).run
  must "a file of the owner alone is taken" ((← take ["own"] owner).toOption == some ["one\n"])
  must "several files come in their order" ((← take ["second", "own"] owner).toOption == some ["two\n", "one\n"])
  must "a file that the group can write is refused"
    (mentions (refusal (← take ["own", "open"] owner)) "open is not a file of")
  must "a link is no file" (mentions (refusal (← take ["link"] owner)) "There is no file link of")
  must "a missing name is no file" (mentions (refusal (← take ["absent"] owner)) "There is no file absent of")
  must "a folder is no file" (mentions (refusal (← take ["folder"] owner)) "folder is not a file of")
  must "the file of another account is refused"
    (mentions (refusal (← take ["own"] "root")) "own is not a file of root alone.")

/-- The request program files the reviews that the register lacks, files the reason of a refused
    reading, and starts no second reading of a request. -/
def request (w : World) : Check Unit := do
  let place := w.workspace / "desk"
  IO.FS.createDirAll (place / "entries")
  let put := fun (number : Nat) (entry : Json) =>
    IO.FS.writeFile (place / "entries" / (ReviewQueue.padded number ++ ".json")) entry.compress
  put 1 (json% {"form": "request", "number": 1})
  put 2 (json% {"form": "review", "request": 1, "reviewer": {"model": "a"}})
  let filed ← IO.mkRef ([] : List Json)
  let desk := fun (ok : Bool) => ({
    entries := place / "entries", home := place
    file := fun entry _ => do
      filed.modify (· ++ [entry])
      pure true
    read := fun number found => do
      IO.FS.writeFile found (json% {"request": $number,
        "reviews": [{"model": "a", "answer": "one"}, {"model": "b", "answer": "two"}]}).compress
      IO.FS.writeFile (found.toString ++ ".problem") "No quota.\nTry later.\n"
      pure ok } : ReviewRequest.Desk)
  must "a complete reading ends well" ((← ReviewRequest.run (desk true) 1) == 0)
  let first ← filed.get
  must "the review that the register lacks is filed alone"
    (first.map (fun entry => (entry.getObjValD "reviewer").getObjValD "model") == [Json.str "b"])
  must "it is filed for its request" (first.all fun entry => entry.getObjValD "request" == toJson (1 : Nat))
  filed.set []
  must "a refused reading ends badly" ((← ReviewRequest.run (desk false) 1) == 1)
  let second ← filed.get
  must "a refused reading files its reviews and then its reason" (second.length == 2
    && field (second.getLast?.getD .null) "unfinished" == "No quota. Try later. The review needs another reading.")
  must "an entry that is no request is not read" ((← ReviewRequest.run (desk true) 2) == 1)
  let held ← IO.FS.Handle.mk (place / "reviews" / "1.lock") .write
  must "the lock is free after a reading" (← held.tryLock)
  must "a reading that is running is not started again" ((← ReviewRequest.run (desk true) 1) == 3)
  held.unlock

def exports : String := "set -euo pipefail
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.org
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.org
"

/-- A register with one large filed text and one filed review, and a published repository. -/
def published : String := exports ++ "mkdir files entries review library second
for name in policies.md workflow-output.md; do install -m 600 \"$CLERK/$name\" library/; done
{ printf 'PLACES\\n$(touch UNAUTHORIZED)\\n'; awk 'BEGIN { for (i = 0; i < 32000; i++) print \"work\" }'; } > work
digest=$(sha256sum work | cut -d' ' -f1)
install -m 600 work \"files/$digest\"
printf '%s' '{\"form\":\"review\",\"request\":50,\"reviewer\":{\"model\":\"moonshotai/kimi-k3.1-pro\"}}' > entries/000001.json
chmod 600 entries/000001.json
git init -q -b main published
cd published
echo 'published rule' > rule.txt
echo 'candidate instructions' > AGENTS.md
ln -s rule.txt link
git add .
git commit -qm rule
git rev-parse HEAD > ../revision
echo 'uncommitted change' > rule.txt
cd ..
printf '[url \"file://%s/published\"]\\n    insteadOf = https://github.com/dzackgarza/fixture\\n' \"$PWD\" > .gitconfig
cp .gitconfig second/.gitconfig
printf %s \"$digest\" > digest
"

def later : String := exports ++ "cd published
git commit -qam 'Update rule'
git rev-parse HEAD > ../head
echo 'later commit' > rule.txt
git commit -qam 'Unrelated later work'
"

/-- Large filed work is read as data in a folder of the reading, and the published source comes from
    the filed revision. -/
def material (w : World) : Check Unit := do
  let root := (← IO.FS.realPath w.workspace) / "register"
  IO.FS.createDirAll root
  let clerk := w.root ++ "/spec-kit/workflows/clerk"
  must "the register of the case is made" (← bash published root #[("CLERK", some clerk)])
  let owner ← me
  let read := fun (path : System.FilePath) => do
    match ← (IO.FS.readFile path).toBaseIO with
    | .ok found => pure found
    | .error _ => pure "(absent)"
  let digest ← read (root / "digest")
  let revision := (← read (root / "revision")).trimAscii.toString
  let work ← read (root / "work")
  let host : ReviewClients.Host := { home := root, library := root / "library" }
  let places : ReviewChat.Places := { register := root, library := root / "library", clerk := owner, installer := owner }
  let subject := json% {"files": {"work.json": $digest}, "policies": ["P1"], "authority": [], "phase": "causal",
    "repository": "dzackgarza/fixture"}
  let entry := json% {"number": 50, "form": "request", "subject": $subject, "earlier": []}
  let folder := root / "review"
  match ← (ReviewChat.material host places folder entry entry.compress).run with
  | .error reason => must s!"the material is prepared: {reason}" false
  | .ok (prompt, filed) =>
    must "the filed review is counted" (filed == ["moonshotai/kimi-k3.1-pro"])
    must "the filed text is in the folder" ((← read (folder / "files" / "work.json")) == work)
    must "the filed text is not in the prompt" (!mentions prompt "UNAUTHORIZED" && prompt.length < work.length)
    must "no filed text ran" !(← (folder / "UNAUTHORIZED").pathExists)
    must "the subject is data" ((Json.parse (← read (folder / "subject.json"))).toOption == some subject)
    must "the published source is there" ((← read (folder / "before" / "rule.txt")) == "published rule\n")
    must "the source after is the filed revision" ((← read (folder / "after" / "rule.txt")) == "published rule\n")
    must "the prompt names the revision" (mentions prompt revision)
    must "the revision is evidence" ((← read (folder / "evidence" / "revision")).trimAscii.toString == revision)
    must "a link of the candidate is gone" !(← (folder / "before" / "link").pathExists)
    must "the instructions of the candidate are no instructions"
      (!(← (folder / "before" / "AGENTS.md").pathExists)
        && (← read (folder / "before" / "AGENTS.md.candidate")) == "candidate instructions\n")
  must "the later commits are made" (← bash later root)
  let head := (← read (root / "head")).trimAscii.toString
  let result := json% {"files": {"work.json": $digest}, "policies": ["P1"], "authority": [], "phase": "result",
    "repository": "dzackgarza/fixture", "revision": $head, "commits": [$head]}
  let asked := json% {"number": 50, "form": "request", "subject": $result, "earlier": [],
    "facts": {"base": $revision, "commits": [$head], "others": []}}
  let second := root / "second" / "review"
  IO.FS.createDirAll second
  match ← (ReviewChat.material host places second asked asked.compress).run with
  | .error reason => must s!"the material of the result is prepared: {reason}" false
  | .ok _ =>
    must "the base is the source before" ((← read (second / "before" / "rule.txt")) == "published rule\n")
    must "the filed revision is the source after" ((← read (second / "after" / "rule.txt")) == "uncommitted change\n")
    must "the revision of the result is evidence" ((← read (second / "evidence" / "revision")).trimAscii.toString == head)
    must "the patch holds the contribution" (mentions (← read (second / "contribution.patch")) "+uncommitted change")
    must "no commit of others is listed" ((← read (second / "others.txt")) == "")
  let rules := ReviewMaterial.rules
  let generated := ((rules.getObjValD "generated").getArr?.toOption.getD #[]).toList.map fun path => path.getStr?.toOption.getD ""
  must "the list names generated files" !generated.isEmpty
  for path in generated do
    must s!"the generated file {path} is there" (← (System.FilePath.mk w.root / path).pathExists)

/-- The commits of a run with a planning step, a unit, an edited record, a commit by hand and a merge. -/
def history : String := exports ++ "mkdir library entries files review
for name in contribution.md workflow-output.md; do install -m 600 \"$CLERK/$name\" library/; done
git init -q -b main published
cd published
feature=specs/001-a
put() { mkdir -p \"$(dirname \"$1\")\"; printf -- \"$2\" > \"$1\"; }
commit() {
  git add .
  if [ -n \"$2\" ]; then git commit -qm \"$1\" -m \"Spec-Kit-Run: run-1
Spec-Kit-Step: $2\"; else git commit -qm \"$1\"; fi
  git rev-parse HEAD > \"../$3\"
}
put src/a.py '1\\n'; commit Plan '' base
put $feature/design.json 'p\\n'; put specs/002-b/design.json 'p\\n'; put src/a.py '2\\n'
commit Repair git-commit-repair-artifacts repair
put src/a.py '3\\n'; put records/timing/one.jsonl '{}\\n'
commit Deliver git-commit-execute unit
put records/timing/one.jsonl '{1}\\n'; commit 'Edit a record' git-commit-execute edited
put records/timing/two.jsonl '{}\\n'; commit 'By hand' '' unattributed
git switch -q -c remote \"$(cat ../base)\"
put specs/002-b/design.json 'q\\n'; commit 'Work of others' '' outside
git switch -q main
git merge -q -X ours -m 'Merge remote main' -m 'Spec-Kit-Step: merge-remote-main' remote
git rev-parse HEAD > ../merge
cd ..
printf '[url \"file://%s/published\"]\\n    insteadOf = https://github.com/dzackgarza/fixture\\n' \"$PWD\" > .gitconfig
"

/-- The reviewer is told what the workflow itself wrote in each commit of the contribution. -/
def told (w : World) : Check Unit := do
  let root := (← IO.FS.realPath w.workspace) / "register"
  IO.FS.createDirAll root
  must "the history of the case is made" (← bash history root #[("CLERK", some (w.root ++ "/spec-kit/workflows/clerk"))])
  let owner ← me
  let name := fun (file : String) => do pure (← IO.FS.readFile (root / file)).trimAscii.toString
  let base ← name "base"
  let repair ← name "repair"
  let unit ← name "unit"
  let edited ← name "edited"
  let unattributed ← name "unattributed"
  let outside ← name "outside"
  let merge ← name "merge"
  let host : ReviewClients.Host := { home := root, library := root / "library" }
  let places : ReviewChat.Places := { register := root, library := root / "library", clerk := owner, installer := owner }
  let entry := json% {"number": 7, "form": "request", "earlier": [],
    "subject": {"files": {}, "policies": [], "authority": [], "phase": "contribution", "revision": $merge,
      "repository": "dzackgarza/fixture", "unit": "specs/001-a:T1"},
    "facts": {"base": $base, "commits": [$repair, $unit, $edited, $unattributed], "others": [$merge, $outside]}}
  match ← (ReviewChat.material host places (root / "review") entry entry.compress).run with
  | .error reason => must s!"the material is prepared: {reason}" false
  | .ok (prompt, _) =>
    for part in ["# What the workflow itself writes", "The following are not findings against the author",
        "It is a finding when such a commit also"] do
      must s!"the prompt says: {part}" (mentions prompt part)
    let output := (Json.parse (← IO.FS.readFile (root / "review" / "workflow-output.json"))).toOption.getD .null
    let row := fun (commit kind : String) (workflow feature other : List String) => json% {
      "commit": $commit, "kind": $kind, "workflow_paths": $workflow, "feature_paths": $feature, "other_paths": $other}
    let listed := ((output.getObjValD "commits").getArr?.toOption.getD #[]).toList.map fun found =>
      row (field found "commit") (field found "kind")
        (((found.getObjValD "workflow_paths").getArr?.toOption.getD #[]).toList.map fun path => path.getStr?.toOption.getD "")
        (((found.getObjValD "feature_paths").getArr?.toOption.getD #[]).toList.map fun path => path.getStr?.toOption.getD "")
        (((found.getObjValD "other_paths").getArr?.toOption.getD #[]).toList.map fun path => path.getStr?.toOption.getD "")
    must "each commit is named with its kind and its paths" (listed == [
      row repair "planning" [] ["specs/001-a/design.json"] ["specs/002-b/design.json", "src/a.py"],
      row unit "unit" ["records/timing/one.jsonl"] [] ["src/a.py"],
      row edited "unit" [] [] ["records/timing/one.jsonl"],
      row unattributed "other" [] [] ["records/timing/two.jsonl"],
      row merge "merge" [] [] []])

def runtime (w : World) : IO ReviewClients.Host := do
  return { home := ← ReviewClients.home, library := w.root ++ "/spec-kit/workflows/clerk" }

/-- A client can build in its own copy, and the original stays as it was. Each start has a new home. -/
def copy (w : World) : Check Unit := do
  let root ← IO.FS.realPath w.workspace
  let work := root / "work tree"
  must "the work of the case is made" (← bash ("mkdir -p 'work tree/src'; echo private > outside; "
    ++ "echo 'current source' > 'work tree/src/input'; ln -s ../outside 'work tree/outside-link'; "
    ++ "echo withheld > 'work tree/request.jsonl'") root)
  let probe := "cat src/input
test ! -e request.jsonl
test ! -e outside-link
test ! -e \"$1\"
test ! -e \"$2\"
test ! -e new-file
echo edit > src/input
tr a-z A-Z < src/input > new-file
cat new-file
test ! -e \"$HOME/previous\"
touch \"$HOME/previous\"
echo \"$HOME\"
pwd
"
  let host ← runtime w
  for _ in [1, 2] do
    match ← (ReviewClients.sandbox host "opencode" work
        ["/bin/sh", "-ec", probe, "review", work.toString, (root / "outside").toString] "" 30).run with
    | .error problem => must s!"the client starts: {problem.reason} {problem.detail}" false
    | .ok done =>
      must s!"the client works in its copy: {done.err}" (done.code == 0)
      match done.out.splitOn "\n" with
      | [source, built, home, place, ""] =>
        must "the client reads the source" (source == "current source")
        must "the client builds" (built == "EDIT")
        must "the home of the client is gone" !(← System.FilePath.pathExists home)
        must "the copy of the client is gone" !(← System.FilePath.pathExists place)
      | _ => must "the client prints four lines" false
      must "the original source is unchanged" ((← IO.FS.readFile (work / "src" / "input")) == "current source\n")
      must "the original has no built file" !(← (work / "new-file").pathExists)

/-- A session reviewer reads the current edits and the evidence of its own run, and nothing of another
    run, of the environment file or of the history. -/
def session (w : World) : Check Unit := do
  let work := (← IO.FS.realPath w.workspace) / "session"
  IO.FS.createDirAll work
  must "the checkout of the case is made" (← bash (exports ++ "git init -q
echo .specify/workflows/runs/assigned/ > .gitignore
echo staged > tracked
touch deleted
git add tracked deleted
rm deleted
echo current > tracked
echo private > .envrc
echo untracked > 'new source'
for run in assigned other; do
  mkdir -p .specify/workflows/runs/$run
  echo $run > .specify/workflows/runs/$run/evidence
  echo private > .specify/workflows/runs/$run/request.jsonl
done
git add -f .specify/workflows/runs/other/evidence
") work)
  let probe := "cat tracked 'new source' .specify/workflows/runs/assigned/evidence
test ! -e .specify/workflows/runs/assigned/request.jsonl
test ! -e .specify/workflows/runs/other
test ! -e .envrc
test ! -e deleted
test ! -e .git
cat
"
  match ← (ReviewClients.sandbox (← runtime w) "opencode" work ["/bin/sh", "-ec", probe] "prompt\n" 30
      (run := some "assigned")).run with
  | .error problem => must s!"the client starts: {problem.reason} {problem.detail}" false
  | .ok done =>
    must s!"the client reads the session: {done.err}" (done.code == 0)
    must "the client sees the current edits, its evidence and the prompt"
      (done.out == "current\nuntracked\nassigned\nprompt\n")

/-- At its time limit a program ends with every process that it started, and the caller goes on. -/
def limit (w : World) : Check Unit := do
  let done ← ReviewClients.call ["/bin/sh", "-c", "sleep 300 & echo $!; sleep 300"] w.workspace
    [("PATH", "/usr/bin:/bin")] "" 1
  must "the program is late" done.late
  let child := done.out.trimAscii.toString
  must "the program named its child" (child.toNat?.isSome)
  IO.sleep 200
  must "the child of the program is gone" !(← System.FilePath.pathExists s!"/proc/{child}")
  let quick ← ReviewClients.call ["/bin/sh", "-c", "cat; echo problem >&2; exit 7"] w.workspace
    [("PATH", "/usr/bin:/bin")] "given\n" 30
  must "a program in time gives its output and its status"
    (!quick.late && quick.code == 7 && quick.out == "given\n" && quick.err == "problem\n")

open Planning.Cases in
def planEvidence (w : World) : Check Unit := do
  let run := "ace"
  let feature := "specs/001-library"
  IO.FS.createDirAll (w.runs run)
  IO.FS.createDirAll (w.workspace / feature)
  IO.FS.writeFile (w.runs run / "state.json")
    (json% {"workflow_id":"owner-sdd","inputs":{"feature_directory":$feature}}).compress
  let plan := w.workspace / feature / "design.json"
  let write := fun (content : String) => IO.FS.writeFile plan (json% {"decisions":[$content]}).compress
  write body
  let answer := fun (entry : Json) => ReviewClients.call [w.flow, "planning", "answer", run]
    w.workspace [] entry.compress 30
  must "a title alone is not a journey" ((← answer (json% {"journeys":{
    "surface":"ui","stories":[{"name":"Read saved papers"}]}})).code != 0)
  must "the run accepts the story" ((← answer (journeys "ui")).code == 0)
  must "the UI route asks for image evidence" (mentions (← answer reuse).out "screenshots")
  must "the model cannot bypass UI research" ((← answer model).code != 0)
  must "an absent screenshot cannot ground a choice" ((← answer (json% {"images":[
    {"app":"Journal","image":"missing.png","lesson":"groups by issue","story":1}]})).code != 0)
  must "a reference supports the journey" ((← answer (json% {"images":[
    {"app":"Journal","image":"list.png","lesson":"groups by issue","story":1}]})).code == 0)
  must "the design precedes task order" ((← answer model).code == 0)
  must "no polish before the real path" ((← answer (order true)).code != 0)
  must "the first path can precede later work" ((← answer (order false)).code == 0)
  must "a published number needs comparable conditions" ((← answer (json% {"audit":[
    {"claim":"Tune","kind":"publication","citation":"Journal"}]})).code != 0)
  must "reject a figure without a citation" ((← answer (json% {"audit":[
    {"claim":"Tune","kind":"measurement","citation":"absent report","conditions":"current library"}]})).code != 0)
  must "a supported plan can go to review" ((← answer audit).code == 0 &&
    (← w.run ["planning","check",run]).exitCode == 0)
  write (body ++ " A new target.")
  must "editing the plan reopens its audit" ((← w.run ["planning","check",run]).exitCode != 0)
  must "a fresh audit covers the changed plan" ((← answer audit).code == 0)
  write (body.replace "list.png" "revised.png")
  must "changing the screenshot reopens the image question"
    (mentions (← w.run ["planning","show",run]).stdout "screenshots")
  must "revising the journey drops dependent answers"
    ((← w.run ["planning","revise",run,"journeys"]).exitCode == 0)
  must "a nonvisual plan goes straight to modelling"
    ((← answer (journeys "nonvisual")).code == 0 && (← answer reuse).code == 0 && (← answer model).code == 0)
  let dir := w.workspace / feature
  IO.FS.writeFile (dir / "spec.json") (json% {"schema_version":"speckit.spec.v1","feature":"001-library",
    "title":"Library","requirements":[{"id":"R1","statement":"Open a saved paper","acceptance":"Show its first page"}]}).compress
  let specify := fun (entry : Json) => ReviewClients.call [w.flow, "planning", "spec", "answer", run]
    w.workspace [] entry.compress 30
  must "record the requirement" ((← specify (json% {"obligations":[
    {"source":"saved paper","requirement":"Open a saved paper"}]})).code == 0)
  must "record the observable result" ((← specify (json% {"scenarios":[
    {"number":1,"start":"saved paper","action":"Open","result":"Show its first page"}]})).code == 0)
  IO.FS.writeFile (dir / "plan.json") (json% {"schema_version":"speckit.plan.v1","feature":"001-library",
    "title":"Library","workflow":"owner-sdd",
    "milestones":[{"id":"v1","title":"Reading","deliverable":"Reader","inspect":"Open book",
      "acceptance_cmd":"just reader","budget_hours":4}],
    "units":[{"id":"1","milestone_id":"v1","task_ids":["T001"],"paths":["reader"],"budget_hours":2}],
    "tasks":[{"id":"T001","description":"Resume reading","prerequisites":[],"requirements":["R2"],
      "acceptance":"Restore the last page","expected_evidence":"Last page displayed"}],
    "requirements":[{"id":"R2","statement":"Resume reading","acceptance":"Restore the last page"}]}).compress
  must "order the recorded journey" ((← answer (order false)).code == 0)
  let cite := fun (claim : String) => json% {"claim":$claim,"kind":"behaviour","citation":"Read saved papers"}
  let opening := cite "Open a saved paper"
  let opened := cite "Show its first page"
  let reading := cite "Resume reading"
  let restored := cite "Restore the last page"
  let repeated := json% {"audit":[$opening,$opened,$opening,$opened]}
  must "repetition cannot cover a missing statement" ((← answer repeated).code != 0)
  must "a shared word cannot cover the acceptance check"
    ((← answer (json% {"audit":[$opening,$opened,$reading,$(cite "page")]})).code != 0)
  must "the plan cannot omit the specification result"
    ((← answer (json% {"audit":[$opening,$reading,$restored]})).code != 0)
  must "a complete audit passes" ((← answer (json% {"audit":[$opening,$opened,$reading,$restored]})).code == 0 &&
    (← w.run ["planning","check",run]).exitCode == 0)
  let path := w.runs run / "planning.json"
  let record ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
  IO.FS.writeFile path (record.setObjVal! "answers"
    (toJson ((Wire.rows (record.getObjValD "answers")).dropLast ++ [repeated]))).compress
  must "replay checks all claims even with an unchanged digest"
    ((← w.run ["planning","check",run]).exitCode != 0)

def stageEvidence (w : World) : Check Unit := do
  let run := "cab"
  let feature := "specs/001-reader"
  let dir := w.workspace / feature
  IO.FS.createDirAll dir
  IO.FS.createDirAll (w.runs run)
  IO.FS.writeFile (w.runs run / "state.json")
    (json% {"workflow_id":"owner-sdd","inputs":{"feature_directory":$feature},
      "step_results":{"intake":{"output":{"choice":"bug"}}}}).compress
  IO.FS.writeFile (w.runs run / "request.jsonl")
    (json% {"kind":"message","text":"Let me reopen a book."}).compress
  let product := fun (entry : Json) => do
    let result ← ReviewClients.call [w.flow, "product", "answer", run] w.workspace [] entry.compress
    unless result.code == 0 do throw (IO.userError result.err)
  product (json% {"aim":{"quote":"reopen a book","entries":[]}})
  product (json% {"requirements":{"lines":[{"line":"The user can reopen a book","quote":"reopen a book"}]}})
  let requirement := json% {"id":"R1","statement":"Resume reading.","acceptance":"Open a saved book. Restore the last page."}
  IO.FS.writeFile (dir / "spec.json") (json% {"schema_version":"speckit.spec.v1","feature":"001-reader",
    "title":"Reader","requirements":[$requirement]}).compress
  let write := fun (ids : List String) => do
    let tasks := ids.map fun id => json% {"id":$id,"description":"Save the page","prerequisites":[],
      "requirements":["R1"],"acceptance":"Check by reopening","expected_evidence":"Last page restored"}
    IO.FS.writeFile (dir / "plan.json") (json% {"schema_version":"speckit.plan.v1","feature":"001-reader",
      "title":"Reader","workflow":"owner-sdd","requirements":[$requirement],"tasks":$tasks,
      "milestones":[{"id":"M1","title":"Save","deliverable":"Reader","inspect":"Page","acceptance_cmd":"just open","budget_hours":1}],
      "units":[{"id":"U1","milestone_id":"M1","paths":["Reader"],"budget_hours":1,"task_ids":$ids}]}).compress
  write ["T001","T002"]
  let answer := fun (page : String) (entry : Json) => do
    let result ← ReviewClients.call [w.flow, "planning", page, "answer", run] w.workspace [] entry.compress
    pure (result.code == 0)
  let complete := fun (page : String) => do
    pure ((← w.run ["planning",page,"check",run]).exitCode == 0)
  let scenario := json% {"scenarios":[{"number":1,"start":"saved book","action":"Open","result":"Restore the last page"}]}
  must "a scenario needs its obligation" !(← answer "spec" scenario)
  must "the accepted design must contain the source" !(← answer "spec"
    (json% {"obligations":[{"source":"Bookmark","requirement":"Resume reading"}]}))
  must "record the obligation" (← answer "spec"
    (json% {"obligations":[{"source":"reopen a book","requirement":"Resume reading"}]}))
  must "the specification needs the scenario" !(← complete "spec")
  must "grounded scenario" (← answer "spec" scenario)
  must "specification ready" (← complete "spec")
  let group := fun (ids : List String) => json% {"slices":[{"tasks":$ids,"outcome":"Resume reading","order":"Save the page"}]}
  must "no omitted task" !(← answer "tasks" (group ["T001"]))
  must "no duplicated task" !(← answer "tasks" (group ["T001","T002","T001"]))
  must "one outcome can require several tasks" (← answer "tasks" (group ["T001","T002"]))
  must "require a check" !(← complete "tasks")
  must "a check names an observable result" (← answer "tasks"
    (json% {"checks":[{"number":1,"acceptance":"Check by reopening","behaviour":"Restore the last page"}]}))
  must "tasks ready" (← complete "tasks")
  write ["T001","T002","T003"]
  must "another task reopens coverage" !(← complete "tasks")
  must "a task edit leaves the specification alone" (← complete "spec")

/-- A numbered owner decision settles an adverse review without rewriting it.
    A later request for the same delivery can still hold up the next unit. -/
def registerStatus (w : World) : Check Unit := do
  let db := (w.workspace / "store.db").toString
  let entries := w.workspace / "entries"
  IO.FS.createDirAll entries
  let status : IO Json := do
    let out ← IO.Process.run {
      cmd := w.root ++ "/scripts/speckit", cwd := some w.workspace,
      args := #["--db","sqlite:///" ++ db,"status","--repo","reader/app"],
      env := #[("SPECKIT_REGISTER", some entries.toString)] }
    return ← IO.ofExcept (Json.parse out)
  must "empty store" ((← status) == json% [])
  let plan := json% {"schema_version":"speckit.plan.v1","feature":"reader","title":"Reader",
    "workflow":"owner-sdd","requirements":[],
    "milestones":[{"id":"v1","title":"Books","deliverable":"Reader","inspect":"Read",
      "acceptance_cmd":"just read","budget_hours":2}],
    "units":[{"id":"open","milestone_id":"v1","task_ids":["T001"],"paths":[],"budget_hours":1},
      {"id":"read","milestone_id":"v1","task_ids":["T002"],"paths":[],"budget_hours":1}],
    "tasks":[{"id":"T001","description":"Open","prerequisites":[],"requirements":[],
      "acceptance":"Open book","expected_evidence":"Cover"},
      {"id":"T002","description":"Read","prerequisites":["T001",{"issue":"Reader/Books#1","task":"T001"}],"requirements":[],
      "acceptance":"Read book","expected_evidence":"Page"}]}
  let sql := fun (s : String) => IO.Process.run { cmd := "sqlite3", args := #[db, s] }
  discard <| sql s!"INSERT INTO plan_snapshots VALUES ('reader/app','reader','rev',NULL,'{plan.compress}','1');
    INSERT INTO plan_snapshots SELECT 'reader/books',feature,git_sha,'reader/books#1',plan_json,loaded_at
      FROM plan_snapshots WHERE repo='reader/app';
    INSERT INTO task_states (repo,feature,task_id,status,completed_sha,updated_at)
      SELECT repo,feature,'T001','completed',git_sha,'1' FROM plan_snapshots;
    INSERT INTO runs (run_id,repo,feature,unit_id,workflow,stage,plan_sha,holder,lease_expires_at,active,created_at,updated_at)
      VALUES ('run','reader/app','reader','open','owner-sdd','completed','rev','speckit-flow:reader','1',0,'1','1');"
  let requestAt := fun (n : Nat) => IO.FS.writeFile (entries / s!"{n}.json")
    (json% {"form":"request","number":$n,"subject":{"phase":"contribution","repository":"reader/app",
      "runs":["reader"],"commits":["rev"],"revision":"rev"}}).compress
  requestAt 8
  IO.FS.writeFile (entries / "9.json") (json% {"form":"review","request":8,"outcome":"adverse"}).compress
  let check : Json → Json → IO Bool := fun ready waiting => do
    let #[row] ← IO.ofExcept (← status).getArr? | return false
    return row.getObjValD "ready_units" == ready && row.getObjValD "awaiting_review" == waiting
  let waitFor := fun (n : Nat) (label : String) => json% [{"repo":"reader/app","feature":"reader",
    "task_id":"T001","request":$n,"state":$label}]
  must "adverse review holds the reader" (← check (json% []) (waitFor 8 "adverse"))
  discard <| sql "INSERT INTO verdicts VALUES ('register-9-run','run','rev','accepted','accepted','settled','owner','2');"
  must "owner settlement releases the reader" (← check (json% ["read"]) (json% []))
  discard <| sql "INSERT INTO plan_snapshots SELECT repo,feature,'rev2','reader/books#2',plan_json,'2'
    FROM plan_snapshots WHERE repo='reader/books';"
  must "a superseded issue cannot provide the book" (← check (json% []) (json% []))
  requestAt 10
  must "the latest request takes precedence" (← check (json% []) (waitFor 10 "pending"))

def all : List (String × (World → Check Unit)) :=
  [("register-status", registerStatus),
   ("stage-evidence", stageEvidence), ("plan-evidence", planEvidence), ("planning", planning), ("resume", resume),
   ("queue", queue), ("sync", sync), ("reader", reader),
   ("request", request), ("material", material), ("told", told), ("copy", copy), ("session", session), ("limit", limit)]

def run (root : String) (only : Option String) : IO UInt32 := do
  let chosen := all.filter fun c => only.all (· == c.1)
  if chosen.isEmpty then
    IO.eprintln ("No such case. The cases: " ++ ", ".intercalate (all.map (·.1)))
    return 2
  let mut failed := 0
  for (name, body) in chosen do
    let workspace ← IO.FS.createTempDir
    discard <| IO.Process.run { cmd := "git", args := #["init", "-q", workspace.toString] }
    IO.FS.createDirAll (workspace / ".specify")
    IO.FS.writeFile (workspace / ".specify" / "integration.json") (json% {
      "version": "1.4.4", "integration_state_schema": 1, "installed_integrations": ["claude"],
      "integration_settings": {"claude": {"script": "sh", "invoke_separator": "-"}},
      "integration": "claude", "default_integration": "claude"}).compress
    let w : World := {
      root, workspace, flow := root ++ "/scripts/speckit-flow",
      policy := root ++ "/spec-kit/workflows/formal/.lake/build/bin/policy" }
    let (_, labels) ← (body w).run #[]
    IO.FS.removeDirAll workspace
    for label in labels do IO.eprintln s!"FAILED {name}: {label}"
    failed := failed + labels.size
  IO.println s!"{chosen.length} cases, {failed} failed"
  return if failed == 0 then 0 else 1

end FlowCheck

def main (args : List String) : IO UInt32 :=
  match args with
  | [root] => FlowCheck.run root none
  | [root, only] => FlowCheck.run root (some only)
  | _ => do
    IO.eprintln "Give the path of the repository, then at most one case."
    return 2
