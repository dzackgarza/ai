import Contract
import Orchestrator

open Lean

namespace OpenMath.Investigation

open Wire Orchestrator Contract

def intakeRecord : Schema :=
  .refine (.record "IntakeRecord" true [need "behavior" string, need "symptom" string,
    need "operation" (.list string), need "environment" string, need "starting_revision" revision,
    need "ownership" evidence, need "evidence" (.list evidence),
    need "reproduction" (.union [
      .record "ReproducedDefect" true [need "kind" (among ["reproduced"]), need "locator" evidence],
      .record "DecisiveReasonNoRegression" true [need "kind" (among ["decisive-reason-no-regression"]),
        need "reason" string, need "locator" evidence]])]) fun record =>
    if ["behavior", "symptom", "environment"].any (fun field => blank (text (get record field)))
        || (rows (get record "operation")).isEmpty || (rows (get record "evidence")).isEmpty then
      some "Intake needs behavior, symptom, operation, environment and evidence"
    else none

def causalRecord : Schema :=
  .refine (.record "CausalRecord" true [need "premises" (.list string), need "live_explanations" (.list string),
    need "predictions" (.list string), need "observations" (.list string), need "eliminations" (.list string),
    need "claim" claim, need "owner" owner, need "evidence" (.list evidence)]) fun record =>
    if ["premises", "live_explanations", "predictions", "observations", "eliminations", "evidence"].any
        (fun field => (rows (get record field)).isEmpty) then
      some "Predicate-unsettled isolation needs premises, rivals, predictions, observations, eliminations and evidence"
    else none

def deliveryRecord : Schema :=
  .refine (.record "DeliveryRecord" true [need "tested_sha" revision, need "published_sha" revision,
    need "consumer_evidence" (.list evidence), need "original_operation_evidence" (.list evidence)])
    fun record =>
    if get record "tested_sha" != get record "published_sha" then
      some "The delivery record must publish the tested revision"
    else if (rows (get record "consumer_evidence")).isEmpty
        || (rows (get record "original_operation_evidence")).isEmpty then
      some "Delivery verification needs consumer and original-operation evidence"
    else none

def causalRequest : Schema :=
  .record "CausalRequestRecord" true [need "run_id" runId, need "phase" (among ["causal"]),
    need "binding" (.record "CausalRequestBinding" true [need "domain" (among ["software"])]),
    need "workflow_id" (among ["systemic-investigation"]), need "directory" string, need "files" (.map sha),
    need "claim" claim, need "owner" owner, need "evidence" (.list evidence)]

def reviewReceipt : Schema :=
  .record "ReviewReceipt" true [need "payload" string, need "review_run" runId]

def reviewPayload : Schema :=
  .record "ReviewPayload" true [need "verdict" (among ["accepted", "repair"]), need "request_sha256" sha,
    preset "findings" (.list string) (.arr #[]), preset "evidence" (.list string) (.arr #[])]

def reviewState : Schema :=
  .record "ReviewRunState" false [need "workflow_id" string, need "status" string,
    need "inputs" (.record "ReviewRunInputs" false [need "request" string])]

def undecided (reason : String) : Json :=
  Json.mkObj [("kind", "predicate-unsettled"), ("reason", .str reason)]

def observe (seen settings stated holder : Json) : Json :=
  if !(get stated "kind" == .str "permission_admitted_action" && get holder "kind" == .str "harness-permission") then
    undecided "different-claim-or-owner"
  else if !(text (get seen "incident")).startsWith "dzackgarza/ai#141" then undecided "unrecognized"
  else if get (get seen "invocation") "session_id" != .str "ses_d87057280ffeX3NysMA50wKsMM" then
    undecided "conflicting"
  else if get (get seen "outcome") "completed_children" != get seen "completed_child_results" then
    undecided "conflicting"
  else if get (get seen "invocation") "action" != get stated "action" then undecided "different-claim-or-owner"
  else
    let asked := get stated "action" == .str "question"
    let acting := get settings (if asked then "orchestrator_question" else "orchestrator_edit")
    let results := rows (get seen "completed_child_results")
    let located := Json.arr ([get (get seen "invocation") "locator", get settings "locator"]
      ++ results.map (get · "locator")).toArray
    let matched (label : String) : Json :=
      Json.mkObj [("kind", .str label), ("conclusion", stated), ("owner", holder), ("evidence", located)]
    if get acting "resolved" != .str "allow" || get acting "matched_action" != .str "*"
        || !(rows (get acting "later_matching_denials")).isEmpty then undecided "conflicting"
    else if !asked then matched "f2-direct-edit-permission"
    else if results.length != 6 || get (get settings "general_question") "resolved" != .str "deny" then
      undecided "conflicting"
    else matched "f1-modal-question-permission"

theorem foreign_undecided {seen settings stated holder : Json}
    (other : (get stated "kind" == .str "permission_admitted_action") = false) :
    observe seen settings stated holder = undecided "different-claim-or-owner" := by
  simp [observe, other]

def reviewed (investigation review workflow status bound expected verdict : String)
    (request : Json) : Except String Json :=
  if review == investigation then .error "The causal assessor must be a distinct native review run"
  else if workflow != "review" then .error "Causal assessment must come from the native review workflow"
  else if status != "completed" then .error "Causal assessment requires a completed review run"
  else if bound != expected then .error "The review receipt binds a different causal request"
  else if verdict == "repair" then
    .ok (Json.mkObj [("kind", "adverse-independent-assessment"), ("verdict", "repair"),
      ("request_sha256", .str bound)])
  else if (rows (get request "evidence")).isEmpty then
    .error "An accepted causal assessment needs evidence locators"
  else .ok (Json.mkObj [("kind", "accepted-independent-assessment"), ("investigation_run", .str investigation),
    ("review_run", .str review), ("review_workflow", "review"), ("review_status", "completed"),
    ("request_sha256", .str bound), ("conclusion", get request "claim"), ("owner", get request "owner"),
    ("evidence", get request "evidence")])

theorem own_review_refused {run workflow status bound expected verdict : String} {request : Json} :
    reviewed run run workflow status bound expected verdict request
      = .error "The causal assessor must be a distinct native review run" := by
  simp [reviewed]

def sealable (order decision judged : Json) : Option String :=
  let admission := get order "admission"
  if get judged "kind" == .str "adverse-independent-assessment" then
    some "An adverse causal assessment cannot support a commission"
  else if get admission "kind" == .str "accepted-independent-assessment" then
    if judged == .null then some "The run holds no independent assessment. Record the review with assess first"
    else if judged != admission then some "The commission differs from its independent assessment"
    else if get decision "kind" == .str "f1-modal-question-permission"
        || get decision "kind" == .str "f2-direct-edit-permission" then
      some "The commission differs from its observation decision"
    else none
  else if judged != .null then some "The commission differs from its causal assessment"
  else if decision != .null && decision != admission then
    some "The commission differs from its observation decision"
  else none

theorem adverse_unsealable {order decision judged : Json}
    (adverse : (get judged "kind" == .str "adverse-independent-assessment") = true) :
    sealable order decision judged = some "An adverse causal assessment cannot support a commission" := by
  simp [sealable, adverse]

def read (schema : Schema) (path : System.FilePath) : IO Json := do
  IO.ofExcept (check schema (← load path))

def store (path : System.FilePath) (value : Json) : IO Unit :=
  IO.FS.writeFile path (value.pretty ++ "\n")

def name (run : System.FilePath) : String :=
  (run.components.filter (!·.isEmpty)).getLast?.getD ""

def stamp (order : Json) : IO String := sha256 (canonical order)

def intact (path : System.FilePath) : IO Json := do
  let closed ← read sealed path
  if (← stamp (get closed "commission")) != text (get closed "sha256") then
    throw (IO.userError "The commission seal does not match its contents")
  return closed

def observed (run : System.FilePath) : IO Unit := do
  let stated ← read claim (run / "claim.json")
  let holder ← read owner (run / "owner.json")
  let decision ← if get stated "kind" == .str "permission_admitted_action"
      && get holder "kind" == .str "harness-permission" then do
      let seen ← read incident (run / "incident.json")
      let settings ← read configuration (run / "configuration.json")
      pure (observe seen settings stated holder)
    else pure (undecided "different-claim-or-owner")
  store (run / "observation.json") decision
  IO.println decision.compress

def prepare (run request : System.FilePath) : IO Unit := do
  let decision ← read observation (run / "observation.json")
  if get decision "kind" != .str "predicate-unsettled" then
    throw (IO.userError "Causal review preparation requires a predicate-unsettled decision")
  let record ← read causalRecord (run / "causal-record.json")
  IO.FS.createDirAll request
  let written := record.pretty ++ "\n"
  IO.FS.writeFile (request / "causal-record.json") written
  IO.FS.writeBinFile (request / "original-request.md") (← IO.FS.readBinFile (run / "request.md"))
  let directory := (← IO.FS.realPath request).toString
  let bound ← IO.ofExcept (check causalRequest (Json.mkObj [("run_id", .str (name run)), ("phase", "causal"),
    ("binding", Json.mkObj [("domain", "software")]), ("workflow_id", "systemic-investigation"),
    ("directory", .str directory),
    ("files", Json.mkObj [("causal-record.json", .str (← sha256 written)),
      ("original-request.md", .str (← fileDigest (request / "original-request.md")))]),
    ("claim", get record "claim"), ("owner", get record "owner"), ("evidence", get record "evidence")]))
  store (request / "request.json") bound
  IO.println (Json.mkObj [("directory", .str directory),
    ("request_sha256", .str (← fileDigest (request / "request.json")))]).compress

def assess (run request : System.FilePath) : IO Unit := do
  let bound ← read causalRequest (request / "request.json")
  if get bound "run_id" != .str (name run) then
    throw (IO.userError "The causal request belongs to a different investigation run")
  for (file, digest) in entries (get bound "files") do
    if .str (← fileDigest (request / file)) != digest then
      throw (IO.userError s!"Causal request evidence changed: {file}")
  let receipt ← read reviewReceipt (request / "receipt.json")
  let review := text (get receipt "review_run")
  let state ← read reviewState ((run.parent.getD ".") / review / "state.json")
  let judgedAt ← try pure (some (← IO.FS.realPath (text (get (get state "inputs") "request")))) catch _ => pure none
  if judgedAt != some (← IO.FS.realPath request) then
    throw (IO.userError "The review run judged a different causal request")
  let payload ← IO.ofExcept (Json.parse (text (get receipt "payload")) >>= check reviewPayload)
  let judged ← IO.ofExcept (reviewed (name run) review (text (get state "workflow_id"))
    (text (get state "status")) (text (get payload "request_sha256"))
    (← fileDigest (request / "request.json")) (text (get payload "verdict")) bound)
  store (run / "assessment.json") judged
  IO.println judged.compress

def close (run : System.FilePath) : IO Unit := do
  let order ← read commission (run / "commission-input.json")
  let decision ← read observation (run / "observation.json")
  let judged ← if ← (run / "assessment.json").pathExists then read assessment (run / "assessment.json")
    else pure .null
  if let some reason := sealable order decision judged then throw (IO.userError reason)
  let digest ← stamp order
  let current := run / "invalidation.json"
  let earlier := fun (voided : String) => run / s!"invalidation-{voided}.json"
  let voided ← if ← current.pathExists then pure (some (text (get (← load current) "commission_sha256"))) else pure none
  if voided == some digest || (← (earlier digest).pathExists) then
    throw (IO.userError "Counterevidence voided this commission. Change commission-input.json and seal again")
  store (run / "commission.json") (Json.mkObj [("commission", order), ("sha256", .str digest)])
  -- The invalidation keeps its name until the new commission is stored, so no stop revives the old one.
  if let some old := voided then IO.FS.rename current (earlier old)
  IO.println (Json.mkObj [("sha256", .str digest)]).compress

def git (checkout : String) (arguments : Array String) : IO IO.Process.Output :=
  IO.Process.output { cmd := "git", args := #["-C", checkout] ++ arguments }

def advertised (output : String) : Option (String × String) :=
  match output.splitOn "\n" with
  | [head, tip, ""] =>
    match head.splitOn "\t", tip.splitOn "\t" with
    | [symbolic, "HEAD"], [commit, "HEAD"] =>
      let ref := String.ofList (symbolic.toList.drop 5)
      if symbolic.startsWith "ref: refs/heads/" && ref.length > 11 && ref.all (fun (c : Char) => !space c)
          && commit.length == 40 && commit.all lowerHex then some (ref, commit)
      else none
    | _, _ => none
  | _ => none

def verify (run : System.FilePath) : IO Unit := do
  let record ← read deliveryRecord (run / "delivery.json")
  let order := get (← intact (run / "commission.json")) "commission"
  let route := get order "delivery"
  let checkout := text (get order "checkout")
  let mut remote := "origin"
  let mut ref := text (get route "ref")
  let mut fetched := ""
  if get route "kind" == .str "native-main" then
    remote := text (get route "remote")
    let fetch ← git checkout #["fetch", "--", remote, ref]
    if fetch.exitCode != 0 then throw (IO.userError s!"git fetch exited {fetch.exitCode}: {strip fetch.stderr}")
    let head ← git checkout #["rev-parse", "FETCH_HEAD"]
    if head.exitCode != 0 then throw (IO.userError s!"git rev-parse exited {head.exitCode}")
    fetched := strip head.stdout
  else
    let listed ← git checkout #["ls-remote", "--symref", "--exit-code", remote, "HEAD"]
    if listed.exitCode != 0 then throw (IO.userError s!"git ls-remote exited {listed.exitCode}")
    let some (branch, tip) := advertised listed.stdout
      | throw (IO.userError "The publication remote must advertise one default branch and tip")
    ref := branch
    fetched := tip
  let ancestor ← git checkout #["merge-base", "--is-ancestor", text (get record "tested_sha"), fetched]
  if ancestor.exitCode == 1 then
    throw (IO.userError s!"The tested revision is not on the fetched {ref} history")
  if ancestor.exitCode != 0 then throw (IO.userError s!"git merge-base exited {ancestor.exitCode}")
  let verified ← IO.ofExcept (check revision (.str fetched))
  IO.println (Json.mkObj [("tested_sha", get record "tested_sha"), ("published_sha", get record "published_sha"),
    ("remote", .str remote), ("fetched_ref", .str ref), ("fetched_revision", verified),
    ("tested_sha_is_ancestor", true), ("consumer_evidence", get record "consumer_evidence"),
    ("original_operation_evidence", get record "original_operation_evidence")]).compress

def invalidate (run : System.FilePath) : IO Unit := do
  let against ← read (.record "CounterevidenceRecord" true [need "locator" evidence]) (run / "counterevidence.json")
  let closed ← read sealed (run / "commission.json")
  let record := Json.mkObj [("error", Json.mkObj [("kind", "invalidated-commission")]),
    ("locator", get against "locator"), ("commission_sha256", get closed "sha256")]
  store (run / "invalidation.json") record
  IO.println record.compress

def reported (operation : String) (action : IO Unit) : IO UInt32 := do
  try
    action
    return 0
  catch error =>
    IO.eprintln s!"Systemic investigation {operation} failed: {error}"
    return 1

def passage (source first last : String) : Except String String := do
  let (_, tail) ← match source.splitOn first with
    | head :: rest@(_ :: _) => pure (head, first ++ first.intercalate rest)
    | _ => throw s!"The procedure has no section {first}"
  match tail.splitOn last with
  | body :: _ :: _ => pure (strip body)
  | _ => throw s!"The procedure has no section {last} after {first}"

theorem passage_starts {source first last body : String} (found : passage source first last = .ok body) :
    (source.splitOn first).length > 1 := by
  unfold passage at found
  split at found <;> simp_all [bind, Except.bind]

def authority (run : String) : IO Unit := do
  let stated := (run : System.FilePath) / "request.md"
  let request ← if ← System.FilePath.pathExists stated then pure (strip (← IO.FS.readFile stated)) else pure ""
  let skill := ((← IO.getEnv "HOME").getD "") ++ "/ai/opencode/skills/systematic-debugging"
  let procedure ← IO.ofExcept (passage (← IO.FS.readFile (skill ++ "/SKILL.md")) "## Iron Law" "## Supporting References")
  let deduction ← IO.FS.readFile (skill ++ "/references/deductive-reasoning.md")
  IO.println (Json.mkObj [("request", .str request), ("procedure", .str procedure), ("deduction", .str deduction)]).compress

def main : List String → IO UInt32
  | ["authority", run] => reported "authority" (authority run)
  | ["intake", run] => reported "intake" do
    IO.println (← read intakeRecord ((run : System.FilePath) / "intake.json")).compress
  | ["observe", run] => reported "observe" (observed run)
  | ["prepare-review", run, request] => reported "prepare-review" (prepare run request)
  | ["assess", run, request] => reported "assess" (assess run request)
  | ["verify", run] => reported "verify" (verify run)
  | ["invalidate", run] => reported "invalidate" (invalidate run)
  | ["sealed", path] => reported "sealed" (discard <| intact path)
  | operation :: _ => do
    IO.eprintln s!"Unknown systemic investigation operation: {operation}"
    return 1
  | [] => do
    IO.eprintln "A systemic investigation operation is required"
    return 1

end OpenMath.Investigation
