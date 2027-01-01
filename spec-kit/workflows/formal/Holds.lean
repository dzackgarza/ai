import Collect
import Decide
import Recovery
import Wire

open Lean

namespace OpenMath.Holds

open Wire Orchestrator Collect Decide

def achieved : List String := ["changed-source", "relevant-check", "exact-obstacle", "status-only", "none"]

def obstacles : List String := ["construction", "premise", "review", "tool", "job", "pause", "capacity"]

def jobs : List String := ["pending", "failed", "succeeded"]

def holdQuestions (item : Json) (available : Json) : List Json :=
  let run := shown (get item "run_id")
  let about := s!"{shown (get item "repository")} {shown (get item "checkout")} {run} ({shown (get item "state")}, step {shown (get item "step")}, holder {shown (get item "holder")})"
  let ask (name kind body : String) (options : List String := [])
      (clause : Option (String × Json) := none) : Json :=
    question s!"{run}:{name}" about kind body options (clause.map fun (asked, value) => (s!"{run}:{asked}", value))
  let blocked := get item "state" == .str "blocked"
  let prior := get item "prior"
  [ask "return" "locator" "Give the locator of the holder's latest return: the chat turn or the native run record.",
   ask "achieved" "enum" "What did that return achieve?" achieved,
   ask "obstacle" "enum" "What is the exact obstacle?" obstacles (some ("achieved", "exact-obstacle")),
   ask "source" "text" "Name the artifact you read and what you observed in it.",
   ask "consumer" "text" "Name the immediate operation that consumes that artifact.",
   ask "next" "text" "Name the exact source and declaration that the holder works on next, or the correction and the distinction to test.",
   (ask "owner" "text" "Name who must act on the obstacle: the planner, the source authority, the review consumer, the installation owner or the holder.").setObjVal!
     "when" (Json.mkObj [("question", .str s!"{run}:obstacle"), ("in", strings obstacles)]),
   ask "writes" "text" "List the repository paths that the immediate operation writes, separated by commas.",
   ask "fits" "bool" s!"Do the bytes that the immediate operation alone requires fit in the {shown available} available bytes?",
   ask "required" "text" "Give the bytes that the immediate operation alone requires, as an integer." []
     (some ("fits", false))]
  ++ (if truthy (get item "job") then
      [ask "job" "enum" s!"What is the outcome of job {shown (get item "job")} in the holder's latest records?" jobs]
    else [])
  ++ (if blocked then
      [ask "available" "bool" (if truthy (get item "research_operation") then
        s!"Do the current source, native assignment and holder's return confirm all inputs and authority for the holder's own next operation ({shown (get item "research_operation")})? Cite them. Answer false for any external dependency, changed assignment or delegated work."
       else "Is the prerequisite that the block names available now, by the evidence of its owner?")]
    else [])
  ++ (if blocked && truthy (get item "maintenance") then
      [ask "prepare" "locator" "Give the absolute path of the shared-environment owner's provider-trash-RUN-preparation.json for this run, or none.",
       ask "proof" "locator" "Give the absolute path of the shared-environment owner's provider check .stdout for this run." []
         (some ("available", true)),
       ask "observation" "text" "Quote the successful observation exactly as the provider check prints it." []
         (some ("available", true))]
    else [])
  ++ (if truthy prior && truthy (get prior "delivery") then
      [ask "effect" "text" "Compare the previous intervention with its consumer: what changed, or did not change, after it?"]
    else [])
  ++ (if truthy (get item "pending") || get (get prior "wait") "kind" == .str "uncertain" then
      [ask "resolved_delivery" "bool" "Does the provider log conclusively settle the interrupted dispatch and show that no earlier instruction is still pending?",
       ask "reconciliation" "text" "Reconcile the earlier interrupted or uncertain dispatch from the provider log."]
    else [])

def inspection (run : System.FilePath) : IO Json := do
  return get (get (get (get (← load (run / "state.json")) "step_results") "inspect-holds") "output") "data"

def holds (run : System.FilePath) : IO Unit := do
  let seen ← inspection run
  let questions := (rows (get seen "holds")).flatMap fun item =>
    holdQuestions item (get (get (get seen "resources") "disk") "available_bytes")
  IO.FS.writeFile (run / "recover-questions.json") (Json.arr questions.toArray).pretty
  let listed := render questions
  IO.println (Json.mkObj [("ask", if questions.isEmpty then "no" else "yes"), ("asked", questions.length),
    ("questionnaire", if listed.isEmpty then "- none" else listed)]).compress

def recoveryBody (item row : Json) : Json :=
  Json.mkObj [("schema_version",.str "speckit.recovery.v1"),("run_id",get item "run_id"),
    ("repository",get item "repository"),("checkout",get item "checkout"),("step",get item "step"),
    ("work_unit",get item "work_unit"),("source",get row "source"),("consumer",get row "consumer"),
    ("action",get row "action"),("corrections",get row "corrections")]

theorem recovery_bound (item row : Json) :
    get (recoveryBody item row) "run_id" = get item "run_id" ∧
    get (recoveryBody item row) "work_unit" = get item "work_unit" ∧
    get (recoveryBody item row) "action" = get row "action" := by
  exact ⟨rfl,rfl,rfl⟩

def action (item row : Json) (cause next : String) : String :=
  let source := shown (get row "source")
  let consumer := shown (get row "consumer")
  let owner := shown (get row "owner")
  if (shown (get item "step")).splitOn ":" |>.contains "verify-enforcement" then
    s!"Independently verify the producer's completed artifact {source} at {consumer}. Do not author or repair the producer's work."
  else if truthy (get item "research_operation") && (cause == "partial" || cause == "status") then
    s!"Continue your assigned work from {source}. Use the existing source and library results for {next}. Check the full original operation at {consumer}. Keep the same scope and attempt budget. Only unblock with successful evidence at that operation. A helper alone cannot discharge the block."
  else if cause == "partial" then s!"Continue from {source}: work on {next} and check it at {consumer}."
  else if cause == "status" then s!"Work on {next} now and check it at {consumer}."
  else if cause == "premise" then
    s!"Correction from {owner}: {source}. Test this distinction in the actual target: {next}."
  else if cause == "construction" then
    s!"Check the authorized construction at {consumer}. Preserve the original scope and do not start a new construction."
  else if cause == "review" then s!"Give the review receipt {source} to its native consumer {consumer}."
  else if cause == "job" then
    s!"Job {shown (get item "job")} succeeded: {source}. Recheck {consumer} at its exact pin and record speckit-flow unblock only with its successful evidence."
  else s!"Route the {cause} obstacle of {consumer} to {owner}."

structure Reading where
  unsettled : Bool
  paused : Bool
  job : Bool
  succeeded : Bool
  tool : Bool
  preparing : Bool
  research : Bool
  resumable : Bool
  blocked : Bool
  available : Bool
  fits : Bool
  limited : Bool
  capacity : Bool
  served : Bool
  same : Bool
  maintenance : Bool
  retested : Bool
  delivered : Bool

inductive Outcome where
  | uncertain | pause | job | installation | authority | prerequisite | space | quota | contradiction
  | repository | unchanged | prepare | retest | reconcile | recover
  deriving DecidableEq

def outcome (r : Reading) : Outcome :=
  if r.unsettled then .uncertain
  else if r.paused then .pause
  else if r.job && !r.succeeded then .job
  else if r.tool && !r.preparing then .installation
  else if r.research && !r.resumable then .authority
  else if r.blocked && !r.preparing && !r.available then .prerequisite
  else if !r.fits then .space
  else if r.limited then .quota
  else if r.capacity then .contradiction
  else if r.served then .repository
  else if r.same then .unchanged
  else if r.preparing then .prepare
  else if r.maintenance && r.retested then .retest
  else if r.delivered then .reconcile
  else .recover

theorem send_guarded {r : Reading} (sent : outcome r = .prepare ∨ outcome r = .recover) :
    r.unsettled = false ∧ r.paused = false ∧ r.fits = true ∧ r.limited = false ∧ r.served = false
      ∧ r.same = false := by
  unfold outcome at sent
  repeat' split at sent
  all_goals simp_all

theorem recovery_available {r : Reading} (sent : outcome r = .recover) (held : r.blocked = true) :
    r.available = true ∧ (r.research = true → r.resumable = true) := by
  unfold outcome at sent
  repeat' split at sent
  all_goals simp_all

theorem recovery_new {r : Reading} (sent : outcome r = .recover) :
    r.delivered = false ∧ (r.maintenance = true → r.retested = false) := by
  unfold outcome at sent
  repeat' split at sent
  all_goals simp_all

theorem unsettled_waits {r : Reading} (open_ : r.unsettled = true) : outcome r = .uncertain := by
  simp [outcome, open_]

def compose (run : System.FilePath) : IO Unit := do
  let seen ← inspection run
  let available := get (get (get seen "resources") "disk") "available_bytes"
  let program := (← IO.appPath).toString
  let checked ← IO.Process.output
    { cmd := program, args := #["orchestrator", "answers", run.toString, "recover-"] }
  if checked.exitCode != 0 then throw (IO.userError (strip checked.stderr))
  let answers ← if ← (run / "recover-answers.json").pathExists then load (run / "recover-answers.json")
    else pure empty
  let limited := truthy (get (← load (run / "facts.json")) "limited")
  IO.FS.createDirAll (run / "attachments")
  let mut found : List (String × Json) := []
  let mut sent : List Json := []
  let mut retest := false
  for item in rows (get seen "holds") do
    let id := shown (get item "run_id")
    let answer (name : String) : Json := get (get answers s!"{id}:{name}") "value"
    let proof (name : String) : String := shown (get (get answers s!"{id}:{name}") "evidence")
    let cause := if answer "achieved" == .str "changed-source" || answer "achieved" == .str "relevant-check"
      then "partial" else if answer "achieved" == .str "exact-obstacle" then shown (answer "obstacle")
      else "status"
    let writes := (((shown (answer "writes")).splitOn ",").map strip).filter (!·.isEmpty)
      |>.eraseDups.mergeSort fun a b => Decidable.decide (a ≤ b)
    let prior := get item "prior"
    let blocked := get item "state" == .str "blocked"
    let unsettled := (truthy (get item "pending") || get (get prior "wait") "kind" == .str "uncertain")
      && answer "resolved_delivery" != .bool true
    let preparing := cause == "tool" && truthy (get item "maintenance") && blocked
      && !truthy (get item "pending") && answer "prepare" != .null && answer "prepare" != .str "none"
    let row := Json.mkObj ([("return", Json.str (shown (answer "return"))),
      ("source", .str (shown (answer "source"))), ("consumer", .str (shown (answer "consumer"))),
      ("cause", if cause == "None" then .null else .str cause),
      ("owner", .str (shown (either (answer "owner") (get item "holder")))),
      ("corrections", Json.arr ((rows (get item "corrections")).map (get · "path")).toArray),
      ("writes", strings writes)]
      ++ (["effect", "reconciliation"].filter fun name => truthy (answer name)).map
        fun name => (name, Json.str (shown (answer name))))
    let row := row.setObjVal! "action" (.str (action item row cause (shown (answer "next"))))
    let consumer := shown (get row "consumer")
    let wait (row : Json) (kind operation detail : String) (extra : List (String × Json) := []) : Json :=
      row.setObjVal! "wait" (Json.mkObj ([("kind", Json.str kind), ("operation", .str operation),
        ("evidence", .str detail)] ++ extra))
    let installing := s!"Install only the shared-environment owner's managed trash for {id}."
    let intended := if preparing then Json.str installing else get row "action"
    let maintained := truthy (get item "maintenance")
    let resumable := Recovery.canResume (truthy (get item "work_unit") && !truthy (get item "bind_holder"))
      (answer "available" == .bool true) (cause != "partial" && cause != "status")
      (truthy (get item "pending") && answer "resolved_delivery" != .bool true)
    let reading : Reading := {
      unsettled, paused := cause == "pause", job := cause == "job", succeeded := answer "job" == .str "succeeded",
      tool := cause == "tool", preparing, research := truthy (get item "research_operation"), resumable, blocked,
      available := truthy (answer "available"), fits := answer "fits" != .bool false, limited,
      capacity := cause == "capacity", served := sent.contains (get item "repository"),
      same := intended == get prior "last_sent", maintenance := maintained, retested := retest, delivered := false }
    let mut full := row
    if blocked then
      full := full.setObjVal! "resolution" (.str (shown (either (answer "observation")
        (get (get answers s!"{id}:available") "evidence"))))
    if maintained && !retest then full := full.setObjVal! "evidence_file" (.str (shown (answer "proof")))
    let body := (recoveryBody item full).compress
    let delivered ← if outcome reading == .recover then
        pure ((rows (get item "attempted_attachments")).contains (.str (← sha256 body)))
      else pure false
    let decided := outcome {reading with delivered}
    if [Outcome.authority, .prerequisite].contains decided && !has answers s!"{id}:available" then
      throw (IO.userError s!"'{id}:available'")
    if maintained && [Outcome.reconcile, .recover].contains decided then retest := true
    if [Outcome.prepare, .recover].contains decided then sent := sent ++ [get item "repository"]
    let held ← match decided with
      | .uncertain => pure (wait row "uncertain" "reconcile provider delivery"
          (shown (either (answer "reconciliation") (get (get answers s!"{id}:return") "evidence"))))
      | .pause => pure (wait row "pause" consumer (proof "return"))
      | .job => pure (wait row "dependency" consumer
          s!"job {shown (get item "job")} {shown (answer "job")}: {proof "return"}")
      | .installation => pure (wait row "dependency" consumer
          s!"installation owner {shown (get row "owner")}: {proof "return"}")
      | .authority => pure (wait row "dependency" consumer
          s!"Holder lacks the immediate input or authority ({cause}): {proof "available"}")
      | .prerequisite => pure (wait row "dependency" consumer
          s!"{shown (get row "owner")} has not made the prerequisite available: {proof "available"}")
      | .space =>
        let some required := (strip (shown (answer "required"))).toInt?
          | throw (IO.userError s!"{id}:required is not an integer")
        if (available.getInt?).toOption.any (required ≤ ·) then
          throw (IO.userError s!"{id}:required fits the available bytes; answer fits true")
        pure (wait row "space" consumer (proof "return") [("required_bytes", toJson required)])
      | .quota => pure (wait row "quota" consumer "a provider usage meter is at 100 percent")
      | .contradiction =>
        throw (IO.userError s!"{id}:obstacle is capacity, but the operation fits and usage and agent capacity remain")
      | .repository => pure (wait row "dependency" consumer "the repository already has its ordered operation")
      | .unchanged => pure (wait (row.setObjVal! "action" intended) "dependency" consumer
          s!"unchanged obstacle after the same remedy; escalate to the coordinator: {proof "return"}")
      | .prepare => pure (merge (row.setObjVal! "action" intended)
          [("send", true), ("prepare_file", answer "prepare")])
      | .retest => pure (wait full "dependency" consumer "one maintenance retest per cycle across the VM")
      | .reconcile => pure (wait full "dependency" consumer
          "previous delivery requires reconciliation; no repeated instruction")
      | .recover =>
        let path := run / "attachments" / s!"{id}.json"
        IO.FS.writeFile path body
        pure (merge full [("send", true), ("attachment_file", path.toString)])
    found := upsert found id held
  IO.FS.writeFile (run / "returns.json") (Json.mkObj found).pretty
  IO.println (Json.mkObj [("sends", (found.filter fun (_, row) => truthy (get row "send")).length),
    ("rows", found.length)]).compress

def main : List String → IO UInt32
  | ["holds", run] => guarded (holds run)
  | ["compose", run] => guarded (compose run)
  | arguments => Decide.main arguments

end OpenMath.Holds
