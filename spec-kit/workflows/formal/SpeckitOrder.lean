import SpeckitLanes
import Plan

open Lean
open OpenMath.Wire
open OpenMath.Contract

namespace OpenMath.Speckit

open OpenMath.Proof (refused halt runDirectory)

abbrev Stop := List (String × Json)

abbrev Deciding := ExceptT Stop IO

def stop (reason : String) (fields : Stop := []) : Deciding α :=
  ExceptT.mk (pure (.error (("reason", Json.str reason) :: fields)))

def planning : Stop := [("repair", .str "planning")]

def ended : List String := ["retired_workflow", "exhausted", "stuck"]

def quotedList (values : List String) : String :=
  "[" ++ ", ".intercalate (values.map fun value => "'" ++ value ++ "'") ++ "]"

def named : Option String → String
  | some value => value
  | none => "None"

def fed (directory : Option String) (cmd : String) (args : List String) (input : String) : IO IO.Process.Output := do
  let child ← IO.Process.spawn { cmd := cmd, args := args.toArray, cwd := directory.map fun path => (path : System.FilePath), stdin := .piped, stdout := .piped, stderr := .piped }
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let err ← IO.asTask child.stderr.readToEnd Task.Priority.dedicated
  let (handle, child) ← child.takeStdin
  handle.putStr input
  handle.flush
  let code ← child.wait
  return { exitCode := code, stdout := ← IO.ofExcept out.get, stderr := ← IO.ofExcept err.get }

def must (directory : String) (cmd : String) (args : List String) : IO Unit := do
  let child ← IO.Process.spawn { cmd := cmd, args := args.toArray, cwd := some directory, stdin := .null }
  let code ← child.wait
  if code != 0 then
    let line := " ".intercalate (cmd :: args)
    refused s!"Command '{line}' returned non-zero exit status {code}."

def parsed (raw : String) : IO Plan.PlanDocument :=
  match Plan.parseText raw with
  | .ok p => pure p
  | .error reason => invalid reason

def taskStates (raw : String) (repository := ".") (revision := "HEAD") : IO (List (String × Bool)) := do
  let p ← parsed raw
  let (proofs, _) ← Plan.receipts repository revision [p]
  return p.orderedTasks.map fun t => (t.id, proofs.contains (p.feature, t.id))

def rowsFor (plan : Plan.PlanDocument) (receipts : Plan.Receipts) : List Ordered.Row :=
  plan.orderedTasks.map fun t =>
    ⟨s!"specs/{plan.feature}:{t.id}", receipts.contains (plan.feature, t.id),
      (plan.agentFor t.id).any Tasks.openAgent⟩

/-- The owning feature may give a complete order across feature plans. All
    completion observations are taken at the same revision. -/
def executionOrder (feature raw : String) (read : String → IO (Option String))
    (repository := ".") (revision := "HEAD") : IO (List Ordered.Row) := do
  let p ← parsed raw
  unless feature == s!"specs/{p.feature}" do invalid s!"Wrong plan for {feature}"
  let mut plans := [p]
  for ref in p.execution_order.getD [] do
    if plans.any (·.feature == ref.feature) then continue
    let path := s!"specs/{ref.feature}/plan.json"
    let some body ← read path | invalid s!"Missing execution_order provider {path}"
    let provider ← parsed body
    if provider.feature != ref.feature then invalid s!"Wrong feature in {path}"
    plans := provider :: plans
  let (proofs, _) ← Plan.receipts repository revision plans
  let all := plans.flatMap (rowsFor · proofs)
  let some order := p.execution_order | return all
  let mut result := #[]
  for ref in order do
    let key := s!"specs/{ref.feature}:{ref.task}"
    let some row := all.find? (·.key == key) | invalid s!"Unknown execution_order task {key}"
    result := result.push row
  let omitted := all.filter fun row => !row.done && !result.any (·.key == row.key)
  if !omitted.isEmpty then invalid s!"execution_order omits unfinished tasks: {quotedList (omitted.map (·.key))}"
  return result.toList

def leading (pending expected : List String) : Bool :=
  !expected.isEmpty && pending.take expected.length == expected

theorem leading_first {pending expected : List String} (ok : leading pending expected = true) :
    pending.head? = expected.head? ∧ ∃ rest, pending = expected ++ rest := by
  simp only [leading, Bool.and_eq_true, beq_iff_eq] at ok
  have joined : pending = expected ++ pending.drop expected.length := by
    conv => lhs; rw [← List.take_append_drop expected.length pending, ok.2]
  refine ⟨?_, _, joined⟩
  rw [joined]
  cases expected with
  | nil => simp at ok
  | cons head tail => rfl

def laneHead (rows : List Ordered.Row) : IO (Option String) :=
  match Ordered.laneHead rows with
  | .ok head => pure head
  | .error problem => invalid problem

/-- An assignment may hold unfinished tasks of open agents from any place in the
order. Its other tasks must be the next ones of the lane. -/
def turn (rows : List Ordered.Row) (first : Option String) (expected : List String) : Bool :=
  let others := expected.filter fun key => !Ordered.standing rows key
  let pending := ((Ordered.lane rows).filter (!·.2)).map (·.1)
  !expected.isEmpty && (others.isEmpty || (first == others.head? && leading pending others))

def assignmentError (feature : String) (tasks : List String) (current : String)
    (read : String → IO (Option String)) (completed : Bool := false) (repository := ".")
    (revision := "HEAD") : IO String := do
  let work : IO String := do
    let found ← executionOrder feature current read repository revision
    discard <| laneHead found
    let expected := tasks.map fun task => s!"{feature}:{task}"
    let prior := found.map fun row => if completed && expected.contains row.key then { row with done := false } else row
    let first ← laneHead prior
    if !turn prior first expected then
      return s!"The first unfinished assignment is {named first}, not {quotedList expected}"
    return ""
  match ← work.toBaseIO with
  | .ok reason => return reason
  | .error problem =>
    match invalidOf problem with
    | some reason => return reason
    | none => throw problem

def shownAt (repository path : String) : IO (Option String) := do
  let found ← IO.Process.output { cmd := "git", args := #["-C", repository, "show", "HEAD:" ++ path] }
  return if found.exitCode == 0 then some found.stdout else none

def fixedPlan (feature : String) : List String :=
  [feature ++ "/plan.json", feature ++ "/spec.json", ".specify/memory/constitution.json", "AGENTS.md"]

def statesPlan (feature file : String) : Bool :=
  (fixedPlan feature).contains file || file.startsWith (feature ++ "/records/")

def planChanges (feature : String) (changed owned : List String) : List String :=
  changed.filter fun file => statesPlan feature file || !(file == feature ++ "/debt.json" || owned.contains file)

theorem fixed_plan_never_excused {feature file : String} {changed : List String} (owned : List String)
    (fixed : statesPlan feature file = true) (present : file ∈ changed) :
    file ∈ planChanges feature changed owned := by
  simp [planChanges, present, fixed]

theorem unowned_never_excused {feature file : String} {changed owned : List String}
    (present : file ∈ changed) (other : file ≠ feature ++ "/debt.json") (foreign : file ∉ owned) :
    file ∈ planChanges feature changed owned := by
  simp [planChanges, present, other, foreign]

theorem plan_changes_changed {feature file : String} {changed owned : List String}
    (found : file ∈ planChanges feature changed owned) : file ∈ changed := by
  simp only [planChanges, List.mem_filter] at found
  exact found.1

def governedPaths (feature : String) : List String :=
  [s!":(top,literal){feature}", ".specify/memory/constitution.json", "AGENTS.md"]

def ownedPatterns (tasks : String) : List String :=
  match Stage.planned tasks with
  | .ok found => (found.flatMap (·.paths)).map Stage.globbed
  | .error _ => []

def planChangesIn (names : List String → IO (List String)) (feature tasks : String) : IO (List String) := do
  let changed ← names (governedPaths feature)
  let patterns := ownedPatterns tasks
  let owned ← if patterns.isEmpty then pure [] else names patterns
  return planChanges feature changed owned

def planRefusal (found : List String) : String :=
  s!"Governing feature artifacts changed: {", ".intercalate found}. Restore these files to the approved plan "
    ++ "revision, or return the run to planning: advance plan_defect at execute-task, and at await-plan advance "
    ++ "revised with --plan-revision NEW_SHA --authority APPROVAL_LOCATOR --allocation ALLOCATION, which name the "
    ++ "independent approval of the corrected plan."

def planCheck (repository feature plan : String) (tasks : List String) : IO String := do
  let revision := Orchestrator.strip (← Proof.capture repository "git" ["rev-parse", "HEAD"])
  let path := feature ++ "/plan.json"
  if !(← Proof.silent repository "git" ["merge-base", "--is-ancestor", plan, revision]) then
    return "Approved plan is not in this checkout"
  let original ← Proof.capture repository "git" ["show", s!"{plan}:{path}"]
  let states ← taskStates original repository plan
  if !tasks.all fun task => states.lookup task == some false then
    return "Assigned tasks are not open in the approved planning revision"
  let current ← Proof.capture repository "git" ["show", s!"{revision}:{path}"]
  if (← parsed original) != (← parsed current) then
    return "Task text or execution order changed; obtain actual planning correction or refreshed approval"
  let found ← planChangesIn (fun paths => do
    return Stage.outputLines (← Proof.capture repository "git"
      (["diff", "--name-only", "--no-renames", plan, revision, String.ofList ['-', '-']] ++ paths))) feature original
  if !found.isEmpty then return planRefusal found
  let now ← taskStates current repository revision
  if tasks.any fun task => now.lookup task != some false then
    return "Assigned task already has a completion receipt"
  assignmentError feature tasks current (fun name => do
    return some (← Proof.capture repository "git" ["show", s!"{revision}:{name}"])) false repository revision

def acceptance (repository : String) (issue : Json) : Deciding Json := do
  let place := s!"repos/{repository}/issues/{Driver.said (get issue "number")}/comments"
  let raw ← Proof.capture "." "gh" ["api", "--paginate", "--slurp", place]
  let pages ← (IO.ofExcept (Json.parse raw) : IO Json)
  for comment in (rows pages).flatMap rows |>.reverse do
    let some decision := Plan.approval (text (get comment "body")) | continue
    unless decision.decision == "accept" do stop "The latest planning decision withholds approval" planning
    return (toJson decision).mergeObj (Json.mkObj [("html_url", get comment "html_url"),
      ("created_at", get comment "created_at")])
  stop s!"{Driver.said (get issue "html_url")} requires a published speckit.approval.v1 JSON decision" planning

def instant (value : String) : IO Int := do
  match ← Driver.epoch value with
  | some found => return found
  | none => refused s!"Invalid isoformat string: '{value}'"

def refusedStart (refusals : List Json) (unit : String) (binding : Json) (accepted : Deciding Json) : Deciding Unit := do
  for refusal in refusals do
    let stated := (Json.mkObj [("statement_run", .str "")]).mergeObj (get refusal "binding")
    if get refusal "work_unit" != .str unit || stated != binding then continue
    let comment ← accepted
    if (← instant (text (get refusal "updated"))) ≥ (← instant (text (get comment "created_at"))) then
      stop s!"the driver refused this start of {unit} at {text (get refusal "updated")}: {text (get refusal "block")}"
        [("refused", Json.mkObj [("checkout", get refusal "checkout"), ("work_unit", .str unit),
          ("block", get refusal "block"), ("updated", get refusal "updated")])]

def readyTasks (repository feature : String) : Deciding (List String) := do
  let slug ← Plan.origin repository
  let name := (feature.splitOn "/").getLastD ""
  let some units ← Plan.queryReadyUnits slug name
    | stop s!"Cannot read workflow readiness for {feature}"
  return units.map fun ids => ",".intercalate ids

def lapsed (state : String) (holder : Bool) (age : Int) : Bool :=
  ["paused", "review_issued"].contains state && !holder && decide (Monitor.bound * 1000 < age)

theorem abandoned_lapses {state : String} {age : Int} (paused : ["paused", "review_issued"].contains state = true)
    (old : Monitor.bound * 1000 < age) : lapsed state false age = true := by
  simp only [lapsed, paused, old, decide_true, Bool.not_false, Bool.and_self]

theorem held_keeps (state : String) (age : Int) : lapsed state true age = false := by
  simp [lapsed]

def runHolds (openRuns : List (String × Json)) : IO (List (String × Json) × List Json) := do
  let now ← instant "now"
  let mut unheld : List (String × Json) := []
  for (checkout, entry) in openRuns do
    let state := text (get entry "state")
    if ["paused", "review_issued"].contains state then
      if lapsed state (Reap.has entry "holder") (now - (← instant (text (get entry "updated")))) then
        unheld := unheld ++ [(checkout, entry)]
  let held := (openRuns.filter fun pair => !ended.contains (text (get pair.2 "state")) && !unheld.contains pair).map
    fun (checkout, entry) => Json.mkObj (("checkout", Json.str checkout) ::
      (["run_id", "work_unit", "state", "holder", "block"].filterMap fun key =>
        if truthy (get entry key) then some (key, get entry key) else none))
  return (unheld, held)

def sortedNames (values : List String) : List String :=
  (Stage.unique values).mergeSort fun a b => !decide (b < a)

/-- Prerequisites come solely from structured `plan.json` (never from `**After:**` prose). -/
def activeRoots (found : List (String × Json)) : List (String × Json) :=
  found.filter fun (_, row) => !ended.contains (text (get row "state")) && (parentRun row).isEmpty

def setHead (head : IO.Ref Json) (fields : List (String × Json)) : IO Unit :=
  head.modify fun known => known.mergeObj (Json.mkObj fields)

def recoverHead (head : IO.Ref Json) (found : List (String × Json)) (lanes : Json) (identity : String) :
    Deciding (Option Json) := do
  let roots := activeRoots found
  if roots.isEmpty then return none
  let [(checkout, root)] := roots | stop s!"Competing assignments for {identity}" planning
  let listed := rows (get lanes checkout)
  let mut branch := [root]
  for _ in [0:listed.length + 1] do
    let last := text (get (branch.getLastD .null) "run_id")
    let children := listed.filter fun row => get row "status" != .str "refused"
      && !ended.contains (text (get row "state")) && parentRun row == last
    let child :: others := children | break
    if !others.isEmpty || (branch.any fun row => get row "run_id" == get child "run_id") then
      stop s!"Conflicting subordinate runs for {identity}" planning
    branch := branch ++ [child]
  let ids := branch.map fun row => text (get row "run_id")
  if (entries lanes).any fun (path, rowsThere) => path != checkout
      && (rows rowsThere).any fun row => ids.contains (text (get row "run_id")) then
    stop s!"Multiple checkouts claim one run of {identity}" planning
  setHead head [("run_ids", toJson (sortedNames ids))]
  if branch.length > 1 then
    setHead head [("parents", Json.mkObj ((branch.drop 1).map fun row => (text (get row "run_id"), Json.str (parentRun row))))]
  let (unheld, held) ← runHolds (branch.map fun row => (checkout, row))
  if !held.isEmpty || branch.length > 1 then
    stop s!"an open run holds {identity}" [("held_by", .arr held.toArray)]
  let run := (unheld.head?.map fun pair => get pair.2 "run_id").getD .null
  return some (Json.mkObj [("action", Json.mkObj [("kind", .str "hand"), ("run_id", run), ("checkout", .str checkout)])])

def latestEnded (openRuns : List (String × Json)) (fits : Json → Bool) : IO (Option (String × Json)) := do
  let updated := fun (pair : String × Json) => text (get pair.2 "updated")
  let finished := (openRuns.filter fun pair => ended.contains (text (get pair.2 "state")) && fits pair.2).mergeSort
    fun a b => !decide (updated b < updated a)
  match finished.reverse with
  | last :: before :: _ =>
    if updated before == updated last then invalid s!"Ambiguous predecessors of {text (get last.2 "work_unit")}"
    return some last
  | [last] => return some last
  | [] => return none

def put (fields : List (String × Json)) (changed : List (String × Json)) : List (String × Json) :=
  (fields.filter fun (key, _) => !(changed.map (·.1)).contains key) ++ changed

def allEntries (lanes : Json) : List (String × Json) :=
  (entries lanes).flatMap fun (checkout, listed) => (rows listed).map fun row => (checkout, row)

def issueAction (issue lanes : Json) (head : IO.Ref Json) : Deciding Json := do
  let identity ← workIdentity (text (get issue "html_url"))
  let mut found : List (String × Json) := []
  for (checkout, entry) in allEntries lanes do
    if get entry "status" != .str "refused" then
      if (← workIdentity (text (get entry "work_unit"))) == identity then found := found ++ [(checkout, entry)]
  if let some recovery ← recoverHead head found lanes identity then return recovery
  if (allEntries lanes).any fun (_, row) => get row "status" != .str "refused"
      && !ended.contains (text (get row "state")) && truthy (get row "tasks") then
    stop s!"Reconcile existing feature work before opening {identity}" planning
  let mut action := [("kind", Json.str "issue"), ("checkout", Json.str ".")]
  if let some (checkout, entry) ← latestEnded found fun entry => get entry "workflow" == .str "owner-sdd" then
    action := put action [("checkout", .str checkout), ("supersede", get entry "run_id")]
  return Json.mkObj [("action", Json.mkObj action)]

structure Owned where
  issue : Json
  repository : String
  feature : String
  taskList : String
  order : List String
  selected : Option String

def rsplit (key : String) : String × String :=
  let parts := key.splitOn ":"
  (":".intercalate parts.dropLast, parts.getLastD "")

def owningFeature (repository : String) (issue : Json) : Deciding Owned := do
  let url := text (get issue "html_url")
  let repo ← Tasks.mirror repository
  let ref := s!"{repository}#{Driver.said (get issue "number")}".toLower
  let revision ← Plan.rev repo
  let files ← Plan.git repo ["ls-tree", "-r", "--name-only", revision, "--", "specs"]
  let mut matches_ := #[]
  for path in (Stage.outputLines files).filter Stage.planPath do
    let feature := Stage.parentOf path
    let raw ← Plan.git repo ["show", s!"{revision}:{path}"]
    let p ← parsed raw
    unless feature == s!"specs/{p.feature}" do stop s!"Wrong feature in {path}" planning
    if p.issue.map String.toLower == some ref then matches_ := matches_.push (feature, raw)
  if matches_.size > 1 then stop s!"Multiple plans own {url}" planning
  let some (feature, taskList) := matches_[0]?
    | return { issue, repository := repo, feature := "", taskList := "", order := [], selected := none }
  let read := fun (path : String) => some <$> Plan.git repo ["show", s!"{revision}:{path}"]
  let found ← executionOrder feature taskList read repo revision
  let some key := (← laneHead found).orElse fun _ =>
      (found.find? fun row => Ordered.standing found row.key).map (·.key)
    | stop s!"The order of {feature} has no open task for {url}" planning
  let (owner, selected) := rsplit key
  let order := (found.filter fun row => (rsplit row.key).1 == owner).map fun row => (rsplit row.key).2
  if owner == feature then
    return { issue, repository := repo, feature, taskList, order, selected := some selected }
  let listed ← Plan.git repo ["show", s!"{revision}:{owner}/plan.json"]
  let p ← parsed listed
  let some name := p.issue | stop s!"{owner}/plan.json needs an owning issue" planning
  let [slug, number] := name.splitOn "#" | stop s!"Invalid issue {name}" planning
  unless slug.toLower == repository.toLower do stop s!"{owner} belongs to another repository" planning
  let owning := Json.mkObj [("number", toJson number.toNat!), ("html_url", .str s!"https://github.com/{slug}/issues/{number}")]
  return { issue := owning, repository := repo, feature := owner, taskList := listed, order, selected := some selected }

def unavailable (unit revision : String) (producers : List Json) (reason : String) : Deciding α :=
  stop s!"{unit} at {revision}: {reason}" [("statement_runs", .arr producers.toArray)]

def tripleAfter (a b : String × String × String) : Bool :=
  a.1 > b.1 || (a.1 == b.1 && (a.2.1 > b.2.1 || (a.2.1 == b.2.1 && a.2.2 ≥ b.2.2)))

def mathematicalAction (feature task revision domain authority : String) (openRuns : List (String × Json))
    (refusals : List Json) (bindings accepted : Json) : Deciding Json := do
  let unit := s!"{feature}:{task}"
  let mut indexed : List ((String × String) × Json) := []
  for (checkout, records) in entries bindings do
    let replaced := (rows records).filterMap fun row => Stage.filled (text (get row "supersedes"))
    for row in rows records do
      let run := text (get row "run_id")
      if !replaced.contains run && get row "feature" == .str feature && get row "tasks" == .str task
          && get row "domain" == .str domain then
        indexed := (indexed.filter fun known => known.1 != (checkout, run)) ++ [((checkout, run), row)]
  let producers := (indexed.filter fun (_, row) =>
      get row "workflow" == .str "research-plan" && get row "plan_revision" == .str revision).map fun ((checkout, _), row) =>
    Json.mkObj (("checkout", Json.str checkout) :: (entries row).filter fun (key, value) => key != "supersedes" || truthy value)
  let completed := producers.filter fun row => get row "status" == .str "completed"
  if completed.length > 1 then unavailable unit revision producers "ambiguous completed statement producers"
  let mut finished : List (String × Json) := []
  let mut previous : List (String × String × String) := []
  for (checkout, entry) in openRuns do
    let workflow := text (get entry "workflow")
    if get entry "tasks" != .str task || !["research-task", "research-plan"].contains workflow then continue
    let run := text (get entry "run_id")
    let some row := indexed.lookup (checkout, run)
      | unavailable unit revision producers s!"cannot bind {run} in {checkout} to this ordered assignment"
    if get row "workflow" != .str workflow then
      unavailable unit revision producers s!"cannot bind {run} in {checkout} to this ordered assignment"
    let state := text (get entry "state")
    let same := get row "plan_revision" == .str revision
    if workflow == "research-plan" then
      if same && state == "retired_workflow" then
        finished := finished ++ [(text (get entry "updated"), row.mergeObj (Json.mkObj [("checkout", .str checkout)]))]
      continue
    if !((state == "unsettled" && !same) || (state == "retired_workflow" && same)) then
      stop s!"{run} holds {unit} at {revision}" [("held_by", .arr #[entry.mergeObj (Json.mkObj [("checkout", .str checkout)])])]
    previous := previous ++ [(text (get entry "updated"), checkout, text (get row "run_id"))]
  let mut action := [("task", Json.str task), ("plan_revision", Json.str revision), ("domain", Json.str domain),
    ("authority", Json.str authority)]
  let mut named := unit
  let mut workflow := "research-task"
  let direct := completed.head?.filter fun producer => !truthy (get producer "legacy_statement")
  if let some producer := direct then
    let proof ← match check Proof.proofAssignment (Json.mkObj [("solution_module", get producer "solution_module"),
        ("budget", get producer "budget")]) with
      | .ok found => pure found
      | .error _ => unavailable unit revision producers s!"{text (get producer "run_id")} has no valid proof assignment"
    action := put action ([("kind", .str "start"), ("checkout", get producer "checkout"),
      ("statement_run", get producer "run_id")] ++ entries proof)
    if !previous.isEmpty then
      if (Stage.unique (previous.map (·.2.1) ++ [text (get producer "checkout")])).length != 1 then
        unavailable unit revision producers "proof predecessor and statement require different checkouts"
      let sorted := previous.mergeSort tripleAfter
      match sorted with
      | first :: second :: _ =>
        if first.1 == second.1 then unavailable unit revision producers "ambiguous proof predecessors"
        action := put action [("supersede", .str first.2.2)]
      | [first] => action := put action [("supersede", .str first.2.2)]
      | [] => pure ()
  else if !completed.isEmpty || !finished.isEmpty then
    let sorted := finished.mergeSort fun a b => !decide (a.1 < b.1)
    let tied := match sorted with
      | first :: second :: _ => first.1 == second.1
      | _ => false
    if (!completed.isEmpty && !finished.isEmpty) || tied then
      unavailable unit revision producers "ambiguous statement predecessors"
    let producer := (completed.head?.orElse fun _ => sorted.head?.map (·.2)).getD .null
    let required := ["checkout", "work_unit", "authority", "lean_project", "statement_module", "proposition"]
    if !required.all fun key => truthy (get producer key) then
      unavailable unit revision producers s!"missing producer inputs for {text (get producer "run_id")}"
    action := put action ([("kind", .str "statement"), ("supersede", get producer "run_id")]
      ++ required.map fun key => (key, get producer key))
    named := text (get producer "work_unit")
    workflow := "research-plan"
  else
    refusedStart refusals unit (startBinding "research-task" (some revision) (some domain) (some authority) none none)
      (pure accepted)
    unavailable unit revision producers "no eligible statement producer"
  let chosen := Json.mkObj action
  let optional := fun (key : String) => Stage.filled (text (get chosen key))
  refusedStart refusals named (startBinding workflow (some revision) (some domain) (optional "authority")
    (optional "supersede") (optional "statement_run")) (pure accepted)
  return Json.mkObj [("feature", .str feature), ("action", chosen)]

def featureAction (repository : String) (owned : Owned) (lanes bindings : Json) (head : IO.Ref Json)
    (observed : Json := .null) : Deciding Json := do
  let accept : Deciding Json := if Reap.has observed "accepted" then pure (get observed "accepted")
    else acceptance repository owned.issue
  let feature := owned.feature
  if feature.isEmpty then return ← issueAction owned.issue lanes head
  let plan ← parsed owned.taskList
  let states ← taskStates owned.taskList owned.repository
  let apart := (plan.units.filter fun u => Tasks.openAgent u.agent_class).flatMap (·.task_ids)
  let mut ordered : List Ordered.Row := []
  for name in owned.order do
    match states.lookup name with
    | some done => ordered := ordered ++ [⟨name, done, apart.contains name⟩]
    | none => refused s!"'{name}'"
  let first := (← laneHead ordered).orElse fun _ =>
    (ordered.find? fun row => Ordered.standing ordered row.key).map (·.key)
  if owned.selected.isNone || first != owned.selected then
    stop s!"Ambiguous first unfinished task in {feature}" planning
  let mut selected := owned.selected.getD ""
  let mut task := selected
  let found := (allEntries lanes).filter fun (_, entry) => get entry "feature" == .str feature
  let frontier := fun (unit : String) =>
    (unit.splitOn ",").find? fun member => plan.agentFor member == some "frontier"
  let closed := fun (unit : String) => (frontier unit).isSome && !found.any fun (_, entry) =>
    get entry "status" != .str "refused" && get entry "tasks" == .str unit
  let outcome ← ExceptT.lift (readyTasks owned.repository feature).run
  let ready ← match outcome with
    | .ok found => pure found
    | .error fields => stop (text (get (Json.mkObj fields) "reason")) planning
  let next := ready.find? fun unit => (unit.splitOn ",").headD "" == selected
  let waits := next.all closed
  let free := ready.find? fun unit => (unit.splitOn ",").all apart.contains
  let some chosen := if waits then free.orElse fun _ => next else next
    | stop s!"{feature}:{selected} is not the first ready commit unit" planning
  task := chosen
  selected := (chosen.splitOn ",").headD ""
  setHead head [("task", .str task)]
  let recorded := ((entries bindings).flatMap fun (_, records) => rows records).filter fun record =>
    get record "feature" == .str feature
  let runs := (sortedNames (recorded.map fun record => text (get record "run_id"))).filterMap fun run =>
    (recorded.reverse.find? fun record => get record "run_id" == .str run).map fun record => (run, record)
  let refusals := (found.filter fun (_, entry) => get entry "status" == .str "refused").map fun (checkout, entry) =>
    (Json.mkObj [("checkout", .str checkout)]).mergeObj entry
  let mut openRuns := found.filter fun (_, entry) => get entry "status" != .str "refused" && get entry "tasks" == .str task
  let mut unit := s!"{feature}:{task}"
  if found.any fun (_, row) =>
      let tasks := text (get row "tasks")
      get row "status" != .str "refused" && !ended.contains (text (get row "state")) && (parentRun row).isEmpty
        && (tasks.isEmpty || ((tasks.splitOn ",").contains selected && tasks != task)) then
    stop s!"Reconcile the existing assignment before admitting {unit}" planning
  if openRuns.isEmpty then
    if let some member := frontier task then
      stop (s!"{feature}:{member} is planned for a frontier agent. The orchestrator writes it or waits for its holder; "
        ++ "OpenMath chats take the units that the plan marks weaker, open-standard or open-high.") [("agent", .str "frontier")]
  let artifacts := (plan.tasks.filter fun t => (task.splitOn ",").contains t.id).filterMap (·.artifacts)
  if let some set := artifacts.head? then
    let workflow := set.workflow
    unless Table.prose.contains workflow && task == selected do
      stop s!"{feature}/plan.json requires a supported prose workflow on a single artifact task"
    let artifacts := set.paths
    let (chosen, correction) ← artifactHead artifacts bindings feature task
    let some artifact := chosen
      | stop s!"each artifact of {task} of {feature} has a completed prose run, and {task} has no delivery receipt"
    setHead head [("artifact", .str artifact)]
    unit := s!"{unit}:{artifact}"
    let exact := unit
    openRuns := openRuns.filter fun (_, row) => get row "work_unit" == .str exact
    if let some recovery ← recoverHead head openRuns lanes unit then
      return (Json.mkObj [("feature", .str feature)]).mergeObj recovery
    let mut action := [("kind", Json.str workflow), ("checkout", Json.str "."), ("task", Json.str task),
      ("artifact", Json.str artifact)]
    let superseded ← latestEnded openRuns fun entry => Table.prose.contains (text (get entry "workflow"))
    if let some fix := correction then
      action := put action [("kind", get fix "workflow"), ("checkout", get fix "checkout"),
        ("supersede", get fix "run_id"), ("correction", get fix "correction")]
    else if let some (checkout, entry) := superseded then
      action := put action [("kind", get entry "workflow"), ("checkout", .str checkout), ("supersede", get entry "run_id")]
    let chosenAction := Json.mkObj action
    refusedStart refusals unit (startBinding (text (get chosenAction "kind")) none none none
      (Stage.filled (text (get chosenAction "supersede"))) none) accept
    return Json.mkObj [("feature", .str feature), ("action", chosenAction)]
  let accepted ← accept
  let mut domains : List (String × List String) := []
  for (run, record) in runs do
    if !Table.prose.contains (text (get record "workflow")) then
      let domain := text (get record "domain")
      domains := (domains.filter (·.1 != domain)) ++ [(domain, ((domains.lookup domain).getD []) ++ [run])]
  if domains.length > 1 then
    stop s!"the runs of {feature} record {domains.length} domains"
      [("domains", Json.mkObj (domains.map fun (domain, ids) => (domain, toJson ids)))]
  let authority := text (get accepted "html_url")
  let domain := text (get accepted "domain")
  let revision := text (get accepted "plan_revision")
  if !Plan.isSha revision || domain.isEmpty || get accepted "decision" != .str "accept" ||
      domains.any (·.1 != domain) then
    stop s!"{authority} must accept a full plan revision in the assigned domain" planning
  let refusal ← match get observed "refusal" with
    | .str stated => pure stated
    | _ => planCheck owned.repository feature revision (task.splitOn ",")
  if !refusal.isEmpty then stop s!"plan check of {unit} at {revision}: {refusal}" planning
  let mut recoverable : List (String × Json) := []
  for (checkout, row) in activeRoots openRuns do
    if get row "state" == .str "unsettled" && Proof.domains.contains domain then continue
    let matching := (rows (get bindings checkout)).filter fun record => get record "run_id" == get row "run_id"
    let agrees := match matching with
      | [record] => get record "feature" == .str feature && get record "tasks" == .str task
          && get record "workflow" == get row "workflow" && get record "plan_revision" == .str revision
      | _ => false
    if !agrees then
      stop s!"Reconcile {text (get row "run_id")} with the approved assignment {unit} at {revision}" planning
    recoverable := recoverable ++ [(checkout, row)]
  if let some recovery ← recoverHead head recoverable lanes unit then
    return (Json.mkObj [("feature", .str feature)]).mergeObj recovery
  if Proof.domains.contains domain then
    return ← mathematicalAction feature task revision domain authority openRuns refusals bindings accepted
  let mut action := [("kind", Json.str "start"), ("checkout", Json.str "."), ("task", Json.str task),
    ("plan_revision", Json.str revision), ("domain", Json.str domain), ("authority", Json.str authority)]
  if let some (checkout, entry) ← latestEnded openRuns fun entry => get entry "workflow" == .str "research-task" then
    action := put action [("checkout", .str checkout), ("supersede", get entry "run_id")]
  let chosen := Json.mkObj action
  refusedStart refusals unit (startBinding "research-task" (some revision) (some domain) (some authority)
    (Stage.filled (text (get chosen "supersede"))) none) (pure accepted)
  return Json.mkObj [("feature", .str feature), ("action", chosen)]

end OpenMath.Speckit
