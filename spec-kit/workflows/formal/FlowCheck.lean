import Investigation
import ReviewQueue

/-! The workflow program as an agent runs it: a checkout, a commission and a run on disk. Each case
    runs the built program. What the recorded observations select has theorems in `Intake`; these
    cases show that the program reads the record at its gates. -/

open Lean OpenMath

namespace FlowCheck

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

def all : List (String × (World → Check Unit)) :=
  [("planning", planning), ("resume", resume), ("queue", queue), ("sync", sync)]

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
