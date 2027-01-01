import Orchestrator
import Wire
import Monitor

open Lean

namespace OpenMath.Collect

open Wire Orchestrator

def str : Json → String
  | .str value => value
  | .null => "None"
  | .bool true => "True"
  | .bool false => "False"
  | value => value.compress

def either (value fallback : Json) : Json := if truthy value then value else fallback

def has (value : Json) (key : String) : Bool := (value.getObjVal? key).toOption.isSome

def empty : Json := Json.mkObj []

def strings (items : List String) : Json := Json.arr (items.map Json.str).toArray

def maintenanceWorkflow : String := "disk-repair"

def routes : List String :=
  ["environment", "planning", "installation", "source-authority", "review-consumer", "upstream"]

def research : List String := ["research-plan", "research-task"]

def gates : List (String × String) :=
  [("research-plan", "formalize-statement"), ("research-task", "solve-mathematical-task"),
   ("research-task", "execute-task"), ("statement-construction", "construct")]

def laneKey (lane : Json) : String :=
  if truthy (get lane "run_id") then str (get lane "run_id") else "refused:" ++ str (get lane "work_unit")

def issueSlug (url : String) : String :=
  let parts := (String.ofList (url.toList.reverse.dropWhile (· == '/')).reverse).splitOn "/" |>.reverse
  s!"{parts.getD 3 ""}/{parts.getD 2 ""}#{parts.getD 0 ""}"

def full : Json → Bool
  | .num value => decide (100 * (10 ^ value.exponent : Nat) ≤ value.mantissa)
  | _ => false

def chatRow (chat : Json) : Json :=
  Json.mkObj [("chat", get chat "chat"), ("state", get chat "state"), ("queued", get chat "queued"),
    ("ref", get chat "ref")]

def repositoryFacts (record allocation : Json) : Json :=
  Json.mkObj [
    ("allocation", get allocation "state"), ("issue", get allocation "issue"),
    ("reason", if has allocation "reason" then get allocation "reason" else ""),
    ("head", either (get allocation "head") empty), ("action", either (get allocation "action") empty),
    ("repair", get allocation "repair"), ("agent", get allocation "agent"), ("refused", get allocation "refused"),
    ("held", truthy (get allocation "held_by")), ("started", has allocation "started"),
    ("indexed", get record "lanes" != .null),
    ("chats", Json.arr ((rows (get record "chats")).map chatRow).toArray),
    ("busy", (rows (get record "chats")).any fun chat => get chat "state" == .str "busy")]

def laneFacts (repository checkout : String) (record head entry : Json) : Json :=
  let holder := get entry "holder"
  let chat := if truthy holder then
      (rows (get record "chats")).reverse.find? fun chat => get chat "chat" == holder
    else none
  let recorded := match get entry "run_id" with
    | .str id => get (get head "parents") id
    | _ => .null
  Json.mkObj [
    ("key", ""), ("repository", repository), ("checkout", checkout), ("run_id", get entry "run_id"),
    ("workflow", get entry "workflow"), ("state", get entry "state"), ("step", get entry "step"),
    ("work_unit", get entry "work_unit"), ("feature", get entry "feature"),
    ("tasks", either (get entry "tasks") ""),
    ("parent_run_id", either (get entry "parent_run_id") recorded),
    ("holder", holder),
    ("presence", if !truthy holder then "none" else match chat with
      | none => "absent"
      | some found => get found "state"),
    ("queued", match chat with
      | none => Json.arr #[]
      | some found => get found "queued"),
    ("request", get entry "request"),
    ("block", if has entry "block" then get entry "block" else ""),
    ("updated", get entry "updated")]

def keyed (lanes : List Json) : List (Json × Option String) :=
  let keys := lanes.map laneKey
  (lanes.zip keys).zipIdx.map fun ((lane, key), index) =>
    if keys.count key > 1 then (lane.setObjVal! "key" (.str s!"ambiguous:{index}:{key}"), some key)
    else (lane.setObjVal! "key" (.str key), none)

def observe (fleet allocations meter agents : Json) : Json :=
  let limited := (rows (get meter "rows")).isEmpty
    || (rows (get meter "rows")).any fun row => full (get row "pct_used")
  let lanes := keyed ((entries fleet).flatMap fun (name, record) =>
    (entries (get record "lanes")).flatMap fun (checkout, items) =>
      (rows items).map (laneFacts name checkout record
        (either (get (get allocations name) "head") empty)))
  let repositories := (entries fleet).map fun (name, record) =>
    let facts := repositoryFacts record (get allocations name)
    match lanes.reverse.find? fun (lane, repeated) =>
        repeated.isSome && get lane "repository" == .str name with
    | some (_, some key) => (name, facts.setObjVal! "conflict" (.str s!"duplicate lane identity {key}"))
    | _ => (name, facts)
  Json.mkObj [
    ("capacity", if limited then "full" else "free"), ("limited", limited),
    ("agents", Json.arr ((rows agents).map (get · "chat")).toArray),
    ("lanes", Json.arr (lanes.map Prod.fst).toArray), ("repositories", Json.mkObj repositories)]

def word (c : Char) : Bool := c.isAlphanum || c == '_'

def serial (c : Char) : Bool := c.isLower || c.isDigit

def jobAt : List Char → Bool
  | 'j' :: 'o' :: 'b' :: ' ' :: 'j' :: rest =>
    !(rest.takeWhile serial).isEmpty && !((rest.dropWhile serial).head?.any word)
  | _ => false

def jobNamed (previous : Option Char) : List Char → Bool
  | [] => false
  | c :: rest => (!(previous.any word) && jobAt (c :: rest)) || jobNamed (some c) rest

def researchHolder (lane : Json) : Bool :=
  get lane "state" == .str "blocked" && get lane "presence" == .str "idle"
    && truthy (get lane "run_id") && truthy (get lane "holder")
    && !jobNamed none (text (get lane "block")).toList
    && gates.contains (text (get lane "workflow"), text (get lane "step"))

def question (id subject kind ask : String) (options : List String := [])
    (clause : Option (String × Json) := none) : Json :=
  Json.mkObj ([("id", Json.str id), ("subject", .str subject), ("type", .str kind), ("ask", .str ask)]
    ++ (if options.isEmpty then [] else [("options", strings options)])
    ++ match clause with
      | some (asked, value) => [("when", Json.mkObj [("question", .str asked), ("value", value)])]
      | none => [])

def reviewer (lane repository : Json) (key subject : String) : List Json :=
  let author := if get lane "workflow" == .str "review" then get lane "author" else get lane "holder"
  let idle := ((rows (get repository "chats")).filter fun chat =>
    get chat "state" == .str "idle" && truthy author && get chat "chat" != author).map
      fun chat => text (get chat "chat")
  [question s!"{key}:reviewer" subject "enum"
     "Which listed idle chat of the project uses the reviewer model that the repository's standing rules name? Answer new when none does."
     (idle ++ ["new"]),
   question s!"{key}:model" subject "text"
     "Give the reviewer model that the repository's standing rules name." []
     (some (s!"{key}:reviewer", "new"))]

def laneQuestions (lane repository : Json) : List Json :=
  let key := text (get lane "key")
  let state := get lane "state"
  let presence := get lane "presence"
  let workflow := get lane "workflow"
  let subject := s!"{str (get lane "repository")} {str (get lane "checkout")} {key} ({str workflow}, {str state}, step {str (get lane "step")})"
  if presence == .str "busy" || state == .str "review_running" then []
  else if workflow == .str maintenanceWorkflow && state != .str "blocked" then []
  else if state == .str "blocked" then
    [question s!"{key}:pause" subject "bool"
       "Does the block record the owner's instruction to pause this run?",
     question s!"{key}:resolved" subject "bool"
       "Is the prerequisite that the block names available now?" []
       (some (s!"{key}:pause", false)),
     question s!"{key}:owner" subject "enum"
       (if researchHolder lane then
         "Who must act? Choose assigned-researcher only if the missing result is the holder's own assigned work. Cite the assignment and the source showing an in-scope operation can proceed now. Missing authority, another owner's construction, publication, review, tool or job requires its actual owner."
        else "Who must act to make the prerequisite available?")
       (routes ++ if researchHolder lane then ["assigned-researcher"] else [])
       (some (s!"{key}:resolved", false)),
     question s!"{key}:operation" subject "text"
       "Name the exact operation that makes the prerequisite available." []
       (some (s!"{key}:resolved", false))]
  else if state == .str "review_pending" || state == .str "review_failed" then
    reviewer lane repository key subject
  else if [Json.str "paused", .str "review_issued", .str "stalled"].contains state
      && presence != .str "idle" then
    if workflow == .str "review" then reviewer lane repository key subject
    else if presence == .str "absent" then
      [question s!"{key}:current" subject "bool"
         "Is this run still the current work of its task, not superseded, retired or abandoned by its owning issue or plan.json?"]
    else []
  else []

theorem busy_unasked {lane repository : Json}
    (busy : (get lane "presence" == .str "busy") = true) :
    laneQuestions lane repository = [] := by
  simp [laneQuestions, busy]

def upsert (pairs : List (String × Json)) (key : String) (value : Json) : List (String × Json) :=
  if pairs.any (·.1 == key) then pairs.map fun pair => if pair.1 == key then (key, value) else pair
  else pairs ++ [(key, value)]

def mismatched (head lane : Json) : Bool :=
  (truthy (get lane "feature") && get lane "feature" != get head "feature")
    || (truthy (get lane "tasks") && get lane "tasks" != get head "task")
    || !truthy (get lane "work_unit")

def follow (children : List (String × Json)) (head : Json) : Nat → Json → Nat → Except String (Json × Nat)
  | 0, current, count =>
    if mismatched head current then .error "the native assignment differs from the ordered task"
    else .ok (current, count)
  | fuel + 1, current, count =>
    if mismatched head current then .error "the native assignment differs from the ordered task"
    else match children.lookup (text (get current "run_id")) with
      | none => .ok (current, count)
      | some child =>
        follow children head fuel
          (if get child "workflow" == .str "review" then child.setObjVal! "author" (get current "holder")
           else child)
          (count + 1)

def delegated (head : Json) (ids lanes : List Json) : Except String Json := do
  let candidates := lanes.foldl (fun found lane =>
    if ids.contains (get lane "run_id") then upsert found (text (get lane "run_id")) lane else found) []
  if candidates.length != ids.length || !ids.all truthy then
    throw "an assigned run is missing or ambiguous"
  let mut children : List (String × Json) := []
  for (_, lane) in candidates do
    let parent := text (either (get lane "parent_run_id") "")
    if children.any (·.1 == parent) || (!parent.isEmpty && !candidates.any (·.1 == parent)) then
      throw "conflicting assignments or a missing parent at the current task"
    children := children ++ [(parent, lane)]
  let some root := children.lookup "" | throw "cyclic delegation"
  let (current, count) ← follow children head candidates.length root 1
  if count != ids.length then throw "disconnected delegation"
  return current

def admitted (repository : Json) (lanes : List Json) : Except String Json :=
  let state := get repository "allocation"
  let head := either (get repository "head") empty
  let issue := get repository "issue"
  let refused := get repository "refused"
  if truthy (get repository "conflict") then .error (text (get repository "conflict"))
  else if !(state == .str "ready" || state == .str "not_ready") || truthy (get repository "repair") then
    .ok .null
  else if truthy head && get head "issue" != issue then .error "the allocated issue changed"
  else if state == .str "ready" && !(truthy issue && truthy head) then .error "missing ordered allocation"
  else if truthy (get repository "started") then
    .error "a reserved start requires reconciliation against the actual receipt and lane"
  else if truthy (get head "run_ids") then delegated head (rows (get head "run_ids")) lanes
  else if truthy refused then
    match lanes.filter fun lane => !truthy (get lane "run_id")
        && get lane "checkout" == get refused "checkout"
        && get lane "work_unit" == get refused "work_unit"
        && get lane "updated" == get refused "updated" with
    | [lane] => .ok lane
    | _ => .error "the refused start changed"
  else if state == .str "ready" then
    let action := get repository "action"
    if !truthy action || get action "kind" == .str "hand"
        || either (get action "task") "" != either (get head "task") ""
        || either (get action "artifact") "" != either (get head "artifact") "" then
      .error "the start does not match the first open task"
    else .ok .null
  else if truthy (get repository "held") then .error "the held assignment lacks an ordered run"
  else if truthy issue then
    let identity := issueSlug (text issue) ++ ":not-ready-allocation-remediation"
    match lanes.filter fun lane => get lane "work_unit" == .str identity
        || (str (get lane "work_unit")).startsWith (identity ++ ":") with
    | [] => .ok .null
    | [lane] => .ok lane
    | _ => .error "multiple allocation repairs are active"
  else .ok .null

theorem conflict_refuses {repository : Json} {lanes : List Json}
    (conflict : truthy (get repository "conflict") = true) :
    admitted repository lanes = .error (text (get repository "conflict")) := by
  simp [admitted, conflict]

def repositoryQuestions (name : String) (repository : Json) (lanes : List Json) : List Json :=
  if get repository "allocation" != .str "not_ready" || truthy (get repository "held")
      || !truthy (get repository "issue") then []
  else
    let issue := issueSlug (text (get repository "issue"))
    if lanes.any fun lane => get lane "repository" == .str name
        && get lane "work_unit" == .str s!"{issue}:not-ready-allocation-remediation" then []
    else
      let subject := s!"{name} allocation not_ready for {issue}: {str (get repository "reason")}"
      [question s!"{name}:remediation" subject "enum"
         s!"What did the last completed run of {issue}:not-ready-allocation-remediation deliver? Answer none when no such run completed."
         ["none", "diagnosis-completed", "repair-verified"],
       question s!"{name}:remediation-run" subject "locator"
         "Give the run ID of that completed remediation run." []
         (some (s!"{name}:remediation", "repair-verified")),
       question s!"{name}:remediation-owner" subject "text"
         "Name the retained owner that the run's diagnosis.json records." []
         (some (s!"{name}:remediation", "diagnosis-completed"))]

def prerequisites (active repository : Json) (lanes : List Json) : List Json :=
  routes.flatMap fun owner =>
    (lanes.filter fun lane =>
      get lane "work_unit" == .str s!"prerequisite:{owner}:{str (get active "work_unit")}"
        && get lane "workflow" == .str "systemic-investigation").flatMap fun lane =>
      (laneQuestions lane repository).map fun asked =>
        if !has asked "when" && get active "state" == .str "blocked" then
          asked.setObjVal! "when" (Json.mkObj [("question", .str (text (get active "key") ++ ":owner")),
            ("value", .str owner)])
        else asked

def activeQuestions (observed : Json) : List Json :=
  (entries (get observed "repositories")).flatMap fun (name, repository) =>
    let lanes := (rows (get observed "lanes")).filter fun lane => get lane "repository" == .str name
    match admitted repository lanes with
    | .error _ => []
    | .ok active =>
      if truthy (get repository "busy")
          || (rows (get repository "chats")).any (fun chat => truthy (get chat "queued"))
          || has (get observed "pending_receipts") name then []
      else if truthy active then laneQuestions active repository ++ prerequisites active repository lanes
      else if truthy (get repository "repair") then []
      else repositoryQuestions name repository lanes
        ++ if truthy (get repository "issue") then []
          else (lanes.filter fun lane => get lane "workflow" == .str maintenanceWorkflow).flatMap
            fun lane => laneQuestions lane repository

def tally (groups : List (String × Nat)) (name : String) : List (String × Nat) :=
  if groups.any (·.1 == name) then groups.map fun group => if group.1 == name then (name, group.2 + 1) else group
  else groups ++ [(name, 1)]

def render (questions : List Json) : String :=
  let groups := questions.foldl (fun groups asked =>
    tally groups (String.ofList (((text (get asked "subject")).toList.dropWhile space).takeWhile (!space ·)))) []
  if groups.length > 1 then
    "\n".intercalate (groups.map fun (name, count) => s!"- {name}: {count} questions")
  else "\n".intercalate (questions.map fun asked =>
    let options := if truthy (get asked "options") then
        s!" One of: {", ".intercalate ((rows (get asked "options")).map str)}." else ""
    let only := if truthy (get asked "when") then s!" Answer only when {condition (get asked "when")}." else ""
    s!"- `{text (get asked "id")}` ({text (get asked "type")}) {text (get asked "subject")}: {text (get asked "ask")}{options}{only}")

def roster (fleet : Json) (lanes : List Json) : Json :=
  Json.mkObj ((entries fleet).map fun (name, record) =>
    (name, record.setObjVal! "chats" (Json.arr ((rows (get record "chats")).filter fun chat =>
      get chat "state" == .str "idle" && !truthy (get chat "queued")
        && !lanes.any fun lane => truthy (get lane "holder") && get lane "holder" == get chat "chat").toArray)))

def repairs (lanes : List Json) : List Json :=
  lanes.filter fun lane => get lane "workflow" == .str maintenanceWorkflow

def maintaining (now : Int) (lanes : List Monitor.Lane) : Bool :=
  lanes.any fun lane => lane.workflow == maintenanceWorkflow && decide (now ≤ lane.updated + Monitor.bound)

theorem stopped_repair_due (now : Int) (lanes : List Monitor.Lane)
    (old : ∀ lane ∈ lanes, lane.workflow = maintenanceWorkflow → lane.updated + Monitor.bound < now) :
    maintaining now lanes = false := by
  cases found : maintaining now lanes with
  | false => rfl
  | true =>
    simp only [maintaining, List.any_eq_true, Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at found
    obtain ⟨lane, member, named, fresh⟩ := found
    have := old lane member named
    omega

def maintenance (lanes : List Json) (measured : Bool) (candidates : List Json) : Json :=
  let active := (repairs lanes).filter fun lane =>
    [Json.str "running", .str "review_pending", .str "review_running", .str "review_issued"].contains
      (get lane "state") || get lane "presence" == .str "busy"
  let ready := (repairs lanes).filter fun lane =>
    get lane "state" == .str "paused" && !truthy (get lane "block")
      && get lane "presence" == .str "idle" && !truthy (get lane "queued")
  Json.mkObj [("measured", measured), ("repairs", (repairs lanes).length),
    ("candidates", Json.arr candidates.toArray),
    ("resume", match ready with
      | [one] => if active.isEmpty then get one "key" else .null
      | _ => .null)]

def maintenanceQuestions (facts : Json) : List Json :=
  let targets := (rows (get facts "candidates")).map fun candidate => str (get candidate "target")
  if targets.length < 2 then []
  else [question "maintenance:pass" s!"daily disk pass, candidates {", ".intercalate targets}" "enum"
    "Which candidate's project owns, by its uid, the largest remaining disposable store in the newest disk measurement? Answer the first candidate when the VM is not under disk pressure."
    targets]

def recurs (previous : Json) (pair : String × Json) : Bool :=
  let prior := get previous pair.1
  let detail := get pair.2 "evidence"
  truthy prior
    && ["repository", "run_id", "work_unit", "step", "updated", "outcome", "action"].all
      (fun field => get pair.2 field == get prior field)
    && ([Json.str "obstacle", .str "unresolved"].contains (get pair.2 "outcome")
      || (get pair.2 "outcome" == .str "paused"
        && [Json.str "uncertain", .str "no_chat", .str "dependency", .str "space"].contains
          (get (either (get detail "wait") detail) "kind")))

def repeated (latest previous : Json) : Json :=
  Json.mkObj (((entries latest).filter (recurs previous)).map fun (key, row) =>
    (key, Json.mkObj (["repository", "run_id", "work_unit", "step", "updated"].map
      fun field => (field, get row field))))

theorem recurs_prior {previous : Json} {pair : String × Json}
    (member : pair ∈ (entries latest).filter (recurs previous)) :
    truthy (get previous pair.1) = true := by
  have held := (List.mem_filter.mp member).2
  simp only [recurs, Bool.and_eq_true] at held
  exact held.1.1

def history (run : System.FilePath) (name : String) : IO (List System.FilePath) := do
  let mut found : Array (IO.FS.SystemTime × System.FilePath) := #[]
  for entry in ← (run.parent.getD ".").readDir do
    if some entry.fileName == run.fileName then continue
    if ← (entry.path / name).pathExists then
      found := found.push ((← (entry.path / name).metadata).modified, entry.path)
  return (found.toList.mergeSort fun a b => compare a.1 b.1 != .lt).map Prod.snd

def recurring (run : System.FilePath) : IO Json := do
  match ← history run "continuations.json" with
  | latest :: previous :: _ =>
    return repeated (← load (latest / "continuations.json")) (← load (previous / "continuations.json"))
  | _ => return empty

def pending (run : System.FilePath) : IO Json := do
  let mut waiting : List (String × Json) := []
  let mut results : List ((String × String) × Json) := []
  for directory in ← history run "plan.json" do
    let cycle := directory.fileName.getD ""
    let read ← try
        let plan ← load (directory / "plan.json")
        let work ← if ← (directory / "verified-deliveries.json").pathExists then
            load (directory / "verified-deliveries.json") else pure empty
        pure (some (plan, work))
      catch _ => pure none
    let some (plan, work) := read | continue
    for (key, decision) in entries (get plan "decisions") do
      let name := get decision "repository"
      if !truthy name || waiting.any (·.1 == text name) then continue
      let ticket := get decision "pending"
      if truthy ticket then
        let id := (str (get ticket "cycle"), str (get ticket "key"))
        unless results.any (·.1 == id) do
          results := results ++ [(id, either (get work key) empty)]
        continue
      if !truthy (get decision "command")
          || ![Json.str "start", .str "new", .str "send"].contains (get decision "kind") then continue
      let base := receiptFile directory key
      if ← System.FilePath.pathExists (base ++ ".exit") then
        if (unsent.lookup (strip (lossy (← IO.FS.readBinFile (base ++ ".exit"))))).isSome then continue
      if !has decision "ref" then continue
      if (← readReceipt directory key decision) != .null then continue
      let message ← try pure (get (← load (base ++ ".out")) "message_id") catch _ => pure .null
      let mut line := (text (get decision "line")).replace "@CHAT@" (text (get decision "chat"))
      if ← System.FilePath.pathExists (base ++ ".payload") then
        line ← IO.FS.readFile (base ++ ".payload")
      let payload ← if line.isEmpty then pure Json.null else Json.str <$> sha256 line
      let record := Json.mkObj [
        ("repository", name), ("kind", get decision "kind"), ("work_unit", get decision "work_unit"),
        ("chat", get decision "chat"), ("ref", get decision "ref"), ("sessions", get decision "sessions"),
        ("cycle", cycle), ("key", key), ("message_id", message), ("payload_sha256", payload),
        ("command_sha256", ← sha256 (text (get decision "command")))]
      unless reconciled record ((results.lookup (cycle, key)).getD empty) do
        waiting := waiting ++ [(text name, record)]
  return Json.mkObj waiting

def epoch (args : Array String) : IO Int := do
  let out ← IO.Process.output { cmd := "date", args := #["-u"] ++ args ++ #["+%s"] }
  match (strip out.stdout).toInt? with
  | some seconds => if out.exitCode == 0 then return seconds else throw (IO.userError out.stderr)
  | none => throw (IO.userError s!"date {args}: {out.stderr}")

/-- The time of the disk measurement of one project. A record without a readable time counts as not measured, and
the other projects keep their turn. -/
def measurement (project : String) (disk : Json) : IO (Option Int) := do
  let stated := text (get disk "time")
  try
    if stated.isEmpty then throw (IO.userError "no time")
    return some (← epoch #["-d", stated])
  catch error =>
    IO.eprintln s!"The disk measurement of {project} has no readable time: {error}"
    return none

def progressing : List String := ["paused", "review_pending", "review_running", "review_issued"]

theorem halted_idle (state : String) (member : state ∈ Monitor.held) : progressing.contains state = false := by
  simp only [Monitor.held, List.mem_cons, List.not_mem_nil, or_false] at member
  rcases member with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

def latest (stopped : List (String × Json)) : Option (String × Json) :=
  stopped.foldl (fun best pair => match best with
    | none => some pair
    | some held => if text (get held.2 "updated") < text (get pair.2 "updated") then some pair else some held) none

def due (fleet : Json) : IO (List Json) := do
  let now ← epoch #[]
  let stamp := strip (← IO.Process.output { cmd := "date", args := #["-u", "+%Y%m%dT%H%M"] }).stdout
  let mut found : List Json := []
  let mut machines : List Json := []
  for (project, record) in entries fleet do
    let idle := ((rows (get record "chats")).filter fun chat => get chat "state" == "idle").map fun chat =>
      text (get chat "chat")
    let lanes := get record "lanes"
    let some chat := idle.head? | continue
    if lanes == .null then continue
    let repairs := (entries lanes).flatMap fun (checkout, listed) =>
      ((rows listed).filter fun entry => get entry "workflow" == "disk-repair").map fun entry => (checkout, entry)
    if repairs.any fun (_, entry) => progressing.contains (text (get entry "state")) then continue
    let disk := get record "disk"
    if disk != .null then
      if let some time ← measurement project disk then
        if now - time < 86400 then continue
    let machine := get disk "roots"
    if truthy machine then
      if machines.contains machine then continue
      machines := machine :: machines
    let first := ((entries lanes).head?.map (·.1)).getD "."
    let (checkout, supersede) := match latest (repairs.filter fun (_, entry) => Monitor.held.contains (text (get entry "state"))) with
      | some (place, entry) => (place, s!" --supersede {text (get entry "run_id")}")
      | none => (first, "")
    let line := s!"git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/{checkout} && speckit-flow start --workflow disk-repair --holder {chat}{supersede} vm-disk:{stamp}"
    let target := s!"{((project.splitOn "/").drop 1).headD ""}/{chat}"
    if line.contains '\'' || target.startsWith "/" then
      IO.eprintln s!"The disk-repair line for {project} is not safe to quote: {line}"
      continue
    found := found ++ [Json.mkObj [("target", target), ("line", line),
      ("supersedes", .str (((supersede.splitOn " ").getLast?).getD ""))]]
  return found

def monitored (run : System.FilePath) (fleet : Json) (now : Int) : IO (List Json) := do
  let lanes ← Monitor.read fleet
  let mut history : List (List Monitor.Lane) := []
  let earlier ← Collect.history run "openmath-lanes.json"
  for directory in earlier.take Monitor.repeats do
    history := history ++ [← Monitor.read (← load (directory / "openmath-lanes.json"))]
  let stall ← match earlier, history with
    | last :: _, after :: before :: _ => do
      let account := last / "continuations.json"
      if ← account.pathExists then
        pure (Monitor.cycleStall (last.fileName.getD "") before after (← load account))
      else pure []
    | _, _ => pure []
  return Monitor.findings Monitor.bound now Monitor.repeats history lanes ++ stall

def collect (run : System.FilePath) : IO Unit := do
  let fleet ← load (run / "openmath-lanes.json")
  let base := observe fleet (← load (run / "allocations.json")) (← load (run / "meter.json"))
    (← load (run / "agents.json"))
  let lanes := rows (get base "lanes")
  let times ← ((entries fleet).filter fun (_, record) => truthy (get record "disk")).filterMapM
    fun (project, record) => measurement project (get record "disk")
  let now ← epoch #[]
  let measured := times.any fun time => now - time < 86400
  let candidates ← if !measured && !maintaining now (← Monitor.read fleet) then due (roster fleet lanes) else pure []
  let stopped ← monitored run fleet now
  let observed := (((base.setObjVal! "pending_receipts" (← pending run)).setObjVal! "recurring"
    (← recurring run)).setObjVal! "maintenance" (maintenance lanes measured candidates)).setObjVal! "monitor"
    (toJson stopped)
  let questions := activeQuestions observed ++ maintenanceQuestions (get observed "maintenance")
  IO.FS.writeFile (run / "facts.json") observed.pretty
  IO.FS.writeFile (run / "questions.json") (Json.arr questions.toArray).pretty
  IO.println (Json.mkObj [("ask", if questions.isEmpty then "no" else "yes"),
    ("asked", questions.length), ("capacity", get observed "capacity"),
    ("questionnaire", render questions)]).compress

def main : List String → IO UInt32
  | ["collect", run] => guarded (collect run)
  | ["pending", run] => guarded do IO.println (← pending run).compress
  | ["monitor", run] => guarded do
    IO.println (toJson (← monitored run (← load (System.FilePath.mk run / "openmath-lanes.json")) (← epoch #[]))).compress
  | ["recurring", run] => guarded do IO.println (← recurring run).compress
  | ["disk-due", snapshot] => guarded do
    for candidate in ← due (← load snapshot) do
      IO.println s!"uv run openmath-status say {text (get candidate "target")} '{text (get candidate "line")}'"
  | arguments => Orchestrator.main arguments

end OpenMath.Collect
