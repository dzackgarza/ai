import Collect
import Cycle
import Recovery
import Supervision
import Wire

open Lean

namespace OpenMath.Decide

open Wire Orchestrator Collect

def merge (base : Json) (fields : List (String × Json)) : Json :=
  fields.foldl (fun record field => record.setObjVal! field.1 field.2) base

def literal (value : String) : String :=
  let mark := if value.contains '\'' && !value.contains '"' then '"' else '\''
  String.singleton mark ++ String.join (value.toList.map fun c =>
    if c == '\\' then "\\\\" else if c == mark then "\\" ++ String.singleton c
    else if c == '\n' then "\\n" else if c == '\r' then "\\r" else if c == '\t' then "\\t"
    else String.singleton c) ++ String.singleton mark

partial def repr : Json → String
  | .null => "None"
  | .bool true => "True"
  | .bool false => "False"
  | .str value => literal value
  | .arr items => "[" ++ ", ".intercalate (items.toList.map repr) ++ "]"
  | .obj fields =>
    "{" ++ ", ".intercalate (fields.toList.map fun (key, value) => s!"{literal key}: {repr value}") ++ "}"
  | value => value.compress

def shown : Json → String
  | .str value => value
  | value => repr value

def word (value : Json) : String := if truthy value then shown value else ""

def plain (c : Char) : Bool := c.isAlphanum || "_@%+=:,./-".contains c

def quote (value : String) : String :=
  if !value.isEmpty && value.all plain then value else "'" ++ String.join (value.toList.map fun c =>
    if c == '\'' then "'\"'\"'" else String.singleton c) ++ "'"

def join (words : List String) : String := " ".intercalate (words.map quote)

def pull : String := "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash"

def owners : List (String × String) :=
  [("environment", "the disk-repair owner or the owner of the shared worker environment"),
   ("planning", "the planning authority of the task"),
   ("installation", "the installation owner of the tool"),
   ("source-authority", "the source authority of the task"),
   ("review-consumer", "the original consumer of the review receipt"),
   ("upstream", "the owner's fork of the upstream project, or the owner's repository that absorbs the change")]

theorem owners_routes : owners.map Prod.fst = routes := rfl

/-- The name of a repository without its owner: what stands after the first slash. -/
def project (repository : String) : String :=
  String.ofList ((repository.toList.dropWhile (· != '/')).drop 1)

def worker (checkout : String) (command : List String) : String :=
  s!"{pull} && cd ~/repo/{quote checkout} && {join command}"

def identifiers : List String :=
  ["key", "repository", "checkout", "run_id", "work_unit", "holder", "state", "step", "updated"]

def subject (need : Json) : List (String × Json) :=
  identifiers.filterMap fun field => (need.getObjVal? field).toOption.map fun value => (field, value)

theorem subject_identifiers {need : Json} {pair : String × Json} (member : pair ∈ subject need) :
    pair.1 ∈ identifiers := by
  simp only [subject, List.mem_filterMap] at member
  obtain ⟨field, listed, found⟩ := member
  cases recorded : (need.getObjVal? field).toOption with
  | none => simp [recorded] at found
  | some value =>
    simp [recorded] at found
    simpa [← found] using listed

def waiting (need : Json) (kind detail : String) : Json :=
  Json.mkObj (subject need ++ [("kind", Json.str "wait"),
    ("wait", Json.mkObj [("kind", kind), ("evidence", detail)])])

def reconciliation (need : Json) (reason : String) : Json :=
  merge need [("kind", "work"), ("work", .str (s!"Reconcile {shown (get need "repository")} at {shown (get need "key")} with the planning or infrastructure owner. "
    ++ s!"Check the fresh native record, governing issue, task list, assignment and receipt. Diagnostic: {reason}. "
    ++ "Repair the binding, authority or ordering defect in place. Preserve the original task and its full acceptance "
    ++ "criteria. Verify the original operation. Do not skip, mark complete, dispatch, unblock or take over research."))]

def laneNeed (lane answers repository : Json) (cycle : String) (maintenanceFree : Bool) : Json :=
  let key := text (get lane "key")
  let state := get lane "state"
  let presence := get lane "presence"
  let workflow := get lane "workflow"
  let run := get lane "run_id"
  let holder := get lane "holder"
  let checkout := shown (get lane "checkout")
  let place := shown (get lane "repository")
  let step := shown (get lane "step")
  let idle := presence == .str "idle"
  let value (name : String) : Json := get (get answers s!"{key}:{name}") "value"
  let evidence (name : String) : String := shown (get (get answers s!"{key}:{name}") "evidence")
  let need := Json.mkObj [("key", key), ("repository", get lane "repository"),
    ("checkout", get lane "checkout"), ("run_id", run), ("state", state), ("updated", get lane "updated"),
    ("work_unit", get lane "work_unit"), ("holder", holder), ("step", get lane "step")]
  let route (owner operation about reading : String) : Json :=
    let scope := shown (get lane "work_unit")
    let ancestor := scope.startsWith "prerequisite:"
    merge need [("kind", "wait"), ("claim", Json.mkObj [
      ("identity", if ancestor then scope else s!"prerequisite:{owner}:{scope}"),
      ("recursive", ancestor), ("owner", owner), ("operation", operation), ("subject", about),
      ("reading", reading)])]
  let blockedRoute : Json :=
    route (shown (value "owner")) (shown (value "operation"))
      (if truthy run then s!"blocked run {shown run} in {place} {checkout}"
       else s!"refused start {shown (get lane "work_unit")} in {place}")
      (evidence "owner")
  let wait (kind detail : String) : Json :=
    merge need [("kind", "wait"), ("wait", Json.mkObj [("kind", kind), ("evidence", detail)])]
  let send (pick line : String) (chat : Json) (exclude : List Json) : Json :=
    merge need [("kind", "send"), ("pick", pick),
      ("chat", if truthy chat then chat else if pick == "holder" then holder else ""),
      ("line", line), ("exclude", Json.arr exclude.toArray)]
  let resume (chat : String) : String :=
    worker checkout ["speckit-flow", "next", word run, "--holder", chat]
  let lasting := s!"{shown state} run {shown run} ({shown workflow}) in {place} {checkout}"
  let planning (operation : String) : Json := route "planning" operation lasting "captured lane state"
  let retest : Json :=
    send (if idle then "holder" else "idle")
      (resume "@CHAT@" ++ " && printf '%s\\n' " ++ quote ("The prerequisite that the block names is available: "
        ++ evidence "resolved" ++ ". Recheck the original blocked operation. Record speckit-flow unblock "
        ++ shown run ++ " only with its successful evidence.")) "" []
  let reviewSession : Json :=
    merge need [("kind", "new"), ("model", .str (shown (value "model"))),
      ("line", "Establish this independent reviewer session only. Do not begin review, run commands, edit files or act on any task. Await the exact native assignment.")]
  let recover : Json := merge need [("kind", "recover"), ("pick", "holder"), ("chat", holder)]
  let recoverAny : Json :=
    merge need [("kind", "recover"), ("pick", if idle then "holder" else "idle"),
      ("chat", if idle then holder else "")]
  let research := Collect.research.contains (text workflow)
  if workflow == .str "review" && (!truthy (get lane "author") || holder == get lane "author") then
    reconciliation need "bind a distinct reviewer and preserve the original author"
  else if workflow == .str maintenanceWorkflow then
    let open_ := state == .str "blocked" && presence != .str "busy"
    if [Json.str "unsettled", .str "retired_workflow", .str "exhausted", .str "failed"].contains state then
      route "environment"
        "The environment owner removes the cause of the stop. The next daily disk pass starts the successor."
        s!"Maintenance run {shown run} (disk-repair) in {place}, checkout {checkout}, state {shown state} at step {step}"
        "captured lane state"
    else if open_ && truthy (value "pause") then wait "owner_pause" (evidence "pause")
    else if open_ && !truthy (value "resolved") then blockedRoute
    else if open_ && truthy run && idle && maintenanceFree then recover
    else if open_ && truthy run && maintenanceFree then retest
    else wait "maintenance" s!"disk-repair {shown state} at {step} is owned by the maintenance owner"
  else if state == .str "review_running" then
    reconciliation need s!"the original review of {shown (get lane "request")} has no uniquely bound child"
  else if presence == .str "busy" then wait "active_writer" s!"holder {shown holder} is busy"
  else if state == .str "stuck" then recoverAny
  else if state == .str "blocked" then
    if truthy (value "pause") then wait "owner_pause" (evidence "pause")
    else if !truthy run then
      if truthy (value "resolved") then
        wait "allocation" s!"the refused start's prerequisite is available ({evidence "resolved"}); the allocator starts it"
      else blockedRoute
    else if !truthy (value "resolved") then
      if researchHolder lane && value "owner" == .str "assigned-researcher" then
        merge recover [("research_operation", .str (shown (value "operation")))]
      else blockedRoute
    else if research && idle then recover
    else retest
  else if state == .str "review_pending" || state == .str "review_failed" then
    let chosen := value "reviewer"
    let directory := shown (get lane "request")
    if !truthy holder then
      reconciliation need "identify and bind the author before choosing an independent reviewer"
    else if !truthy (get lane "request") then reconciliation need "the review lacks its original frozen request"
    else if chosen == .str "new" then reviewSession
    else if chosen == holder then
      reconciliation need "the independent reviewer must differ from the original producer"
    else send "chosen" (worker checkout ["speckit-flow", "start", "--workflow", "review", "--holder", "@CHAT@",
      "--request", directory, s!"review:{directory}"]) (.str (shown chosen)) [holder]
  else if [Json.str "paused", .str "review_issued", .str "stalled"].contains state then
    if state == .str "review_issued" && idle then
      send "holder" s!"{pull} && cd ~/repo/{quote checkout} && {join ["speckit-flow", "receive", word run]}" "" []
    else if idle then
      if research || state == .str "stalled" then recover else send "holder" (resume (word holder)) "" []
    else if workflow == .str "review" then
      let chosen := value "reviewer"
      if chosen == .str "new" then reviewSession
      else if !truthy (get lane "author") || chosen == get lane "author" then
        reconciliation need "the reviewer cannot supply its own independent review"
      else send "chosen" (resume "@CHAT@") (.str (shown chosen)) [get lane "author"]
    else if presence == .str "absent" then
      if truthy (value "current") then send "idle" (resume "@CHAT@") "" []
      else route "planning"
        s!"Run {shown run} is held by {shown holder}, which is no longer a chat of the project, and is not the current work of its task. The feature's planning authority reconciles the holder against the current task before any replacement. Preserve the original obligation."
        lasting (evidence "current")
    else send "idle" (resume "@CHAT@") "" []
  else if state == .str "failed" then
    send (if idle then "holder" else "idle") (worker checkout ["speckit-flow", "resume", word run]) "" []
  else if state == .str "unsettled" then
    planning s!"Proof run {shown run} ended at proposition-not-settled-failure. Its proposition does not change, and the task gets no other proof run on its present plan revision. The feature's planning authority approves a new plan revision that puts the child propositions of decomposition.json ahead of the task, and preserves the original obligation. Attempts: {checkout}/.specify/workflows/runs/{shown run}/attempts.md; decomposition, when the run reduced P: {checkout}/.specify/workflows/runs/{shown run}/decomposition.json."
  else if state == .str "retired_workflow" || state == .str "exhausted" then
    if get repository "allocation" == .str "ready" && !truthy (get repository "started") then
      wait "repository_start" "allocations.json is ready; the repository start supersedes the task"
    else planning s!"Run {shown run} ({shown workflow}) is {shown state} and allocations.json of cycle {cycle} is {shown (get repository "allocation")}: {shown (get repository "reason")}. The feature's planning authority reconciles this exact task, preserving its full acceptance criteria. Nothing starts for this task until that plan revision exists or its allocation is ready."
  else if state == .str "running" then recoverAny
  else reconciliation need s!"unrecognized lane state {shown state} of {key}"

def repositoryNeed (name : String) (repository answers : Json) (run : System.FilePath) (order : Nat) :
    Option Json :=
  let head := get repository "head"
  let unit := ":".intercalate ((["feature", "task", "artifact"].filter fun field =>
    truthy (get head field)).map fun field => shown (get head field))
  let allocation := get repository "allocation"
  let need := Json.mkObj [("key", s!"repository:{name}"),
    ("work_unit", if !unit.isEmpty then .str unit else either (get repository "issue") (.str name)),
    ("holder", .null), ("repository", name), ("checkout", "."), ("run_id", .null),
    ("state", .str (shown allocation)), ("order", order)]
  let cycle := run.fileName.getD ""
  let value (field : String) : Json := get (get answers s!"{name}:{field}") "value"
  if truthy (get repository "repair") then
    some (reconciliation need s!"{shown (get repository "repair")} owner for {shown (get repository "issue")}: {shown (get repository "reason")}")
  else if allocation == .str "tree_error" then
    some (merge need [("kind", "work"), ("work", .str s!"Repair the issue tree of {name} on this host. Read the diagnostic with `itree next {name} --json`, follow `itree help maintenance` and `itree triage {name}` with its ledger comment, check each intended parent live, and verify parent and milestone after each change. Preserve every open obligation and its acceptance conditions. Never close a task to restore reachability. Send nothing to a chat. Record a fresh successful `itree next {name} --json` and a doctor result with no errors as evidence.")])
  else if !truthy (get repository "chats")
      && (truthy (get repository "issue") || allocation == .str "no_index") then
    some (reconciliation need "no registered holder in the project; restore provider binding")
  else if allocation == .str "no_index" then
    some (merge need [("kind", "send"), ("pick", "idle"),
      ("line", .str s!"{pull} && cd ~/repo && speckit-flow lanes"), ("exclude", Json.arr #[])])
  else if allocation == .str "ready" && !truthy (get repository "started") then
    some (merge need [("kind", "start"), ("pick", "idle"), ("capacity", true),
      ("command", .str (s!"line=\"$(speckit-flow allocate --lanes {quote (run / "openmath-lanes.json").toString} {quote name} --holder @CHAT@)\""
        ++ s!" && openmath-status say --if-idle --json {quote (project name)}/@CHAT@ \"$line\"")),
      ("exclude", Json.arr #[])])
  else if !has answers s!"{name}:remediation" then none
  else
    let assignment := s!"{issueSlug (shown (get repository "issue"))}:not-ready-allocation-remediation"
    let intake := s!"Allocation refusal from {cycle}: {shown (get repository "reason")}. Record this refusal and the ordinary allocation stage as intake evidence; the next ordinary cycle re-evaluates after repair."
    let start (identity : String) : String :=
      let command := join ["speckit-flow", "start", "--workflow", "owner-sdd", "--commission-first",
        "--holder", "@CHAT@", identity]
      s!"{pull} && cd ~/repo && {command} && printf '%s\\n' {quote intake}"
    if value "remediation" == .str "diagnosis-completed" then
      some (reconciliation need s!"diagnosis-only remediation; retained owner {shown (value "remediation-owner")}; refusal: {intake}")
    else
      let line := if value "remediation" == .str "repair-verified" then
          let prior := shown (value "remediation-run")
          start s!"{assignment}:{prior}" ++ " " ++ quote s!"Retained completion evidence: .specify/workflows/runs/{prior}/delivery.json. The original cycle and reason remain the original allocation record."
        else start assignment
      some (merge need [("kind", "send"), ("pick", "idle"), ("line", .str line), ("capacity", true),
        ("exclude", Json.arr #[])])

def bound (row : Json) : Bool :=
  named (get row "ref") && get (get row "ref") "session" == get row "chat"

def sessionName (chat : String) : Bool :=
  !chat.isEmpty && chat.all fun c => c.isAlphanum || c == '_' || c == '.' || c == '-'

def settle (observed : Json) (expected : List (String × String)) (used : List String) (need : Json) :
    Json × Bool :=
  let key := text (get need "key")
  let name := text (get need "repository")
  let kind := get need "kind"
  let repository := get (get observed "repositories") name
  let chats := rows (get repository "chats")
  let busy := truthy (get repository "busy") || chats.any fun chat => get chat "state" != .str "idle"
  let queued := chats.any (fun chat => truthy (get chat "queued")) && !truthy (get need "reconciliation")
  let limited := truthy (get observed "limited") && kind != .str "work"
  let head := (expected.lookup name).getD ""
  let prior := used.contains name
  if kind == .str "wait" then
    (waiting need (shown (get (get need "wait") "kind")) (shown (get (get need "wait") "evidence")), false)
  else if !Recovery.authorized head key busy queued limited prior then
    if key != head || prior then
      (waiting need "order" s!"only {if head.isEmpty then "the unresolved assignment" else head} may act", false)
    else if busy || queued then (waiting need "active_writer" "the repository has busy or queued work", false)
    else (waiting need "quota" "a provider usage meter is at 100 percent", false)
  else if kind == .str "work" then (need, true)
  else if ![Json.str "new", .str "send", .str "start", .str "recover"].contains kind then
    (waiting need "order" s!"unknown operation {shown kind}", true)
  else if kind == .str "new" then
    let command := join (["openmath-status", "new", name, "--json"]
      ++ (if truthy (get need "model") then ["--model", shown (get need "model")] else [])
      ++ ["--text", shown (get need "line")])
    if chats.isEmpty || !chats.all bound then
      (reconciliation (Json.mkObj (subject need))
        "establish the exact provider team and project before session creation", true)
    else if (command.splitOn "@CHAT@").length > 1 then (waiting need "no_chat" "unbound holder", true)
    else (merge need [("command", .str command), ("ref", get (chats.headD .null) "ref"),
      ("sessions", Json.arr (chats.map (get · "chat")).toArray)], true)
  else
    let candidates := chats.filter fun row =>
      !(rows (get need "exclude")).contains (get row "chat") && bound row
        && (get need "pick" == .str "idle" || get row "chat" == get need "chat")
        && sessionName (text (get row "chat"))
    let listed (row : Json) : Bool :=
      (rows (get observed "agents")).contains (.str s!"{project name}/{text (get row "chat")}")
    match (candidates.find? listed).orElse fun _ => candidates.head? with
    | none => (reconciliation (Json.mkObj (subject need))
        "restore the authorized holder and exact provider reference", true)
    | some row =>
      let chat := text (get row "chat")
      let decision := merge need [("chat", .str chat), ("ref", get row "ref")]
      if kind == .str "start" then
        (merge decision [("command", .str ((shown (get need "command")).replace "@CHAT@" chat))], true)
      else if kind == .str "send" then
        (merge decision [("command", .str (join ["openmath-status", "say", "--if-idle", "--json",
          s!"{project name}/{chat}", (shown (get need "line")).replace "@CHAT@" chat]))], true)
      else (decision, true)

def assign (needs : List Json) (observed : Json) (expected : List (String × String)) :
    List (String × Json) :=
  (needs.foldl (fun (state : List (String × Json) × List String) need =>
    let (decision, acted) := settle observed expected state.2 need
    (upsert state.1 (text (get need "key")) decision,
      if acted then state.2 ++ [text (get need "repository")] else state.2)) ([], [])).1

def admissible (observed answers : Json) : List Json :=
  (rows (get (get observed "maintenance") "candidates")).filter fun candidate =>
    !((rows (get observed "lanes")).any fun lane => truthy (get candidate "supersedes")
      && get lane "run_id" == get candidate "supersedes"
      && truthy (get (get answers s!"{shown (get lane "key")}:pause") "value"))

def maintenanceNeed (observed answers : Json) : Option Json :=
  let facts := get observed "maintenance"
  let chosen : Option (String × String) :=
    if truthy (get facts "resume") then
      ((rows (get observed "lanes")).reverse.find? fun lane => get lane "key" == get facts "resume").map
        fun lane => (s!"{project (shown (get lane "repository"))}/{shown (get lane "holder")}",
          worker (shown (get lane "checkout"))
            ["speckit-flow", "next", word (get lane "run_id"), "--holder", word (get lane "holder")])
    else
      let wanted := if has answers "maintenance:pass" then get (get answers "maintenance:pass") "value"
        else get ((admissible observed answers).headD .null) "target"
      ((admissible observed answers).find? fun candidate => get candidate "target" == wanted).map
        fun candidate => (shown (get candidate "target"), shown (get candidate "line"))
  match chosen with
  | none => none
  | some (target, line) =>
    match ((entries (get observed "repositories")).map Prod.fst).filter fun name =>
        project name == (target.splitOn "/").headD "" with
    | [name] => some (Json.mkObj [("key", "maintenance"), ("repository", name), ("checkout", ""),
        ("run_id", get facts "resume"), ("state", "maintenance"), ("kind", "send"), ("pick", "holder"),
        ("chat", .str ("/".intercalate ((target.splitOn "/").drop 1))), ("line", line)])
    | _ => none

def producer (need : Json) (lanes : List Json) (repository answers attempts : Json) (cycle : String) :
    Json :=
  let claim := get need "claim"
  let name := shown (get need "repository")
  let identity := shown (get claim "identity")
  let key := s!"{name}:{identity}"
  let consumer := (lanes.find? fun lane => get lane "key" == get need "key").getD .null
  let holder := get consumer "holder"
  let helpers := lanes.filter fun lane => get lane "work_unit" == get claim "identity"
  let operation := s!"{shown (get claim "subject")}. Operation: {shown (get claim "operation")}. Evidence: {shown (get claim "reading")}."
  let repair := Json.mkObj [("key", key), ("repository", name), ("checkout", get need "checkout"),
    ("state", "prerequisite"), ("work_unit", identity), ("holder", holder)]
  if truthy holder && get consumer "presence" != .str "idle" then
    reconciliation repair (operation ++ " Restore the original holder or fence its assignment first.")
  else if truthy (get claim "recursive") || helpers.length > 1 then
    reconciliation repair (operation ++ " Reconcile the existing producer. Do not open another investigation.")
  else match helpers with
    | helper :: _ =>
      if get helper "workflow" != .str "systemic-investigation"
          || get helper "checkout" != get need "checkout" || !truthy (get helper "run_id") then
        reconciliation repair (operation ++ " Existing producer has no matching native binding.")
      else if truthy holder && get helper "holder" != holder then
        reconciliation repair (operation ++ " Reconcile different producer and consumer holders and fence the previous assignment before any handoff.")
      else
        let action := laneNeed helper answers repository cycle false
        let nested := get action "claim"
        if truthy nested then
          reconciliation repair (operation ++ s!" Existing producer {shown (get helper "key")} requires {shown (get nested "owner")}: {shown (get nested "operation")} ({shown (get nested "reading")}). Resolve the existing prerequisite without opening another investigation.")
        else action
    | [] =>
      let earlier := rows (get attempts key)
      let charge := s!"Assignment {identity}, attempt {earlier.length + 1}. Owner: {(owners.lookup (shown (get claim "owner"))).getD ""}. Restore only this prerequisite of the original operation in the authorized environment. Verify it at the original consumer. No later task, new investigation, unblocking or research."
        ++ match earlier.getLast? with
          | some last => s!" Delivery in cycle {shown (get last "cycle")} to {shown (get last "chat")} left no open run. Check its actual return and repair the failed mechanism."
          | none => ""
      merge repair [("run_id", .null), ("kind", "send"),
        ("pick", if truthy holder then "holder" else "idle"), ("chat", if truthy holder then holder else ""),
        ("attempt", toJson (earlier.length + 1)),
        ("line", .str (worker (shown (get need "checkout")) ["speckit-flow", "start", "--workflow",
          "systemic-investigation", "--holder", "@CHAT@", identity]
          ++ " && " ++ join ["printf", "%s\\n", operation, charge]))]

structure Ordering where
  needs : List (String × Json) := []
  expected : List (String × String) := []
  dependencies : List (String × String) := []

def place (order : Ordering) (need : Json) : Ordering :=
  { order with needs := upsert order.needs (text (get need "key")) need }

/-- No issue is allocated. A task that waits for one kind of agent is a stated wait with the allocator's reason. -/
def unassigned (repository base : Json) (lanes : List Json) : Option Json :=
  if truthy (get repository "agent") then
    some (waiting base "agent" (text (get repository "reason")))
  else if lanes.any fun lane => get lane "workflow" != .str maintenanceWorkflow then
    some (reconciliation base "open native obligations remain without an ordered issue")
  else none

def orderRepository (observed answers attempts : Json) (run : System.FilePath) (maintained chosen : Bool)
    (order : Ordering) (name : String) (repository : Json) : Ordering :=
  let cycle := run.fileName.getD ""
  let lanes := (rows (get observed "lanes")).filter fun lane => get lane "repository" == .str name
  let admission := admitted repository lanes
  let primary := match admission with
    | .ok lane => lane
    | .error _ => .null
  let unit := if truthy primary then shown (get primary "key")
    else shown (either (get repository "head") (get repository "reason"))
  let order := lanes.foldl (fun order lane =>
    place order (waiting lane "order" s!"await the original ordered obligation {unit}")) order
  let base := Json.mkObj [("key", s!"repository:{name}"), ("repository", name), ("checkout", "."),
    ("state", .str (shown (get repository "allocation")))]
  if truthy (get repository "busy") then
    place order (waiting (if truthy primary then primary else base) "active_writer" "the repository has busy work")
  else
    let pending := get (get observed "pending_receipts") name
    let queues := (rows (get repository "chats")).filter fun chat => truthy (get chat "queued")
    let stranded := "{" ++ ", ".intercalate (queues.map fun chat =>
      s!"{repr (get chat "chat")}: {repr (get chat "queued")}") ++ "}"
    let operation : Option Json :=
      if !queues.isEmpty || truthy pending then
        some (reconciliation (merge base [("reconciliation", "provider"), ("pending", pending),
            ("work_unit", get primary "work_unit"), ("holder", get primary "holder")])
          (s!"Resolve the provider record for pending receipt {repr pending} or stranded queue {stranded}. "
            ++ "Inspect the exact project, session, message, native assignment and delivery log. "
            ++ "Do not withdraw, replay or replace queued work. Restore the holder binding or document the "
            ++ "external obstacle. A pending ticket requires provider_result containing cycle, key, repository, "
            ++ "command_sha256, exact chat reference, message_id and outcome delivered. "
            ++ "The provider log must show a matching user record and delivered record for that exact ID. "
            ++ "Use obstacle whenever the provider cannot establish that result."))
      else match admission with
        | .error reason => some (reconciliation base reason)
        | .ok _ =>
          if truthy primary then some (laneNeed primary answers repository cycle true)
          else match repositoryNeed name repository answers run order.needs.length with
            | some need => some need
            | none =>
              let repairs := lanes.filter fun lane => get lane "workflow" == .str maintenanceWorkflow
              if get repository "allocation" != .str "not_ready" || truthy (get repository "issue") then
                some (reconciliation base "the ordered assignment has no executable allocation")
              else match repairs with
                | [repair] =>
                  if !chosen && [Json.str "unsettled", .str "retired_workflow", .str "exhausted", .str "blocked",
                      .str "failed"].contains (get repair "state") then
                    some (laneNeed repair answers repository cycle !maintained)
                  else unassigned repository base lanes
                | _ => unassigned repository base lanes
    match operation with
    | none => order
    | some found =>
      let (order, operation) := if has found "claim" then
          let action := producer found lanes repository answers attempts cycle
          ({ place order (waiting found "prerequisite" (shown (get action "key"))) with
              dependencies := upsertText order.dependencies (text (get found "key")) (text (get action "key")) },
            action)
        else (order, found)
      let prior := get (get observed "recurring") (text (get operation "key"))
      let operation := if truthy prior && !truthy pending && queues.isEmpty
          && (get operation "kind" == .str "recover" || get operation "kind" == .str "work")
          && (entries prior).all (fun (field, value) => value == get operation field) then
          reconciliation (Json.mkObj (subject operation))
            ("Repeated failure at this same occurrence. Have the engineering owner repair the failing mechanism, then check the original operation. "
              ++ text (get operation "work"))
        else operation
      { place order operation with
          expected := upsertText order.expected name (text (get operation "key")) }
where
  upsertText (pairs : List (String × String)) (key value : String) : List (String × String) :=
    if pairs.any (·.1 == key) then pairs.map fun pair => if pair.1 == key then (key, value) else pair
    else pairs ++ [(key, value)]

def graphOwner : String := "dzackgarza/ai"

def monitorNeed (stopped : List Json) : Json :=
  let listed := "; ".intercalate (stopped.map fun hold =>
    s!"{shown (get hold "property")}: {shown (get hold "project")} run {shown (get hold "run")} ({shown (get hold "workflow")}, {shown (get hold "unit")}, {shown (get hold "state")} at {shown (get hold "step")})")
  Json.mkObj [("key", Cycle.supervision), ("repository", graphOwner), ("checkout", "."),
    ("state", "monitor_violation"), ("kind", "work"), ("work", .str (
      s!"The runtime monitor found violations of the workflow properties: {listed}. "
      ++ "For each run, start or resume the workflow-design run design:specs/FEATURE:RUN in " ++ graphOwner
      ++ ", with RUN the run named here. It reproduces the violation as a counterexample of the workflow graph and repairs the graph. "
      ++ "For each hold, start or resume the systemic-investigation run prerequisite:OWNER:UNIT in the project of the hold, "
      ++ "with OWNER the owner of the obstacle and UNIT the work unit named here. If UNIT is itself a prerequisite, use the successor of its run. "
      ++ "Preserve each original task and its acceptance. Give the absolute path of the state.json of each run as evidence. "
      ++ "A status note is not a result."))]

def supervised (stopped : List Json) (decisions : List (String × Json)) : List (String × Json) :=
  if stopped.isEmpty then decisions
  else decisions.filter (·.1 != Cycle.supervision) ++ [(Cycle.supervision, monitorNeed stopped)]

theorem violation_routed {stopped : List Json} (decisions : List (String × Json)) (found : stopped ≠ []) :
    (Cycle.supervision, monitorNeed stopped) ∈ supervised stopped decisions := by
  simp [supervised, found]

theorem supervision_keeps (stopped : List Json) {decisions : List (String × Json)} {pair : String × Json}
    (member : pair ∈ decisions) (other : pair.1 ≠ Cycle.supervision) : pair ∈ supervised stopped decisions := by
  unfold supervised
  split
  · exact member
  · simp [member, other]

def orderedDecisions (observed answers attempts : Json) (run : System.FilePath) : List (String × Json) :=
  let maintenance := maintenanceNeed observed answers
  let order := (entries (get observed "repositories")).foldl (fun order (name, repository) =>
    let chosen := maintenance.any fun need => get need "repository" == Json.str name
    orderRepository observed answers attempts run maintenance.isSome chosen order name repository) {}
  let order := match maintenance with
    | none => order
    | some need =>
      let name := text (get need "repository")
      { place order need with
          expected := if order.expected.any (·.1 == name) then order.expected
            else order.expected ++ [(name, "maintenance")] }
  let assigned := assign (order.needs.map Prod.snd) observed order.expected
  let decisions := supervised ((rows (get observed "monitor")).filter (!Cycle.reserved assigned ·)) assigned
  order.dependencies.foldl (fun decisions (consumer, key) =>
    let action := (decisions.lookup key).getD .null
    let detail := if truthy (get (get action "wait") "evidence") then shown (get (get action "wait") "evidence")
      else "requires its own confirmed result"
    decisions.map fun (name, decision) =>
      if name == consumer then
        (name, decision.setObjVal! "wait" ((get decision "wait").setObjVal! "evidence"
          (.str s!"producer {key}: {shown (get action "kind")}, {detail}")))
      else (name, decision)) decisions

def projection (record : Json) : Supervision.Projection := fun field =>
  match record.getObjVal? field.key with
  | .ok .null => some none
  | .ok (.str value) => some (some value)
  | _ => none

def absent (record : Json) (field : String) : Json := if has record field then get record field else ""

def effectEnabled (need observed : Json) (fleet : List Json) (native : Json) (limited : Bool)
    (expected : String) : Bool :=
  let name := get need "repository"
  let chats := fleet.filter fun row => get (get row "repository") "repository" == name
  let busy := chats.any fun row => truthy (get row "active_swarms")
    || (truthy (get row "live") && get row "state" != .str "Idle")
  let queued := chats.any fun row => truthy (get row "queue")
  let sessions := chats.map fun row => get (get row "ref") "session"
  let ref := get need "ref"
  let repository := get (get observed "repositories") (text name)
  let original := (rows (get observed "lanes")).filter fun lane => get lane "repository" == name
  let latest := (entries native).flatMap fun (checkout, items) =>
    (rows items).map fun row => (checkout, row)
  let held := if get need "kind" == .str "new" then
      sessions.all (rows (get need "sessions")).contains && (rows (get need "sessions")).all sessions.contains
    else truthy ref && get ref "session" == get need "chat" && (chats.filter fun row => get row "ref" == ref).length == 1
  let admittedNow := match admitted repository original with
    | .ok _ => native != .null || get repository "allocation" == .str "no_index"
    | .error _ => false
  let unchanged := native == .null || (latest.length == original.length && original.all fun lane =>
    match latest.filter fun (checkout, row) => get row "run_id" == get lane "run_id"
        && Json.str checkout == get lane "checkout" && get row "work_unit" == get lane "work_unit" with
    | [(checkout, row)] =>
      (!(truthy (get lane "run_id") && (get lane "key" == get need "key"
          || (rows (get (get repository "head") "run_ids")).contains (get lane "run_id")))
        || Supervision.matchesEpoch (projection lane) (projection (merge row
          [("repository", name), ("checkout", .str checkout), ("holder", get row "holder")])))
      && get row "state" == get lane "state" && get row "updated" == get lane "updated"
      && absent row "block" == absent lane "block" && get row "workflow" == get lane "workflow"
    | _ => false)
  held && admittedNow && unchanged
    && Recovery.authorized expected (text (get need "key")) busy queued limited false

def attempts (run : System.FilePath) : IO Json := do
  let mut found : List (String × List Json) := []
  for directory in ← history run "plan.json" do
    let decisions ← try pure (get (← load (directory / "plan.json")) "decisions") catch _ => pure .null
    for (key, decision) in entries decisions do
      if truthy (get decision "attempt") && (← readReceipt directory key decision) != .null then
        let row := Json.mkObj [("cycle", directory.fileName.getD ""), ("chat", get decision "chat")]
        found := if found.any (·.1 == key) then
            found.map fun pair => if pair.1 == key then (key, row :: pair.2) else pair
          else found ++ [(key, [row])]
  return Json.mkObj (found.map fun (key, items) => (key, Json.arr items.toArray))

def answered (run : System.FilePath) : IO Json := do
  if ← (run / "answers.json").pathExists then load (run / "answers.json") else pure empty

def confirm (run : System.FilePath) (key : String) : IO Json := do
  let observed ← load (run / "facts.json")
  let plan ← load (run / "plan.json")
  let reproduced := orderedDecisions observed (← answered run) (← attempts run) run
  let some decision := reproduced.lookup key | throw (IO.userError s!"'{key}'")
  let name := get decision "repository"
  unless [Json.str "recover", .str "start", .str "send", .str "new"].contains (get decision "kind")
      && has (get plan "decisions") key && decision == get (get plan "decisions") key
      && ((Cycle.acting (entries (get plan "decisions"))).filter fun (_, other) =>
        get other "repository" == name).length == 1 do
    throw (IO.userError "the decision is no longer the unique ordered operation")
  let home := (← IO.getEnv "HOME").getD ""
  let check ← IO.Process.output { cmd := "timeout", args := #["120", s!"{home}/ai/scripts/speckit-flow",
    "allocate", "--check", "--lanes", (run / "openmath-lanes.json").toString, text name] }
  if check.exitCode != 0 then
    throw (IO.userError s!"speckit-flow allocate --check exited {check.exitCode}")
  let native ← if truthy (get (get (get observed "repositories") (text name)) "indexed") then
      IO.FS.withTempDir fun directory => do
        discard <| timed 60 #["files", "get", text name, ".specify/workflows/lanes.json", "--output",
          (directory / "lanes.json").toString]
        load (directory / "lanes.json")
    else pure .null
  let meter := rows (get (← IO.ofExcept (Json.parse (← timed 60 #["meter"]))) "rows")
  let fleet := rows (← IO.ofExcept (Json.parse (← timed 60 #["status", "--json"])))
  unless effectEnabled decision observed fleet native
      (meter.isEmpty || meter.any fun row => full (get row "pct_used")) key do
    throw (IO.userError "the assignment, usage meter or holder changed before delivery")
  return decision

def decide (run : System.FilePath) : IO Unit := do
  let observed ← load (run / "facts.json")
  let decided := orderedDecisions observed (← answered run) (← attempts run) run
  let target (need : Json) : String := s!"{project (shown (get need "repository"))}/{shown (get need "chat")}"
  let acts (need : Json) (kinds : List String) : Bool := kinds.any fun kind => get need "kind" == .str kind
  match decided.lookup "maintenance" with
  | some maintenance =>
    if get maintenance "kind" == .str "send" then
      IO.FS.writeFile (run / "maintenance.json") (Json.mkObj [("chat", target maintenance)]).compress
  | none => pure ()
  let commands := decided.filter fun (_, need) =>
    acts need ["send", "recover", "start", "new"] && truthy (get need "command")
  let work := decided.filter fun (_, need) => acts need ["work"]
  let recover := (decided.filter fun (_, need) => acts need ["recover"]).map Prod.fst
  let used := ((decided.filter fun (_, need) =>
    truthy (get need "chat") && acts need ["send", "recover", "start"]).map fun (_, need) => target need)
    |>.eraseDups.mergeSort fun a b => Decidable.decide (a ≤ b)
  IO.FS.writeFile (run / "plan.json") (Json.mkObj [
    ("decisions", Json.mkObj decided),
    ("commands", Json.arr (commands.map fun (key, need) =>
      Json.mkObj [("id", key), ("command", get need "command")]).toArray),
    ("work", Json.arr (work.map fun (key, need) => Json.mkObj [("id", key), ("work", get need "work")]).toArray),
    ("recover", strings recover), ("used", strings used)]).pretty
  let program := (← IO.appPath).toString
  let mut script := ["set -u", s!"cd {quote (← IO.currentDir).toString}",
    s!"mkdir -p {quote (run / "receipts").toString}"]
  for (key, need) in commands do
    let receipt := quote (receiptFile run key)
    let guard := join [program, "orchestrator", "check-effect", run.toString, key]
    let command := if get need "kind" == .str "start" then
        (shown (get need "command")).replace " && openmath-status say"
          s!" && printf '%s' \"$line\" > {receipt}.payload && openmath-status say"
      else shown (get need "command")
    script := script ++ [s!"if [ ! -e {receipt}.exit ] && mkdir {receipt}.claim 2>/dev/null; then "
      ++ s!"printf \"125\\n\" > {receipt}.exit; "
      ++ s!"( {guard} && {command} ) > {receipt}.out 2> {receipt}.err; "
      ++ "printf \"%s\\n\" \"$?\" > " ++ s!"{receipt}.exit; fi"]
  IO.FS.writeFile (run / "actions.sh") ("\n".intercalate script ++ "\n")
  let listing := if commands.isEmpty then "- none" else "\n".intercalate (commands.map fun (key, need) =>
    s!"- `{key}`: `{shown (get need "command")}`")
  let tasks := if work.isEmpty then "- none" else "\n".intercalate (work.map fun (key, need) =>
    s!"- `{key}`: {shown (get need "work")}")
  let flag (value : Bool) : String := if value then "yes" else "no"
  IO.println (Json.mkObj [("commands", commands.length), ("work", work.length), ("recover", recover.length),
    ("acts", flag (!commands.isEmpty || !work.isEmpty)), ("has_commands", flag !commands.isEmpty),
    ("has_work", flag !work.isEmpty), ("decisions", decided.length), ("listing", listing),
    ("tasks", tasks)]).compress

def main : List String → IO UInt32
  | ["decide", run] => guarded (decide run)
  | ["attempts", run] => guarded do IO.println (← attempts run).compress
  | ["confirm-effect", run, key] => guarded do IO.println (← confirm run key).compress
  | ["check-effect", run, key] => do
    try
      discard <| confirm run key
      return 0
    catch error =>
      IO.eprintln error
      return 75
  | arguments => Collect.main arguments

end OpenMath.Decide
