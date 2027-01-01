import Lean.Data.Json
import ReviewQueue
import ReviewChanges
import ReviewRequest
import Socratic
import Reviewers
import Collect
import Decide
import Holds
import Dispatch
import Investigation
import Occurrence
import Reap
import Driver
import Stage
import Plan
import Structured
import SpeckitMain
import Observe
import Design
import Coordinate
import Install
import Research
import Generate
import Monitor
import Returns
import Cycle
import Disk
import Hourly
import Lanes
import Orchestrator
import Tasks
import Ordered
import Recovery
import Supervision

open Lean

namespace OpenMath.Flow

def orderedHead (input : Json) : Except String Json := do
  let rows ← fromJson? (α := List (String × Bool)) input
  return toJson (← Ordered.orderedHead rows)

structure Authorization where
  head : String
  subject : String
  busy : Bool
  queued : Bool
  limited : Bool
  priorAction : Bool
  deriving FromJson

def authorized (input : Json) : Except String Json := do
  let a ← fromJson? (α := Authorization) input
  return toJson (Recovery.authorized a.head a.subject a.busy a.queued a.limited a.priorAction)

structure Delivery where
  eligible : Bool
  success : Bool
  exactHolder : Bool
  received : Bool
  message : Bool
  deriving FromJson

def delivered (input : Json) : Except String Json := do
  let d ← fromJson? (α := Delivery) input
  return toJson (Recovery.delivered d.eligible d.success d.exactHolder d.received d.message)

structure Resumption where
  assigned : Bool
  ownInput : Bool
  external : Bool
  unresolved : Bool
  deriving FromJson

def canResume (input : Json) : Except String Json := do
  let r ← fromJson? (α := Resumption) input
  return toJson (Recovery.canResume r.assigned r.ownInput r.external r.unresolved)

def matchesEpoch (input : Json) : Except String Json := do
  let expected ← input.getObjVal? "expected"
  let actual ← input.getObjVal? "actual"
  return toJson (Supervision.matchesEpoch (Decide.projection expected) (Decide.projection actual))

def taskClient (input : Json) : Except String Json := do
  let client ← input.getObjValAs? String "client"
  let model ← input.getObjValAs? String "model"
  unless Reviewers.routes.any (fun r => r.client == client && r.model == model) do
    throw "Unknown worker route"
  if let .ok output := input.getObjValAs? String "output" then
    let answer := ReviewClients.finalText client model output
    return toJson (!((answer.getD "").trimAscii.isEmpty))
  let prompt ← input.getObjValAs? String "prompt"
  let some (_, login, domains) := ReviewClients.clients.find? (·.1 == client)
    | throw "Unknown worker client"
  let some (argv, body) := ReviewClients.command client model prompt
    | throw "Missing worker command"
  let config := if client == "opencode" then ReviewClients.openmath model "local" else []
  return Json.mkObj [
    ("argv", toJson argv), ("body", .str body), ("login", toJson login), ("domains", toJson domains),
    ("mask", .str ReviewClients.secret), ("environment", Json.mkObj (config.map fun (k,v) => (k, .str v)))]

def decisions : List (String × (Json → Except String Json)) :=
  [("socratic", Policy.Socratic.route),
   ("reviewers", Reviewers.plan),
   ("task-client", taskClient),
   ("review-answer", fun input => do
     let found ← Clerk.checkAnswer (Wire.rows (Wire.get input "policies")) (Wire.get input "answer")
     Clerk.covers (Wire.rows (Wire.get input "owed")) found
     return found),
   ("earlier-findings", fun input => .ok (Json.arr
     (Clerk.forReviewer (Wire.rows (Wire.get input "earlier")) (Wire.get input "asked")).toArray)),
   ("judged-files", fun input => .ok
     ((ReviewChanges.since (Wire.get input "subject") (Wire.rows (Wire.get input "earlier"))).getD .null)),
   ("changes", fun input => match Wire.rows input with
     | [before, after] => .ok (Json.str (ReviewChanges.changes before after))
     | _ => .error "The decision changes takes the files of two requests."),
   ("ordered-head", orderedHead), ("authorized", authorized), ("delivered", delivered),
   ("can-resume", canResume), ("matches-epoch", matchesEpoch),
   ("account-cycle", fun input => Cycle.conclude (Wire.truthy (Wire.get input "advanced")) input),
  ("ordered-decisions", fun input => .ok (Json.mkObj (Decide.orderedDecisions (Wire.get input "observed")
     (Wire.get input "answers") (Wire.get input "attempts") (Wire.text (Wire.get input "run"))))),
   ("effect-enabled", fun input => .ok (toJson (Decide.effectEnabled (Wire.get input "need")
     (Wire.get input "observed") (Wire.rows (Wire.get input "fleet")) (Wire.get input "native")
     (Wire.truthy (Wire.get input "limited")) (Wire.text (Wire.get input "expected"))))),
   ("recovery-matches", fun input =>
     .ok (toJson (Dispatch.recoveryMatches (Wire.get input "need") (Wire.get input "item")
       (Wire.get input "approved") (Wire.text (Wire.get input "chat"))))),
   ("recovery-body", fun input =>
     .ok (Json.str (Holds.recoveryBody (Wire.get input "item") (Wire.get input "row")))),
   ("admitted-lane", fun input =>
     .ok (match Collect.admitted (Wire.get input "repository") (Wire.rows (Wire.get input "lanes")) with
       | .ok lane => Json.arr #[lane, ""]
       | .error reason => Json.arr #[.null, reason])),
   ("research-holder", fun lane => .ok (toJson (Collect.researchHolder lane))),
   ("issue-slug", fun url => .ok (Json.str (Collect.issueSlug (Wire.text url)))),
   ("render", fun questions => .ok (Json.str (Collect.render (Wire.rows questions)))),
   ("active-questions", fun observed => .ok (Json.arr (Collect.activeQuestions observed).toArray)),
   ("confirmed-receipt", fun input => .ok (Orchestrator.confirmedReceipt (Wire.get input "need")
     (Wire.text (Wire.get input "status")) (Wire.text (Wire.get input "output")))),
   ("confirmed-log", fun input => .ok (toJson (Orchestrator.confirmedLog (Wire.get input "ticket")
     (Wire.get input "result") (Wire.rows (Wire.get input "rows")) (Wire.text (Wire.get input "digest"))))),
   ("reconciled", fun input =>
     .ok (toJson (Orchestrator.reconciled (Wire.get input "pending") (Wire.get input "result"))))]

def cited (value : String) : List String :=
  (value.split fun (c : Char) => c.isWhitespace || "`'(),;".contains c).toList.map (fun word => if word.toString.endsWith "." then (word.toString.dropEnd 1).toString else word.toString) |>.filter fun word =>
    (word.splitOn "/.specify/workflows/runs/").length == 2 && word.endsWith "/state.json"

def answering (state work : Json) : IO Json := do
  let began := (← Driver.epoch (Wire.text (Wire.get state "created_at"))).getD 0
  let now ← Collect.epoch #[]
  let mut found : List Json := []
  for path in cited (Wire.text (Wire.get (Wire.get work Cycle.supervision) "evidence")) do
    if ← Stage.isFile path then
      let run ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
      let changed := (← Driver.epoch (Wire.text (Wire.get run "updated_at"))).getD 0
      let home := (path.splitOn "/.specify/workflows/runs/").headD ""
      let origin ← IO.Process.output { cmd := "git", args := #["-C", home, "remote", "get-url", "origin"] }
      let blocked := Wire.truthy (Wire.get (Wire.get run "inputs") "block_reason")
        || (← Stage.isFile ((path.dropEnd "state.json".length).toString ++ "block"))
      let alive := Monitor.moving.contains (Wire.text (Wire.get run "status")) && !blocked
        && decide (now * 1000 ≤ changed + Monitor.bound * 1000)
      found := found ++ [Json.mkObj [("path", .str path), ("run_id", Wire.get run "run_id"),
        ("workflow", Wire.get run "workflow_id"), ("status", Wire.get run "status"),
        ("work_unit", Wire.get (Wire.get run "inputs") "work_unit"),
        ("project", .str (Stage.remoteSlug origin.stdout)), ("alive", .bool alive), ("moved", .bool (decide (began ≤ changed)))]]
  return toJson found

def accountCycle (root : System.FilePath) : IO UInt32 := do
  let read := fun (name : String) => do IO.ofExcept (Json.parse (← IO.FS.readFile (root / name)))
  let steps := Wire.get (← read "state.json") "step_results"
  let data := fun (step : String) =>
    let entry := Wire.get steps step
    if Wire.get entry "status" == .str "completed" then Wire.get (Wire.get entry "output") "data" else .null
  let work ← if ← (root / "work.json").pathExists then read "work.json" else pure .null
  let input := Json.mkObj [
    ("plan", ← read "plan.json"), ("facts", ← read "facts.json"), ("checked", data "check-actions"),
    ("work", work), ("returns", data "check-returns"),
    ("runs", ← answering (← read "state.json") work)]
  match Cycle.account input with
  | .error message =>
    IO.eprintln message
    return 1
  | .ok account =>
    let temporary := root / "continuations.tmp"
    IO.FS.writeFile temporary account.compress
    IO.FS.rename temporary (root / "continuations.json")
    let records := Wire.entries account
    let named := fun (outcomes : List String) => toJson
      ((records.filter fun (_, r) => outcomes.contains (Wire.text (Wire.get r "outcome"))).map Prod.fst)
    let snapshot := root / "openmath-lanes.json"
    let advanced ← match ← Collect.history root "openmath-lanes.json" with
      | last :: _ => do
        let before ← Orchestrator.load (last / "openmath-lanes.json")
        let after ← Orchestrator.load snapshot
        let both := fun (lane : Monitor.Lane) => (Monitor.readTwice before after).contains lane.project
        pure !(Monitor.stalled ((← Monitor.read before).filter both) ((← Monitor.read after).filter both))
      | [] => pure false
    if let .error stall := Cycle.conclude advanced input then
      IO.eprintln stall
      return 1
    IO.println (Json.mkObj [
      ("actions", named ["delivered", "performed"]),
      ("recorded", named ["paused", "obstacle", "unresolved"]),
      ("evidenced_pause", toJson (records.any fun (_, r) => Wire.get r "outcome" == .str "paused")),
      ("continuations", toJson (records.map Prod.fst))]).compress
    return 0

def run : List String → IO UInt32
  | ["decide", name] => do
    match OpenMath.Flow.decisions.lookup name with
    | none =>
      IO.eprintln s!"Unknown decision {name}"
      return 2
    | some decision =>
      let line ← (← IO.getStdin).getLine
      let result := match Json.parse line >>= decision with
        | .ok value => Json.mkObj [("ok", value)]
        | .error message => Json.mkObj [("error", message)]
      IO.println result.compress
      return 0
  | ["account-cycle", root] => OpenMath.Flow.accountCycle root
  | "disk" :: arguments => OpenMath.Disk.main arguments
  | "design" :: arguments => OpenMath.Design.main arguments
  | "product" :: arguments => OpenMath.Product.main arguments
  | "review-queue" :: arguments => OpenMath.ReviewQueue.main arguments
  | "review-request" :: arguments => OpenMath.ReviewRequest.main arguments
  | "review-chat" :: arguments => OpenMath.ReviewChat.main arguments
  | ["reviewers"] => do
    OpenMath.ReviewClients.session ((← IO.appPath).parent.getD ".") "" "" []
  | "coordinate" :: arguments => OpenMath.Coordinate.main arguments
  | "install" :: arguments => OpenMath.Install.main arguments
  | "review" :: arguments => OpenMath.Review.main arguments
  | "research" :: arguments => OpenMath.Research.main arguments
  | "workflows" :: arguments => OpenMath.Generate.main arguments
  | "monitor" :: arguments => OpenMath.Monitor.main arguments
  | "hourly" :: arguments => OpenMath.Hourly.main arguments
  | "lanes" :: arguments => OpenMath.Lanes.main arguments
  | "tasks" :: arguments => OpenMath.Tasks.main arguments
  | "structured" :: arguments => OpenMath.Structured.run arguments
  | ["plan", "render", path] => OpenMath.Structured.run ["render", "tasks", path]
  | ["plan", "render", "--dot", path] => OpenMath.Structured.run ["render", "graph", path]
  | "plan" :: arguments => OpenMath.Structured.run arguments
  | "orchestrator" :: arguments => OpenMath.Returns.main arguments
  | ["investigation", "seal", run] => OpenMath.Investigation.reported "seal" (do
      OpenMath.Review.assessed run
      OpenMath.Stage.close run)
  | ["investigation", "assess", run, request] => OpenMath.Review.main ["assess", run, request]
  | "investigation" :: arguments => OpenMath.Investigation.main arguments
  | "occurrence" :: arguments => OpenMath.Occurrence.main arguments
  | "reap" :: arguments => OpenMath.Reap.main arguments
  | "driver" :: arguments => OpenMath.Driver.main arguments
  | ["stage", "push"] => do
    match ← OpenMath.Contribution.publication.toBaseIO with
    | .ok _ => OpenMath.Stage.main ["push"]
    | .error problem =>
      IO.eprintln problem
      return 1
  | ["stage", "commit", "accepted"] => OpenMath.Observe.commit
  | ["stage", "validate-tasks", "accepted"] => OpenMath.Observe.validate
  | "stage" :: arguments => OpenMath.Stage.main arguments
  | "observe" :: arguments => OpenMath.Observe.main arguments
  | "speckit" :: arguments => OpenMath.Speckit.main arguments
  | _ => do
    IO.eprintln "usage: flow decide NAME | flow account-cycle RUN"
    return 2

end OpenMath.Flow
