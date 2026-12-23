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

def recoveryBody (item row : Json) : String :=
  let listed := ", ".intercalate ((rows (get row "corrections")).map shown)
  let corrections := if listed.isEmpty then "none" else listed
  s!"# Current action\\n\\n{shown (get row "action")}\\n\\n"
    ++ s!"Run {shown (get item "run_id")} in {shown (get item "repository")} {shown (get item "checkout")} at step {shown (get item "step")}. "
    ++ s!"Original assignment: {shown (get item "work_unit")}. Source: {shown (get row "source")}. "
    ++ s!"Consumer: {shown (get row "consumer")}. Corrections: {corrections}.\\n"
    ++ "Keep the original subject, acceptance criteria and review boundary. No later task.\\n"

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
    let mut row := Json.mkObj ([("return", Json.str (shown (answer "return"))),
      ("source", .str (shown (answer "source"))), ("consumer", .str (shown (answer "consumer"))),
      ("cause", if cause == "None" then .null else .str cause),
      ("owner", .str (shown (either (answer "owner") (get item "holder")))),
      ("corrections", Json.arr ((rows (get item "corrections")).map (get · "path")).toArray),
      ("writes", strings writes)]
      ++ (["effect", "reconciliation"].filter fun name => truthy (answer name)).map
        fun name => (name, Json.str (shown (answer name))))
    row := row.setObjVal! "action" (.str (action item row cause (shown (answer "next"))))
    let consumer := shown (get row "consumer")
    let wait (row : Json) (kind operation detail : String) (extra : List (String × Json) := []) : Json :=
      row.setObjVal! "wait" (Json.mkObj ([("kind", Json.str kind), ("operation", .str operation),
        ("evidence", .str detail)] ++ extra))
    if unsettled then
      found := upsert found id (wait row "uncertain" "reconcile provider delivery"
        (shown (either (answer "reconciliation") (get (get answers s!"{id}:return") "evidence"))))
      continue
    if cause == "pause" then
      found := upsert found id (wait row "pause" consumer (proof "return"))
      continue
    if cause == "job" && answer "job" != .str "succeeded" then
      found := upsert found id (wait row "dependency" consumer
        s!"job {shown (get item "job")} {shown (answer "job")}: {proof "return"}")
      continue
    if cause == "tool" && !preparing then
      found := upsert found id (wait row "dependency" consumer
        s!"installation owner {shown (get row "owner")}: {proof "return"}")
      continue
    if truthy (get item "research_operation") && !Recovery.canResume
        (truthy (get item "work_unit") && !truthy (get item "bind_holder"))
        (answer "available" == .bool true) (cause != "partial" && cause != "status")
        (truthy (get item "pending") && answer "resolved_delivery" != .bool true) then
      unless has answers s!"{id}:available" do throw (IO.userError s!"'{id}:available'")
      found := upsert found id (wait row "dependency" consumer
        s!"Holder lacks the immediate input or authority ({cause}): {proof "available"}")
      continue
    if blocked && !preparing && !truthy (answer "available") then
      unless has answers s!"{id}:available" do throw (IO.userError s!"'{id}:available'")
      found := upsert found id (wait row "dependency" consumer
        s!"{shown (get row "owner")} has not made the prerequisite available: {proof "available"}")
      continue
    if answer "fits" == .bool false then
      let some required := (strip (shown (answer "required"))).toInt?
        | throw (IO.userError s!"{id}:required is not an integer")
      if (available.getInt?).toOption.any (required ≤ ·) then
        throw (IO.userError s!"{id}:required fits the available bytes; answer fits true")
      found := upsert found id (wait row "space" consumer (proof "return") [("required_bytes", toJson required)])
      continue
    if limited then
      found := upsert found id (wait row "quota" consumer "a provider usage meter is at 100 percent")
      continue
    if cause == "capacity" then
      throw (IO.userError s!"{id}:obstacle is capacity, but the operation fits and usage and agent capacity remain")
    if sent.contains (get item "repository") then
      found := upsert found id (wait row "dependency" consumer "the repository already has its ordered operation")
      continue
    if preparing then
      row := row.setObjVal! "action" (.str s!"Install only the shared-environment owner's managed trash for {id}.")
    if get row "action" == get prior "last_sent" then
      found := upsert found id (wait row "dependency" consumer
        s!"unchanged obstacle after the same remedy; escalate to the coordinator: {proof "return"}")
      continue
    if preparing then
      found := upsert found id (merge row [("send", true), ("prepare_file", answer "prepare")])
      sent := sent ++ [get item "repository"]
      continue
    if blocked then
      row := row.setObjVal! "resolution" (.str (shown (either (answer "observation")
        (get (get answers s!"{id}:available") "evidence"))))
    if truthy (get item "maintenance") then
      if retest then
        found := upsert found id (wait row "dependency" consumer "one maintenance retest per cycle across the VM")
        continue
      retest := true
      row := row.setObjVal! "evidence_file" (.str (shown (answer "proof")))
    let body := recoveryBody item row
    if (rows (get item "attempted_attachments")).contains (.str (← sha256 body)) then
      found := upsert found id (wait row "dependency" consumer
        "previous delivery requires reconciliation; no repeated instruction")
      continue
    let path := run / "attachments" / s!"{id}.md"
    IO.FS.writeFile path body
    found := upsert found id (merge row [("send", true), ("attachment_file", path.toString)])
    sent := sent ++ [get item "repository"]
  IO.FS.writeFile (run / "returns.json") (Json.mkObj found).pretty
  IO.println (Json.mkObj [("sends", (found.filter fun (_, row) => truthy (get row "send")).length),
    ("rows", found.length)]).compress

def main : List String → IO UInt32
  | ["holds", run] => guarded (holds run)
  | ["compose", run] => guarded (compose run)
  | arguments => Decide.main arguments

end OpenMath.Holds
