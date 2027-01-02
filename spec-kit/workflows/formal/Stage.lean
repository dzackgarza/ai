import WorkflowData
import Driver
import Tasks
import UnitLife
import Publish
import Owners
import PlanClient

open Lean

namespace OpenMath.Stage

open Wire Orchestrator Contract

def target : String := "dzackgarza/chat-on-steroids"

def runs : System.FilePath := ".specify/workflows/runs"

def implementation : List String :=
  ["owner-sdd", "writing", "source-transfer", "mathematical-monograph", "research-task", "workflow-design"]

def word (c : Char) : Bool := c.isAlphanum || c == '_' || c == '.' || c == '-'

def named (value : String) : Bool := !value.isEmpty && value.all word

def after (start value : String) : Option String :=
  if value.startsWith start then some (String.ofList (value.toList.drop start.length)) else none

def pathOf (value : String) : Option String :=
  match value.splitOn "/" with
  | [owner, name] => if named owner && named name then some (owner ++ "/" ++ name) else none
  | _ => none

def hosted (value : String) : Option String :=
  (after "github.com/" value).orElse fun _ =>
    match value.splitOn "@" with
    | user :: rest@(_ :: _) =>
      if user.isEmpty || user.contains '/' then none else after "github.com/" ("@".intercalate rest)
    | _ => none

def copied (value : String) : Option String :=
  match value.splitOn "@" with
  | user :: rest@(_ :: _) =>
    if user.isEmpty || user.contains '/' then none else after "github.com:" ("@".intercalate rest)
  | _ => none

def remoteSlug (url : String) : String :=
  let value := strip url
  let located := ((after "https://" value).bind hosted).orElse fun _ =>
    ((after "http://" value).bind hosted).orElse fun _ =>
    ((after "ssh://" value).bind hosted).orElse fun _ => copied value
  match located with
  | none => ""
  | some tail =>
    let open1 := if tail.endsWith "/" then String.ofList tail.toList.dropLast else tail
    let bare := match open1.splitOn "/" with
      | [owner, name] =>
        if name.endsWith ".git" && name.length > 4 then owner ++ "/" ++ String.ofList (name.toList.take (name.length - 4))
        else open1
      | _ => open1
    ((pathOf bare).map String.toLower).getD ""

def numbered (value : String) : Option Nat :=
  if !value.isEmpty && value.all Char.isDigit then value.toNat? else none

def normalizedIdentity (value : String) : String :=
  let given := strip value
  let body := (after "https://github.com/" given).getD given
  let open1 := if body.endsWith "/" then String.ofList body.toList.dropLast else body
  let found := match open1.splitOn "#" with
    | [slug, digits] => (pathOf slug).bind fun path => (numbered digits).map fun number => (path, number)
    | _ => match open1.splitOn "/issues/" with
      | [slug, digits] => (pathOf slug).bind fun path => (numbered digits).map fun number => (path, number)
      | _ => none
  match found with
  | some (path, number) => s!"{path.toLower}#{number}"
  | none => given

def filled (value : String) : Option String := if value.isEmpty then none else some value

def load (path : System.FilePath) : IO (Option Json) := do
  match ← (IO.FS.readFile path).toBaseIO with
  | .ok content => return (Json.parse content).toOption
  | .error _ => return none

def isFile (path : System.FilePath) : IO Bool := do
  match ← path.metadata.toBaseIO with
  | .ok data => return data.type == .file
  | .error _ => return false

def derivedIssue (identity : String) (feature : Option String) : IO (Option String) := do
  if issueId identity then return some identity
  let directory := feature.orElse fun _ =>
    if identity.startsWith "specs/" && !identity.contains ':' then some identity else none
  let some place := directory | return none
  if ← isFile (place ++ "/plan.json") then
    return (← OpenMath.Plan.loadFile (place ++ "/plan.json")).issue
  return none

def git (arguments : List String) (input : Option String := none) (env : Array (String × Option String) := #[]) :
    IO String := do
  let child ← IO.Process.spawn { cmd := "git", args := arguments.toArray, env := env, stdin := .piped, stdout := .piped, stderr := .inherit }
  let (handle, child) ← child.takeStdin
  if let some content := input then handle.putStr content
  handle.flush
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let code ← child.wait
  let found ← IO.ofExcept out.get
  if code != 0 then
    let line := " ".intercalate arguments
    throw (IO.userError s!"git {line} returned exit status {code}")
  return strip found

def quietly (arguments : List String) : IO IO.Process.Output :=
  IO.Process.output { cmd := "git", args := arguments.toArray }

def pushSlugs : IO (List (String × String)) := do
  (((← git ["remote"]).splitOn "\n").filter (· != "")).mapM fun name => do
    return (name, remoteSlug (← git ["remote", "get-url", "--push", name]))

def ownedSlugs (slugs : List (String × String)) : List String :=
  (slugs.filter fun pair => pair.2.startsWith "dzackgarza/").map (·.1)

def destination : IO (Option String) := do
  let slugs ← pushSlugs
  let owned := (slugs.filter (·.2 == target)).map (·.1)
  if !owned.isEmpty then
    if owned.length != 1 then throw (IO.userError "Select the one owned push remote.")
    return owned.head?
  if strip (← quietly ["config", "--get", "--bool", "speckit.nativeGit"]).stdout != "true" then return none
  let native := ownedSlugs slugs
  if native.length != 1 then throw (IO.userError "Native Git requires exactly one owned push remote.")
  return native.head?

def originSlug : IO (Option String) := do
  let found ← quietly ["remote", "get-url", "origin"]
  return if found.exitCode != 0 then none else some (remoteSlug found.stdout)

def sealedCommission (strict : Bool) (directory : System.FilePath) : IO (Option Json) := do
  if ← (directory / "invalidation.json").pathExists then return none
  let path := directory / "commission.json"
  if !(← isFile path) then return none
  if strict then
    match ← (Investigation.intact path).toBaseIO with
    | .ok _ => load path
    | .error _ => return none
  else
    let some closed ← load path | return none
    let some order := (closed.getObjVal? "commission").toOption | return none
    if (← Investigation.stamp order) != text (get closed "sha256") then return none
    return some closed

structure Place where
  checkout : String
  origin : Option String
  remote : Option String

structure Claim where
  workflow : String
  identity : String
  feature : Option String
  tasks : List String
  run : Option String

def either (value fallback : Json) : Json := if truthy value then value else fallback

def routed (order : Json) (claim : Claim) (derived unit : Option String) : Bool :=
  let keys := ([some claim.identity, derived, claim.feature].filterMap id).filter (· != "")
  let route := get order "route"
  unit == some claim.identity
    || (derived.isSome && get order "issue" == .str (derived.getD ""))
    || (issueId claim.identity && get order "issue" == .str claim.identity)
    || (get route "kind" == .str "start"
        && !(truthy (get route "workflow") && get route "workflow" != .str claim.workflow)
        && (keys.any (fun key => get route "work_unit" == .str key)
            || claim.feature.any fun feature => get route "feature" == .str feature))
    || (get route "kind" == .str "next" && claim.run.any fun run => !run.isEmpty && get route "run" == .str run)

def delivered (order : Json) (claim : Claim) (remote : Option String) : Bool :=
  let delivery := get order "delivery"
  match remote with
  | some name => get delivery "kind" == .str "native-main" && get delivery "remote" == .str name
  | none => get delivery "kind" == .str "existing-workflow-delivery" && get delivery "workflow" == .str claim.workflow

def repair (order : Json) : Claim :=
  { workflow := text (get order "repair_workflow"), identity := "", feature := none, tasks := [], run := none }

def unsealable (order : Json) (remote : Option String) : Option String :=
  if delivered order (repair order) remote then none
  else some (match remote with
    | some name => s!"The commission names a delivery that its checkout does not admit. Use native-main with the remote {name}"
    | none => s!"The commission names a delivery that its checkout does not admit. Use existing-workflow-delivery with the workflow {(repair order).workflow}")

theorem sealed_admissible {order : Json} {claim : Claim} {remote : Option String}
    (ok : unsealable order remote = none) (same : claim.workflow = text (get order "repair_workflow")) :
    delivered order claim remote = true := by
  by_cases holds : delivered order (repair order) remote = true
  · cases remote <;> simpa [delivered, repair, same] using holds
  · simp [unsealable, holds] at ok

def assigned (order : Json) (claim : Claim) : Bool :=
  let assignment := get order "assignment"
  let allowed := Reap.names (get assignment "tasks")
  !(claim.feature.any fun feature => truthy (get assignment "feature") && get assignment "feature" != .str feature)
    && (claim.tasks.isEmpty || allowed.isEmpty || claim.tasks.all allowed.contains)

def located (order : Json) (place : Place) (resolved : String) (derived : Option String) : Bool :=
  let expected := match derived with
    | some issue => some ((issue.splitOn "#").headD "")
    | none => place.origin
  resolved == place.checkout
    && !(expected.any fun slug => !slug.isEmpty && (text (get order "repository")).toLower != slug)

def admits (place : Place) (resolved : String) (order : Json) (claim : Claim) (derived unit : Option String) : Bool :=
  get order "repair_workflow" == .str claim.workflow && get order "enforcement" == .str "pending"
    && located order place resolved derived && assigned order claim && delivered order claim place.remote
    && routed order claim derived unit

/-- What keeps a sealed commission from admitting a claim, one reason for each condition that does not hold. -/
def refusals (place : Place) (resolved : String) (order : Json) (claim : Claim) (derived unit : Option String) : List String :=
  [(get order "repair_workflow" == .str claim.workflow, s!"it commissions the workflow {text (get order "repair_workflow")}"),
   (get order "enforcement" == .str "pending", "its enforcement is no longer pending"),
   (located order place resolved derived, s!"it names the checkout {resolved} and the repository {text (get order "repository")}"),
   (assigned order claim, "it assigns another feature or other tasks"),
   (delivered order claim place.remote, "it names a delivery that this checkout does not have"),
   (routed order claim derived unit, "its route names other work")].filterMap fun (holds, reason) =>
     if holds then none else some reason

theorem refusals_empty {place : Place} {resolved : String} {order : Json} {claim : Claim} {derived unit : Option String} :
    refusals place resolved order claim derived unit = [] ↔ admits place resolved order claim derived unit = true := by
  simp [refusals, admits, and_assoc]

theorem admits_pending {place : Place} {resolved : String} {order : Json} {claim : Claim} {derived unit : Option String}
    (ok : admits place resolved order claim derived unit = true) :
    (get order "repair_workflow" == .str claim.workflow) = true ∧ (get order "enforcement" == .str "pending") = true := by
  simp only [admits, Bool.and_eq_true] at ok
  exact ⟨ok.1.1.1.1.1, ok.1.1.1.1.2⟩

theorem admits_here {place : Place} {resolved : String} {order : Json} {claim : Claim} {derived unit : Option String}
    (ok : admits place resolved order claim derived unit = true) : resolved = place.checkout := by
  simp only [admits, located, Bool.and_eq_true, beq_iff_eq] at ok
  exact ok.1.1.1.2.1

theorem admits_delivery {place : Place} {resolved : String} {order : Json} {claim : Claim} {derived unit : Option String}
    (ok : admits place resolved order claim derived unit = true) : delivered order claim place.remote = true := by
  simp only [admits, Bool.and_eq_true] at ok
  exact ok.1.2

def here : IO Place := do
  let checkout ← Driver.resolved (← IO.currentDir).toString
  return { checkout, origin := ← originSlug, remote := ← destination }

def close (run : String) : IO Unit := do
  let directory ← IO.FS.realPath run
  let order ← Investigation.read Contract.commission (directory / "commission-input.json")
  let origin ← IO.currentDir
  let checkout := text (get order "checkout")
  if !(← (checkout : System.FilePath).isDir) then throw (IO.userError s!"The commission names no checkout on this host: {checkout}")
  IO.Process.setCurrentDir checkout
  let remote ← destination
  IO.Process.setCurrentDir origin
  if let some reason := unsealable order remote then throw (IO.userError reason)
  Investigation.close directory

def matching (place : Place) (order : Json) (claim : Claim) (derived unit : Option String) : IO Bool := do
  let stated := text (get order "checkout")
  let resolved ← Driver.resolved (if stated.isEmpty then place.checkout else stated)
  return admits place resolved order claim derived unit

def unique (values : List String) : List String :=
  values.foldl (fun kept value => if kept.contains value then kept else kept ++ [value]) []

def listed (value : String) : List String := (value.splitOn ",").filter (· != "")

def keys : Json → List String
  | .arr items => items.toList.map text
  | .obj fields => fields.toList.map (·.1)
  | _ => []

def commissionedTasks (run : Option String) (tasks : List String) : IO (List String) := do
  let some id := run.bind filled | return tasks
  if tasks.isEmpty then return tasks
  let some state ← load (runs / id / "state.json") | return tasks
  let mut origin : List (String × List String) := []
  let rooted := fun (known : List (String × List String)) (task : String) =>
    ((known.find? (·.1 == task)).map (·.2)).getD [task]
  for child in listed (text (get (get state "inputs") "decompositions")) do
    let some record ← load (runs / child / "state.json") | continue
    let published := get (get (get (get record "step_results") "git-commit-write-tasks") "output") "data"
    let split := if Reap.has published "skipped" then get published "split" else published
    if get record "workflow_id" != .str "decompose" || get record "status" != .str "completed"
        || get (get record "inputs") "parent_run" != .str id || !truthy (get split "replacements") then continue
    let root := unique ((listed (text (get (get record "inputs") "task_ids"))).flatMap (rooted origin))
    for task in keys (get split "replacements") do
      origin := (task, root) :: origin.filter (·.1 != task)
  return unique (tasks.flatMap (rooted origin))

structure Found where
  closed : Option Json
  unsealed : List String
  occupied : List String
  reasons : List String := []
  derived : Option String

def findMatching (strict : Bool) (claim : Claim) : IO Found := do
  let derived ← derivedIssue claim.identity claim.feature
  let tasks ← commissionedTasks claim.run claim.tasks
  let wanted := { claim with tasks }
  if !(← runs.isDir) then return { closed := none, unsealed := [], occupied := [], derived }
  let names := ((← runs.readDir).toList.map (·.fileName)).mergeSort fun a b => !decide (b < a)
  let mut states : List Json := []
  for name in names do
    if let some state ← load (runs / name / "state.json") then states := states ++ [state]
  let superseded := states.filterMap fun state =>
    match get (get state "inputs") "supersedes" with
    | .str id => some id
    | _ => none
  let place ← here
  let own := claim.run.bind filled
  let repair := own.bind fun id => states.find? fun state => get state "run_id" == .str id
  let keyed := ([some claim.identity, derived, claim.feature].filterMap id).filter (· != "")
  let mut closed : Option Json := none
  let mut unsealed : List String := []
  let mut occupied : List String := []
  let mut reasons : List String := []
  for state in states do
    let candidate := text (get state "run_id")
    if get state "workflow_id" != .str "systemic-investigation" || get state "status" == .str "aborted"
        || superseded.contains candidate then continue
    let unit := normalizedIdentity (text (get (get state "inputs") "work_unit"))
    let found ← sealedCommission strict (runs / candidate)
    if get state "status" == .str "completed" then
      let some order := found | continue
      let some worker := repair | continue
      if ["completed", "aborted"].contains (text (get worker "status")) || own.any superseded.contains then continue
      let admitted := (entries (get worker "step_results")).any fun (_, result) =>
        get result "status" == .str "completed"
          && get (get (get result "output") "data") "commission_sha256" == get order "sha256"
          && truthy (get order "sha256")
      if !admitted then continue
    let order := get (found.getD .null) "commission"
    let route := get order "route"
    if keyed.contains unit || keyed.any (fun key => get order "issue" == .str key)
        || keyed.any (fun key => get route "work_unit" == .str key)
        || own.any (fun id => get route "run" == .str id) then
      if found.isNone then unsealed := unsealed ++ [candidate]
      else
        occupied := occupied ++ [candidate]
        let stated := text (get order "checkout")
        let resolved ← Driver.resolved (if stated.isEmpty then place.checkout else stated)
        let missed := refusals place resolved order wanted derived (some unit)
        if !missed.isEmpty then reasons := reasons ++ [s!"The commission of run {candidate} does not admit it: {"; ".intercalate missed}."]
    if closed.isNone then
      if let some whole := found then
        if ← matching place order wanted derived (some unit) then closed := some whole
  return { closed, unsealed, occupied, reasons, derived }

def investigate : String := "speckit-flow start " ++ "--workflow systemic-investigation "

/-- The command that leads to a commission for a claim that has none. -/
def commissionRoute (found : Found) (identity : String) : String :=
  match found.unsealed, found.occupied with
  | first :: _, _ => "speckit-flow next " ++ first
  | [], _ :: _ => investigate ++ identity
  | [], [] => investigate ++ found.derived.getD identity

def requireCommission (strict : Bool) (claim : Claim) (attempted : String) : IO Json := do
  let found ← findMatching strict claim
  if let some closed := found.closed then return closed
  throw (IO.userError (" ".intercalate
    (s!"Refused {attempted}: no matching valid commission admits {claim.workflow} for {claim.identity}."
      :: found.reasons ++ [s!"Continue with {commissionRoute found claim.identity}."])))

def lines (text : String) : List String :=
  let parts := ((text.replace "\r\n" "\n").replace "\r" "\n").splitOn "\n"
  if parts.getLast? == some "" then parts.dropLast else parts

def jsonLines (path : System.FilePath) : IO (List Json) := do
  if !(← isFile path) then return []
  let mut found : List Json := []
  for line in lines (← IO.FS.readFile path) do
    if !(strip line).isEmpty then found := found ++ [← IO.ofExcept (Json.parse line)]
  return found

def unitScope (unit : Json) : List String :=
  Reap.names (get unit (if Reap.has unit "derived_scope" then "derived_scope" else "tasks"))

def landedUnits (run : String) : IO (List Json) := jsonLines (runs / run / "units.jsonl")

def recordedFeature (directory : System.FilePath) : IO (Option String) := do
  let record := directory / "feature.json"
  unless ← isFile record do return none
  let value ← Feature.readObject record
  let name ← IO.ofExcept (Feature.nameOf "." (text (get value "feature_directory")))
  return some ("specs/" ++ name)

def recordFeature (run feature : String) : IO Unit := do
  let name ← IO.ofExcept (Feature.nameOf "." feature)
  let selected := Json.mkObj [("feature_directory",.str ("specs/" ++ name))]
  IO.FS.writeFile (runs / run / "feature.json") (selected.compress ++ "\n")

def runContext (run : String) (state : Json) (pushing : Bool := false) : IO Claim := do
  let inputs := get state "inputs"
  let identity := normalizedIdentity (text (get inputs "work_unit"))
  let path := runs / run / "binding.json"
  let binding ← if ← isFile path then IO.ofExcept (Json.parse (← IO.FS.readFile path)) else pure .null
  let recorded ← recordedFeature (runs / run)
  let feature := (((filled (text (get inputs "feature_directory"))).orElse fun _ =>
    filled (text (get binding "feature"))).orElse fun _ =>
      if identity.startsWith "specs/" then some ((identity.splitOn ":").headD "") else none).orElse fun _ => recorded
  let landed := (← landedUnits run).getLast?.getD .null
  return { workflow := text (get state "workflow_id"), identity, feature, run := some run,
           tasks := Publish.scope pushing (listed (text (get inputs "task_ids"))) (unitScope binding) (unitScope landed) }

def keepOwned (url : String) (claim : Claim) : IO Unit := do
  let some run := claim.run | return
  if Owners.owning.contains claim.workflow then
    Owners.keep url (Owners.entry claim.workflow claim.identity claim.feature claim.tasks run (← Owners.clock))

def stateOf (run : String) : IO Json := do
  IO.ofExcept (Json.parse (← IO.FS.readFile (runs / run / "state.json")))

def setting (name : String) : IO String := do return (← IO.getEnv name).getD ""

def currentRun : String → Bool := fun run => !run.isEmpty && run.all fun (c : Char) => lowerHex c || c == '-'

def guardCommission : IO Unit := do
  let run ← setting "SPECKIT_GIT_RUN"
  if !currentRun run then throw (IO.userError "Commission guard requires the current native run.")
  let state ← stateOf run
  let claim ← runContext run state
  let skipped := fun (reason : String) =>
    IO.println (dumps (Json.mkObj [("commission_sha256", .null), ("workflow", .str claim.workflow), ("skipped", .str reason)]))
  if !implementation.contains claim.workflow then return ← skipped "workflow is outside the commission predicate"
  if claim.workflow == "writing"
      && get (get (get (get state "step_results") "intake") "output") "choice" == .str "review" then
    return ← skipped "findings-only review route"
  let step ← setting "SPECKIT_GIT_STEP"
  let closed ← requireCommission false claim
    s!"native transition {if step.isEmpty then claim.workflow else step} in run {run}"
  IO.println (dumps (Json.mkObj [("commission_sha256", get closed "sha256"), ("workflow", .str claim.workflow)]))

def taskRoutes : List String := ["feature", "revise", "plan", "checklist", "tasks", "analyze"]

def milestoneFields : List String := ["Deliverable", "Inspect", "Acceptance"]

def bindingFields : List String := ["feature", "base_sha", "returned", "budget", "derived_scope", "workflow_run_id"]

def unitHours : Nat := 4

def milestoneHours : Nat := 48

def wordy (c : Char) : Bool := c.isAlphanum || c == '_' || c.toNat > 127

structure Planned where
  name : String
  tasks : List String
  paths : List String
  preparation : Option String
  limits : List (String × Nat) := []

def Planned.json (unit : Planned) : Json :=
  Json.mkObj ([("unit", Json.str unit.name), ("tasks", toJson unit.tasks), ("paths", toJson unit.paths)]
    ++ unit.preparation.toList.map fun recipe => ("preparation", Json.str recipe))

def planned (raw : String) : Except String (List Planned) := do
  let doc ← OpenMath.Plan.parseText raw
  let limits := doc.tasks.filterMap fun t => t.token_budget.map (t.id, ·)
  return doc.units.map fun u =>
    { name := u.id, tasks := u.task_ids, paths := u.paths, preparation := u.focused_preparation,
      limits := limits.filter fun pair => u.task_ids.contains pair.1 }

def units (text : String) : Except String (List Json) := (planned text).map fun found => found.map Planned.json

def Hours.scaled (hours : Hours) (exponent : Nat) : Nat := hours.mantissa * 10 ^ (exponent - hours.exponent)

def Hours.within (hours : Hours) (limit : Nat) : Bool := hours.mantissa ≤ limit * 10 ^ hours.exponent

def total (budgets : List Hours) : Hours :=
  let exponent := budgets.foldl (fun most hours => max most hours.exponent) 0
  ⟨(budgets.map fun hours => hours.scaled exponent).sum, exponent⟩

def Hours.shown (hours : Hours) : String :=
  let digits := toString hours.mantissa
  let padded := String.ofList (List.replicate (hours.exponent + 1 - digits.length) '0') ++ digits
  let whole := String.ofList (padded.toList.take (padded.length - hours.exponent))
  let part := String.ofList ((padded.toList.drop (padded.length - hours.exponent)).reverse.dropWhile (· == '0')).reverse
  if part.isEmpty then whole else whole ++ "." ++ part

def trailerHours (rest : String) : Option Hours := do
  if !rest.endsWith "h" then none
  match (String.ofList rest.toList.dropLast).splitOn "." with
  | [whole] => (numbered whole).map fun value => ⟨value, 0⟩
  | [whole, part] =>
    if (numbered whole).isSome && (numbered part).isSome then (whole ++ part).toNat?.map fun value => ⟨value, part.length⟩
    else none
  | _ => none

structure Milestone where
  id : String
  name : String
  budgets : List (String × Hours)
  fields : List (String × String)

def capCheck (entry : Milestone) : Bool × String :=
  let sum := total (entry.budgets.map (·.2))
  (sum.within milestoneHours,
   s!"Milestone {entry.id} plans {sum.shown}h; a milestone holds at most {milestoneHours}h of " ++
     "continuous work. Divide it into milestones that each deliver a result that a person can inspect.")

def milestoneChecks (entry : Milestone) : List (Bool × String) :=
  let missing := milestoneFields.filter fun name => !(entry.fields.any (·.1 == name))
  [(missing.isEmpty, s!"Milestone {entry.id} does not declare {", ".intercalate missing}."),
   (!entry.budgets.isEmpty, s!"Milestone {entry.id} has no unit.")] ++
  (entry.budgets.map fun (member, hours) =>
    (hours.mantissa != 0 && hours.within unitHours,
     s!"Unit {member} requires a positive budget_hours of at most {unitHours}h of continuous work. " ++
       "Divide a larger unit into units that each land alone.")) ++
  [capCheck entry]

def gathered (raw : String) : Except String (List Milestone) := do
  let doc ← OpenMath.Plan.parseText raw
  return doc.milestones.map fun m =>
    { id := m.id, name := m.title,
      budgets := (doc.units.filter (·.milestone_id == m.id)).map fun u => (u.id, u.budget_hours),
      fields := [("Deliverable", m.deliverable), ("Inspect", m.inspect), ("Acceptance", m.acceptance_cmd)] }

def milestones (text : String) : Except String (List Milestone) :=
  match gathered text with
  | .error reason => .error reason
  | .ok found =>
    match refuse (found.flatMap milestoneChecks) with
    | .error reason => .error reason
    | .ok _ => .ok found

theorem milestones_bounded {text : String} {found : List Milestone} (ok : milestones text = .ok found)
    {entry : Milestone} (member : entry ∈ found) :
    (total (entry.budgets.map (·.2))).within milestoneHours = true := by
  unfold milestones at ok
  split at ok
  · cases ok
  · split at ok
    · cases ok
    · next checked =>
      cases ok
      have inside : capCheck entry ∈ found.flatMap milestoneChecks :=
        List.mem_flatMap.mpr ⟨entry, member, by simp [milestoneChecks]⟩
      simpa [capCheck] using accepted (refuse_ok checked) inside

def unitMilestone (text unit : String) : Except String (Option Milestone) :=
  (milestones text).map fun found => found.find? fun entry => entry.budgets.any (·.1 == unit)

def plannedBudget (text unit : String) : Except String (List (String × Json)) := do
  let some entry ← unitMilestone text unit | return []
  let hours := ((entry.budgets.find? (·.1 == unit)).map (·.2)).getD ⟨0, 0⟩
  let terms := [("milestone", Json.str entry.id), ("hours", hours.json)]
  let some selected := (← planned text).find? (·.name == unit) | throw s!"Unknown unit {unit}"
  if selected.limits.isEmpty then return terms
  return terms ++ [("token_limits", Json.mkObj (selected.limits.map fun (id, n) => (id, toJson n)))]

def workerBinding (record : Json) : Json :=
  let budget := get record "budget"
  if !Reap.has budget "token_limits" then record else
    record.setObjVal! "budget" (Json.mkObj ((entries budget).filter (·.1 != "token_limits")))

def revisionText (revision path : String) : IO String := do
  if revision == "worktree" then IO.FS.readFile path else git ["show", revision ++ ":" ++ path]

def checkMilestones (path revision : String) : IO Unit := do
  let text ← revisionText revision path
  discard <| IO.ofExcept ((milestones text).mapError fun reason => s!"{path}: {reason}")

def globbed (pattern : String) : String := if pattern.startsWith ":(" then pattern else ":(glob)" ++ pattern

def outputLines (text : String) : List String := (text.splitOn "\n").filter (· != "")

def changedMatching (change patterns : List String) : IO (List String) := do
  if patterns.isEmpty then return []
  return unique (outputLines (← git (["diff"] ++ change ++ ["--name-only", "--no-renames", "--"] ++ patterns.map globbed)))

def route (state : Json) : Json := get (get (get (get state "step_results") "intake") "output") "choice"

def hasTaskList (state : Json) : Bool :=
  taskRoutes.contains (text (route state)) || truthy (get (get state "inputs") "task_ids")

def normal (path : String) : String :=
  let parts := (path.splitOn "/").filter fun part => part != "" && part != "."
  let joined := "/".intercalate parts
  if path.startsWith "/" then "/" ++ joined else if joined.isEmpty then "." else joined

def parentOf (path : String) : String :=
  let parts := (normal path).splitOn "/"
  if parts.length ≤ 1 then "." else "/".intercalate parts.dropLast

def featurePlan (feature : String) : IO String := pure (feature ++ "/plan.json")

def bindingPlan (binding : Json) : String := text (get binding "feature") ++ "/plan.json"

def taskList (run : String) (state : Json) (supplied : Option String) : IO String := do
  if !hasTaskList state then
    throw (IO.userError s!"Run {run} is on the {Driver.said (route state)} route, which has no task list and needs no binding.")
  let inputs := get state "inputs"
  if let some selected := filled (text (get inputs "feature_directory")) then
    if let some stated := supplied then
      if normal stated != normal selected then throw (IO.userError s!"Run {run} owns {selected}, not {stated}.")
    return ← featurePlan (normal selected)
  if let some stated := supplied then recordFeature run stated
  let unit := text (get inputs "work_unit")
  if !unit.startsWith "/" && (← isFile (← featurePlan (normal unit))) then return ← featurePlan (normal unit)
  let some record ← recordedFeature (runs / run) | do
    let hint := "speckit-flow bind " ++ run ++ " --feature FEATURE_DIRECTORY"
    throw (IO.userError s!"Run {run} names no feature directory. Supply it: {hint}")
  let path ← featurePlan record
  if !(← isFile path) then throw (IO.userError s!"Run {run} has no task list: {path} does not exist.")
  return path

def planPath (path : String) : Bool :=
  match path.splitOn "/" with
  | ["specs", name, "plan.json"] => !name.isEmpty
  | _ => false

def checkpoint (p : Plan.PlanDocument) (receipts : Plan.Receipts) : Json :=
  let completed := (p.tasks.map (·.id)).filter fun id => receipts.contains (p.feature, id)
  Json.mkObj [("plan", toJson p), ("completed", toJson completed)]

def taskDocuments (revision : String) (wanted : Option String := none) (candidate : Option String := none) :
    IO Json := do
  let mut paths : List String := []
  if revision == "worktree" then
    if ← System.FilePath.isDir "specs" then
      for entry in (← System.FilePath.readDir "specs") do
        let path := "specs/" ++ entry.fileName ++ "/plan.json"
        if ← isFile path then paths := path :: paths
  else
    paths := (outputLines (← git ["ls-tree", "-r", "--name-only", revision, "--", "specs"])).filter planPath
  if let some path := wanted then
    unless planPath path do throw (IO.userError s!"Expected a feature plan at {path}")
    if !paths.contains path then paths := path :: paths
  let plans ← (paths.mergeSort fun a b => !decide (b < a)).mapM fun path => do
    let raw ← if some path == wanted && candidate.isSome then pure (candidate.getD "")
      else revisionText revision path
    let p ← IO.ofExcept ((Plan.parseText raw).mapError fun message => s!"{path}: {message}")
    unless path == s!"specs/{p.feature}/plan.json" do throw (IO.userError s!"Wrong feature in {path}")
    return (path, p)
  let head ← if revision == "worktree" then pure "HEAD" else do
    let kind ← git ["cat-file", "-t", revision]
    pure (if kind == "tree" then "HEAD" else revision)
  let (receipts, _) ← Plan.receipts "." head (plans.map Prod.snd)
  return Json.mkObj (plans.map fun (path, p) => (path, checkpoint p receipts))

def asked := Tasks.answer

def ownSlug : IO Json := do return ((← originSlug).map Json.str).getD .null

def pendingIds (path content : String) : IO (List String) := do
  let slug := (← originSlug).getD ""
  let feature := ((parentOf path).splitOn "/").getLastD ""
  let some ids ← OpenMath.Plan.openTaskIds slug feature content
    | throw (IO.userError s!"Invalid plan {path}")
  return ids

def taskGraph (run path revision : String) (candidate : Option String := none) : IO Json := do
  asked (Json.mkObj [("target", .str path), ("documents", ← taskDocuments revision (some path) candidate),
    ("output", .str (runs / run / "dependencies.dot").toString), ("repository", ← ownSlug)])

def prerequisiteWait (run : String) (binding : Json) (revision listing : String) : IO (Option String) := do
  let plan ← IO.ofExcept (Plan.parseText listing)
  let some unit := plan.units.find? (·.id == text (get binding "unit")) | return none
  let snapshot : Plan.Snapshot := ⟨"",revision,plan⟩
  if (Plan.dependencies snapshot unit unit.task_ids).isEmpty then return none
  let path := bindingPlan binding
  let graph ← taskGraph run path revision (some listing)
  if (rows (get graph "ready")).contains unit.binding then return none
  let reasons := Reap.names (get graph "waiting")
  return some (if reasons.isEmpty then s!"{path} unit {unit.id} is no longer ready."
    else "\n".intercalate reasons)

def assignmentGraph (revision : String) : IO Json := do
  let paths := (outputLines (← git ["ls-tree", "-r", "--name-only", revision, "--", "specs"])).filter
    fun path => path.endsWith "/plan.json" && (path.splitOn "/").length == 3
  if !paths.isEmpty then
    let some slug ← originSlug | throw (IO.userError "A structured assignment requires a repository origin")
    let statuses ← Plan.featureStatus slug
    let mut owners : List (String × Json) := []
    let mut first : List (String × Json) := []
    let mut ready : List (String × Json) := []
    let mut waiting : List (String × Json) := []
    for path in paths do
      let source ← git ["show", revision ++ ":" ++ path]
      let plan ← IO.ofExcept (OpenMath.Plan.parseText source)
      let issue := plan.issue.getD ("specs/" ++ plan.feature)
      let key := issue.toLower
      if owners.any (·.1 == key) then throw (IO.userError s!"Multiple features own {issue}")
      let feature := parentOf path
      owners := (key, Json.str feature) :: owners
      let status := (statuses.find? fun row => get row "feature" == .str plan.feature).getD .null
      let names := Reap.names (get status "ready_units")
      let offered := (← IO.ofExcept (units source)).filter fun u => names.contains (text (get u "unit"))
      ready := (feature, toJson offered) :: ready
      if let some unit := offered.head? then
        first := (key, unit.mergeObj (Json.mkObj [("feature", .str feature)])) :: first
      else if status == .null || get status "total" != get status "completed" then
        waiting := (key, toJson ["No available unit in the workflow store"]) :: waiting
    return Json.mkObj [("feature_by_issue", Json.mkObj owners), ("ready_by_issue", Json.mkObj first),
      ("ready", Json.mkObj ready), ("waiting", Json.mkObj waiting)]
  let empty := Json.mkObj []
  return Json.mkObj [("feature_by_issue", empty), ("ready_by_issue", empty), ("ready", empty), ("waiting", empty)]

structure Owner where
  name : String
  names : List String
  tasks : List String
  binding : Option Json
  reason : String
  occupied : Bool
  step : String
  landed : List String

def runNames : IO (List String) := do
  if !(← runs.isDir) then return []
  let mut found : List String := []
  for name in ((← runs.readDir).toList.map (·.fileName)).mergeSort fun a b => !decide (b < a) do
    if ← isFile (runs / name / "state.json") then found := found ++ [name]
  return found

def assignmentRuns : IO (List Owner) := do
  let mut states : List Json := []
  for name in ← runNames do
    states := states ++ [← stateOf name]
  let superseded := states.filterMap fun state =>
    match get (get state "inputs") "supersedes" with
    | .str id => some id
    | _ => none
  let mut found : List Owner := []
  for state in states do
    let name := text (get state "run_id")
    let status := text (get state "status")
    if get state "workflow_id" != .str "owner-sdd" || ["completed", "aborted"].contains status
        || superseded.contains name then continue
    let directory := runs / name
    let inputs := get state "inputs"
    let mut names := [(text (get inputs "work_unit")).toLower]
    if let some feature := filled (text (get inputs "feature_directory")) then names := names ++ [feature.toLower]
    if let some feature ← recordedFeature directory then names := names ++ [feature.toLower]
    let bound ← if ← (directory / "binding.json").pathExists then
        pure (some (← IO.ofExcept (Json.parse (← IO.FS.readFile (directory / "binding.json")))))
      else pure none
    let binding := bound.filter truthy
    if let some record := binding then names := names ++ [(text (get record "feature")).toLower]
    let stated := text (get inputs "task_ids")
    let tasks := if !stated.isEmpty then stated.splitOn "," else (binding.map fun record => Reap.names (get record "tasks")).getD []
    let reason ← if ← (directory / "block").pathExists then pure (strip (← IO.FS.readFile (directory / "block")))
      else pure (text (get inputs "block_reason"))
    let occupied := (← (directory / "holder").pathExists) || !["paused", "failed"].contains status
    let mut landed : List String := []
    if ← (directory / "units.jsonl").pathExists then
      for line in lines (← IO.FS.readFile (directory / "units.jsonl")) do
        landed := landed ++ Reap.names (get (← IO.ofExcept (Json.parse line)) "tasks")
    found := found ++ [{ name, names, tasks, binding, reason, occupied, step := text (get state "current_step_id"),
                         landed := unique landed }]
  return found

def dirtyPaths (feature : String) (paths : List String) : IO (List String) := do
  return outputLines (← git (["status", "--porcelain=v1", "--untracked-files=all", "--"]
    ++ ((feature ++ "/plan.json") :: paths).map fun path => ":(glob)" ++ path))

def featureOwners (feature issue : String) (owners : List Owner) : List Owner :=
  let parts := issue.splitOn "#"
  let number := parts.getLastD ""
  let repository := "#".intercalate parts.dropLast
  let names := [feature.toLower, issue.toLower, s!"https://github.com/{repository}/issues/{number}".toLower]
  owners.filter fun owner => owner.names.any names.contains

def overlap (a b : List String) : Bool := a.any b.contains

def unpublishedRecord (run : String) : System.FilePath := runs / run / "unpublished-unit.json"

def pendingMilestone (content : String) (pending : List String) (last : Json) : Except String (Option Json) := do
  let some entry ← unitMilestone content (text (get last "unit")) | return none
  let left := ((← planned content).filter fun unit =>
    entry.budgets.any (·.1 == unit.name) && overlap unit.tasks pending).map (·.name)
  if left.isEmpty then return none
  return some (Json.mkObj [("milestone", .str entry.id), ("waits_for_units", toJson left)])

def unbound (binding : Json) : Json :=
  Json.mkObj ((entries binding).filter fun pair => !bindingFields.contains pair.1)

def assignmentOwner (feature issue : String) (unit : Json) (ready : List Json) (owners : List Owner) :
    IO (Option String × List String) := do
  let own := featureOwners feature issue owners
  let tasks := Reap.names (get unit "tasks")
  if own.any (·.occupied) then
    return (none, "Feature has an active writer" :: (own.filter (·.occupied)).map (·.name))
  let candidates := own.filter fun owner => owner.tasks.isEmpty || overlap owner.tasks tasks
  if candidates.length > 1 then return (none, "Competing native owners" :: candidates.map (·.name))
  if let some owner := candidates.head? then
    if !owner.reason.isEmpty then return (none, [owner.name, owner.reason])
    if !owner.tasks.isEmpty && !tasks.all owner.tasks.contains then return (none, [owner.name, "Assigned unit changed"])
    if owner.tasks.isEmpty && some unit != ready.head? then
      return (none, [owner.name, "Unbound feature run must bind its first ready unit"])
    if owner.binding.any fun record => unbound record != unit then return (none, [owner.name, "Bound unit unavailable"])
    return (some owner.name, [])
  let dirty ← dirtyPaths feature (Reap.names (get unit "paths"))
  if !dirty.isEmpty then return (none, "Unowned changes intersect the new unit" :: dirty)
  return (none, [])

def admitUnit (issue feature tasks : String) : IO Unit := do
  let graph ← assignmentGraph (← git ["rev-parse", "HEAD"])
  let key := if issue.startsWith "specs/" then feature else issue
  let first := get (get graph "ready_by_issue") key.toLower
  if first == .null || get first "feature" != .str feature then
    throw (IO.userError s!"{issue} has no ready plan at {feature}")
  let some listing := ((get graph "ready").getObjVal? feature).toOption
    | throw (IO.userError s!"'{feature}/plan.json'")
  let ready := rows listing
  let some unit := ready.find? fun unit => Reap.names (get unit "tasks") == tasks.splitOn ","
    | throw (IO.userError s!"{feature}:{tasks} is not a ready committed unit")
  let (owner, reason) ← assignmentOwner feature issue unit ready (← assignmentRuns)
  if !reason.isEmpty || owner.isSome then
    let stated := if reason.isEmpty then ["Resume " ++ owner.getD ""] else reason
    throw (IO.userError ("Cannot start this unit: " ++ "; ".intercalate stated))

def safe (c : Char) : Bool := c.isAlphanum || "@%+=:,./-_".contains c

def shell (words : List String) : String :=
  " ".intercalate (words.map fun word =>
    if !word.isEmpty && word.all safe then word else "'" ++ word.replace "'" "'\"'\"'" ++ "'")

def assignCommission (issue : String) : IO (Option Json × Option String) := do
  let mut states : List Json := []
  for name in ← runNames do
    if let some state ← load (runs / name / "state.json") then states := states ++ [state]
  let superseded := states.filterMap fun state =>
    match get (get state "inputs") "supersedes" with
    | .str id => some id
    | _ => none
  let place ← here
  let mut tied : Option String := none
  let mut found : Option Json := none
  for state in states do
    let candidate := text (get state "run_id")
    if get state "workflow_id" != .str "systemic-investigation"
        || ["completed", "aborted"].contains (text (get state "status")) || superseded.contains candidate then continue
    let closed ← sealedCommission false (runs / candidate)
    let order := get (closed.getD .null) "commission"
    if tied.isNone && (normalizedIdentity (text (get (get state "inputs") "work_unit")) == issue
        || get order "issue" == .str issue) then tied := some candidate
    if found.isSome || closed.isNone then continue
    if get order "issue" != .str issue || get order "enforcement" != .str "pending" then continue
    let stated := text (get order "checkout")
    if (← Driver.resolved (if stated.isEmpty then place.checkout else stated)) != place.checkout then continue
    let workflow := text (get order "repair_workflow")
    if !implementation.contains workflow then continue
    if delivered order { workflow, identity := issue, feature := none, tasks := [], run := none } place.remote then
      found := closed
  return (found, tied)

def assign (repository : String) (busy : List String) : IO Json := do
  let slug := repository
  let tree ← IO.ofExcept (Json.parse (← Tasks.run "itree" #["tree", slug, "--json"]))
  let nextIssue ← IO.ofExcept (Json.parse (← Tasks.run "itree" #["next", slug, "--json"]))
  let revision ← git ["rev-parse", "HEAD"]
  let graph ← assignmentGraph revision
  let owners ← assignmentRuns
  let expected ← asked (Json.mkObj [("tree", tree), ("repository", .str slug)])
  let first := if nextIssue == Json.mkObj [] then Json.null else nextIssue
  let idle := fun (skipped : List (String × Json)) =>
    Json.mkObj [("command", .null), ("base_sha", .str revision), ("skipped", Json.mkObj skipped)]
  if truthy expected && (first == .null || get first "html_url" != expected) then
    return idle [(text expected, toJson ["First unfinished issue is blocked"])]
  if first == .null then return idle []
  let issue := s!"{slug.toLower}#{Driver.said (get first "number")}"
  let base := [("issue", Json.str issue), ("base_sha", .str revision), ("skipped", Json.mkObj [])]
  let some feature := filled (text (get (get graph "feature_by_issue") issue))
    | do
      let (closed, tied) ← assignCommission issue
      if let some whole := closed then
        let order := get whole "commission"
        let path := get order "route"
        if get path "kind" == .str "next" then
          let assignment := get order "assignment"
          return Json.mkObj (base ++ [("feature", get assignment "feature"),
            ("tasks", toJson (Reap.names (get assignment "tasks"))), ("run_id", get path "run"),
            ("command", .str (shell ["speckit-flow", "next", text (get path "run")]))])
        let workflow := (filled (text (get path "workflow"))).getD
          ((filled (text (get order "repair_workflow"))).getD "owner-sdd")
        let tasks := Reap.names (get path "tasks")
        let words := ["speckit-flow", "start", "--workflow", workflow]
          ++ (if truthy (get path "feature") then ["--feature", text (get path "feature")] else [])
          ++ (if tasks.isEmpty then [] else ["--tasks", ",".intercalate tasks])
          ++ [if Reap.has path "work_unit" then text (get path "work_unit") else issue]
        return Json.mkObj (base ++ [("feature", get path "feature"), ("tasks", toJson tasks), ("run_id", .null),
          ("command", .str (shell words))])
      let command := match tied with
        | some run => shell ["speckit-flow", "next", run]
        | none => shell ["speckit-flow", "start", "--workflow", "systemic-investigation", issue]
      return Json.mkObj (base ++ [("run_id", (tied.map Json.str).getD .null), ("command", .str command)])
  if busy.contains feature then return idle [(issue, toJson [feature ++ " unavailable"])]
  let some listing := ((get graph "ready").getObjVal? feature).toOption
    | throw (IO.userError s!"'{feature}/plan.json'")
  let ready := rows listing
  let own := featureOwners feature issue owners
  let path ← featurePlan feature
  let content ← git ["show", revision ++ ":" ++ path]
  let pending ← pendingIds path content
  let waiting := get (get graph "waiting") issue
  for owner in own do
    if owner.occupied || !owner.reason.isEmpty || owner.binding.isSome || owner.landed.isEmpty then continue
    let finishing := !owner.tasks.isEmpty && owner.tasks.all owner.landed.contains && !overlap owner.tasks pending
    let finalizing := ready.isEmpty && !truthy waiting && !(owner.step.splitOn ":").contains "execute"
    if finishing || finalizing then
      if own.any (·.occupied) then break
      if ← isFile (unpublishedRecord owner.name) then
        if let some last := (← landedUnits owner.name).getLast? then
          if (← IO.ofExcept (pendingMilestone content pending last)).isSome then continue
      let tasks := if owner.tasks.isEmpty then owner.landed.mergeSort (fun a b => !decide (b < a)) else owner.tasks
      return Json.mkObj (base ++ [("feature", .str feature), ("tasks", toJson tasks), ("run_id", .str owner.name),
        ("command", .str (shell ["speckit-flow", "next", owner.name]))])
  if ready.isEmpty then
    return idle [(issue, if truthy waiting then waiting else toJson ["No unfinished unit"])]
  let unit := ready.headD .null
  let tasks := ",".intercalate (Reap.names (get unit "tasks"))
  if busy.contains (feature ++ ":" ++ tasks) then return idle [(issue, toJson [s!"{feature}:{tasks} unavailable"])]
  let (owner, reason) ← assignmentOwner feature issue unit ready owners
  if !reason.isEmpty then
    return idle [(issue, toJson ([s!"Unit {text (get unit "unit")} ({tasks})"] ++ reason))]
  let command ← match owner with
    | some run => pure (shell ["speckit-flow", "next", run])
    | none => do
      let claim : Claim := ⟨"owner-sdd", issue, some feature, Reap.names (get unit "tasks"), none⟩
      let found ← findMatching true claim
      pure (if found.closed.isSome then shell ["speckit-flow", "start", "--feature", feature, "--tasks", tasks, issue]
        else commissionRoute found issue)
  return (Json.mkObj (base ++ [("feature", .str feature), ("run_id", (owner.map Json.str).getD .null),
    ("command", .str command)])).mergeObj unit

def validatePlan (run revision : String) : IO Json := do
  let state ← stateOf run
  let path ← match text (get state "workflow_id") with
    | "owner-sdd" => taskList run state none
    | "decompose" => pure (normal (text (get (get state "inputs") "feature_directory")) ++ "/plan.json")
    | other => throw (IO.userError s!"'{other}' is not a valid PlanWorkflow")
  let plan ← IO.ofExcept ((Plan.parseText (← revisionText revision path)).mapError fun e => s!"{path}: {e}")
  Feature.checkBundle (parentOf path) plan.feature revision (some plan)
  let graph ← taskGraph run path revision
  checkMilestones path revision
  return graph

def decompositionWrite (run : String) : IO Json := do
  let state ← stateOf run
  if get state "workflow_id" != .str "decompose" then throw (IO.userError s!"Run {run} is not a decomposition.")
  let inputs := get state "inputs"
  let path := text (get inputs "feature_directory") ++ "/plan.json"
  let replaced := listed (text (get inputs "task_ids"))
  let resume := s!"Write the reviewed subtasks into {path}, stage only the affected task lists, then: speckit-flow resume {run}"
  let staged := outputLines (← git ["diff", "--cached", "--name-only", "--no-renames"])
  if staged.isEmpty then
    throw (IO.userError s!"The approved split of {", ".intercalate replaced} is not staged; the index is empty. {resume}")
  let other := staged.filter (!planPath ·)
  if !other.isEmpty then
    throw (IO.userError s!"Only task lists belong to the split; also staged: {", ".intercalate other}. {resume}")
  if !staged.contains path then throw (IO.userError s!"The split does not change {path}. {resume}")
  let reviewed := runs / run / "decomposition.json"
  if !(← isFile reviewed) then throw (IO.userError s!"The reviewed {reviewed} is missing.")
  let candidate ← git ["write-tree"]
  let documents ← taskDocuments candidate (some path)
  if replaced.isEmpty && !(← git ["ls-tree", "HEAD", path]).isEmpty then
    throw (IO.userError
      s!"{path} exists at HEAD; a decomposition of a whole work unit creates a new task list. {resume}")
  let base ← if replaced.isEmpty then pure (Json.mkObj []) else taskDocuments "HEAD" (some path)
  let report ← IO.ofExcept (Json.parse (← IO.FS.readFile reviewed))
  let division ← IO.ofExcept (Tasks.Division.parse report)
  let proposed ← staged.mapM fun file => do
    let p ← IO.ofExcept (Json.parse (← revisionText candidate file))
    return (file,p)
  let ids := division.tasks
  let request := Json.mkObj [("replacement", Json.mkObj [("target", .str path), ("documents", documents),
    ("base", base), ("replaced", toJson replaced), ("reviewed", toJson ids)])]
  let split ← match ← (asked request).toBaseIO with
    | .ok found => pure found
    | .error reason => throw (IO.userError s!"{reason} {resume}")
  let ordered ← IO.ofExcept (split.getObjValAs? (List String) "replacements")
  unless division.agrees (Json.mkObj proposed) ordered do
    throw (IO.userError "The staged plans or the ordered replacement tasks differ from the reviewed proposal")
  let target ← IO.ofExcept (Plan.parseText (← revisionText candidate path))
  if replaced.isEmpty && target.tasks.getLast?.map (·.acceptance) != some division.original_acceptance then
    throw (IO.userError "The final task must carry the original acceptance")
  discard <| validatePlan run candidate
  return split.mergeObj (Json.mkObj [("paths", toJson staged)])

def sameSet (a b : List String) : Bool := a.all b.contains && b.all a.contains

def returnedUnit (head candidate : String) : IO (List (String × Json)) := do
  if candidate == head then return []
  discard <| IO.ofExcept (Plan.parseText candidate)
  return [("returned", .str (← sha256 candidate))]

def reviewReturned (run : String) (state : Json) : IO Bool := do
  let choice := get (get (get (get state "step_results") "audit-contribution") "output") "choice"
  if choice != .str "tasks_appended" then return false
  let lines := ((← IO.FS.readFile (runs / run / "log.jsonl")).splitOn "\n").filter (strip · != "")
  let mut audit : Option Nat := none
  let mut commit : Option Nat := none
  for (line, index) in lines.zipIdx do
    let event ← IO.ofExcept (Json.parse line)
    if get event "event" != .str "step_completed" || get event "status" != .str "completed" then continue
    if get event "step_id" == .str "audit-contribution" then audit := some index
    if get event "step_id" == .str "git-commit-execute" then commit := some index
  return audit.any fun reviewed => commit.all (· < reviewed)

/-- The tasks of the commission that admitted the last landed unit of a run. The guard of that landing recorded its
digest; another open commission for the same work says nothing about this run. `none` before the first landing. -/
def landedScope (state : Json) : IO (Option (List String)) := do
  let guarded := get (get state "step_results") "guard-commission-execute"
  let digest := text (get (get (get guarded "output") "data") "commission_sha256")
  if get guarded "status" != .str "completed" || digest.isEmpty then return none
  for directory in ← runs.readDir do
    if let some whole ← sealedCommission false directory.path then
      if get whole "sha256" == .str digest then
        return some (Reap.names (get (get (get whole "commission") "assignment") "tasks"))
  return some []

def replacedByDecomposition (state binding : Json) (feature : String) (plan : List Json) : IO Bool := do
  let inputs := get state "inputs"
  let consumed := text (get inputs "decompositions")
  let steps := (text (get state "current_step_id")).splitOn ":"
  if consumed.isEmpty || !overlap ["execute", "git-commit-execute"] steps then return false
  let bound := Reap.names (get binding "tasks")
  if get binding "feature" != .str feature || plan.any (fun unit => overlap bound (Reap.names (get unit "tasks"))) then
    return false
  let child ← stateOf ((consumed.splitOn ",").getLastD "")
  let asked := get child "inputs"
  return get child "workflow_id" == .str "decompose" && get child "status" == .str "completed"
    && get asked "parent_run" == get state "run_id" && get asked "feature_directory" == .str feature
    && (text (get asked "task_ids")).splitOn "," == bound
    && get (get (get (get child "step_results") "plan-decomposition") "output") "choice" == .str "decomposed"

def nativeCheckpoint (step : Json) : Bool :=
  let id := text (get step "id")
  get step "type" == .str "shell" && (["git-commit", "git-push"].any fun name =>
    id == name || id.startsWith (name ++ "-"))

partial def graphHasNativeGitSteps : Json → Bool
  | .arr items => items.toList.any graphHasNativeGitSteps
  | .obj fields =>
    let step := Json.obj fields
    nativeCheckpoint step || ["steps","then","else"].any (fun key => graphHasNativeGitSteps (get step key))
  | _ => false

def nativeSteps (frozen : System.FilePath) : IO Bool := do
  let graph ← Native.document frozen
  let steps ← IO.ofExcept (graph.getObjValAs? Json "steps" >>= Json.getArr?)
  return graphHasNativeGitSteps (.arr steps)

def requireMainPreflight (run attempted : String) : IO Unit := do
  let branch := strip (← quietly ["symbolic-ref", "--short", "HEAD"]).stdout
  if branch == "main" || (← destination).isNone then return
  let frozen := runs / run / "workflow.yml"
  if !(← isFile frozen) then
    throw (IO.userError
      s!"Refused {attempted}: native-main preflight cannot verify the frozen graph of {run} (missing {frozen}).")
  if ← nativeSteps frozen then
    let found := if branch.isEmpty then "detached HEAD" else branch
    throw (IO.userError s!"Refused {attempted}: native-main preflight requires HEAD on main (found {found}).")

def exactScope (identity : String) : Option String :=
  match identity.splitOn ":" with
  | [place, scope] =>
    match place.splitOn "/" with
    | ["specs", name] =>
      if !name.isEmpty && (scope.splitOn ",").all taskId then some scope else none
    | _ => none
  | _ => none

def returnedRoute (run path : String) : String :=
  s!"Correct landed work as a returned unit: insert its new tasks in {path} before the first unfinished unit, "
    ++ s!"then: speckit-flow bind {run}"

structure Clock where
  bound : Int
  paused : Int
  stopped : Option (Int × String)
  deriving BEq

def Clock.used (c : Clock) (now : Int) : Int :=
  (c.stopped.map Prod.fst).getD now - c.bound - c.paused

def Clock.usageAt (c : Clock) (commit : Int) : Int :=
  let finish := min commit ((c.stopped.map Prod.fst).getD commit)
  max 0 (finish - c.bound - c.paused)

theorem Clock.usage_active (c : Clock) (t : Int) (h : c.stopped = none) :
    c.usageAt t = max 0 (c.used t) := by
  simp [usageAt, used, h]

theorem Clock.usage_stopped (c : Clock) (t since : Int) (byWhom : String)
    (h : c.stopped = some (since, byWhom)) (before : since ≤ t) :
    c.usageAt t = max 0 (c.used since) := by
  simp [usageAt, used, h, Int.min_eq_right before]

def Clock.stop (c : Clock) (now : Int) (reason : String) : Clock :=
  { c with stopped := some ((c.stopped.map Prod.fst).getD now, reason) }

def Clock.go (c : Clock) (now : Int) : Clock :=
  { c with stopped := none, paused := c.paused + (now - (c.stopped.map Prod.fst).getD now) }

theorem Clock.frozen (c : Clock) (a b : Int) (h : c.stopped.isSome) : c.used a = c.used b := by
  cases e : c.stopped <;> simp [used, e] at *

theorem Clock.continuous (c : Clock) (now : Int) (reason : String) :
    (c.stop now reason).used now = c.used now ∧ (c.go now).used now = c.used now := by
  simp [used, stop, go]
  omega

def Clock.transition (c : Clock) (now last : Int) (action : String) : Option Clock :=
  if action = "block" then some (c.stop now "blocked")
  else match c.stopped with
  | some (since, reason) =>
    if reason = "blocked" then
      if action = "unblock" then some (c.go now) else none
    else if last > since then some (c.go last) else none
  | none => if now - last ≥ 3600000 then some (c.stop last "idle") else none

def Clock.idleSince (c : Clock) : Option Int :=
  match c.stopped with
  | some (since, reason) => if reason = "idle" then some since else none
  | none => none

theorem Clock.idle_visible (c : Clock) (t : Int) :
    c.idleSince = some t ↔ c.stopped = some (t, "idle") := by
  unfold idleSince
  split
  · rename_i since reason h
    by_cases e : reason = "idle" <;> simp [e, h]
  · simp_all

theorem Clock.idle_threshold (c : Clock) (now last : Int) (h : c.stopped = none) :
    (c.transition now last "").isSome = true ↔ now - last ≥ 3600000 := by
  by_cases e : now - last ≥ 3600000 <;> simp [transition, h, e]

theorem Clock.idle_resume (c : Clock) (now last since : Int) (action : String)
    (h : c.stopped = some (since, "idle")) (a : action ≠ "block") :
    c.transition now last action = (if last > since then some (c.go last) else none) ∧
    (c.go last).stopped = none ∧ (c.go last).paused = c.paused + (last - since) := by
  simp [transition, go, a, h]

theorem Clock.block_start (c : Clock) (now last since : Int) (reason : String)
    (h : c.stopped = some (since, reason)) :
    (c.transition now last "block").bind Clock.stopped = some (since, "blocked") := by
  simp [transition, stop, h]

theorem Clock.block_resume (c : Clock) (now last since : Int) (action : String)
    (h : c.stopped = some (since, "blocked")) (a : action ≠ "block") :
    c.transition now last action = (if action = "unblock" then some (c.go now) else none) := by
  simp [transition, a, h]

def Clock.millis (n : Json) (scale : Int := 1000) : Int :=
  match n with
  | .num ⟨v, p⟩ => (v * scale + 10 ^ p / 2) / 10 ^ p
  | _ => 0

def Clock.read (budget : Json) : Clock :=
  let pause := get budget "stopped"
  ⟨millis (get budget "bound_at"), millis (get budget "paused"),
    if truthy pause then some (millis (get pause "since"), text (get pause "by")) else none⟩

def Clock.totalMillis (budget : Json) (now : Int) : Int :=
  (Clock.read budget).used now + millis (get budget "earlier_hours") 3600000

def Clock.tenths (duration : Int) : Int := (duration + 180000) / 360000

def hoursSince (binding : Json) : IO JsonNumber := do
  let used := (Clock.read (get binding "budget")).used (← Reap.clock)
  return ⟨(used * 1000000000 + 1800000) / 3600000, 9⟩

def earlierHours (run : String) (tasks : List String) : IO JsonNumber := do
  let mut sum : Int := 0
  for event in ← jsonLines (runs / run / "log.jsonl") do
    if get event "event" == .str "unit_released" && sameSet (Reap.names (get event "tasks")) tasks then
      sum := sum + Clock.millis (get event "used_hours") 1000000000
  return ⟨sum, 9⟩

def parts (output : String) : List String := (output.splitOn "\x00").filter (· != "")

def visible (argv : List String) (env : Array (String × Option String) := #[]) (input : String := "") : IO Unit := do
  let child ← IO.Process.spawn { cmd := "sh", args := (["-c", "exec \"$@\" 1>&2", "sh"] ++ argv).toArray, env := env, stdin := .piped }
  let (handle, child) ← child.takeStdin
  handle.putStr input
  handle.flush
  let code ← child.wait
  if code != 0 then
    let line := " ".intercalate argv
    throw (IO.userError s!"{line} returned exit status {code}")

def prepareSteps : List String :=
  ["prepare-focused", "prepare-focused-reproduce", "prepare-focused-intake", "prepare-focused-isolate"]

def deliveringSteps : List String := ["execute", "git-commit-execute"] ++ prepareSteps

theorem preparation_delivers : prepareSteps.all deliveringSteps.contains = true := by decide

def declaresPreparation (justfile : String) : Bool :=
  (justfile.splitOn "\n").any fun line =>
    match after "_prepare-test" line with
    | some rest => (rest.toList.dropWhile space).head? == some ':'
    | none => false

def prepareFocused : IO UInt32 := do
  let run ← setting "SPECKIT_PREPARE_RUN"
  if !currentRun run then throw (IO.userError "Request focused preparation from the native gate.")
  let directory := runs / run
  let state ← stateOf run
  let steps := (text (get state "current_step_id")).splitOn ":"
  if get state "run_id" != .str run || !["owner-sdd", "systemic-investigation"].contains (text (get state "workflow_id"))
      || get state "status" != .str "running" || !overlap prepareSteps steps then
    throw (IO.userError "Focused preparation belongs to a running native focused-preparation step.")
  let claim ← runContext run state
  let attempted := "focused preparation for " ++ run
  let mut scope : List (String × Json) := []
  let mut command := ["just", "_prepare-test"]
  if claim.workflow == "owner-sdd" && taskRoutes.contains (text (route state)) then
    let file := directory / "binding.json"
    if !(← isFile file) then throw (IO.userError "Bind the planned unit before requesting focused preparation.")
    let binding ← IO.ofExcept (Json.parse (← IO.FS.readFile file))
    let feature := text (get binding "feature")
    let tasks := Reap.names (get binding "tasks")
    discard <| requireCommission false { claim with feature := some feature, tasks := unitScope binding } attempted
    let plan ← IO.ofExcept (planned (← git ["show", "HEAD:" ++ feature ++ "/plan.json"]))
    let unit := plan.find? fun unit => unit.name == text (get binding "unit") && unit.tasks == tasks
    let some recipe := (unit.bind (·.preparation)).bind filled
      | throw (IO.userError "The bound unit has no committed focused preparation declaration.")
    command ← IO.ofExcept (Reap.words recipe)
    let named := command.getD 1 ""
    if command.length < 2 || command.head? != some "just" || named.startsWith "-" || named.contains '=' then
      throw (IO.userError "Focused preparation must name a planned just recipe and its arguments.")
    scope := [("unit", get binding "unit"), ("tasks", get binding "tasks")]
  else
    if implementation.contains claim.workflow then discard <| requireCommission false claim attempted
    if !declaresPreparation (← git ["show", "HEAD:justfile"]) then
      throw (IO.userError "The committed justfile defines no private _prepare-test recipe for focused preparation.")
  let start ← IO.monoMsNow
  let child ← IO.Process.spawn { cmd := "timeout", args := (["--kill-after=5s", "300s"] ++ command).toArray, stdout := .piped, stderr := .piped }
  let out ← IO.asTask child.stdout.readBinToEnd Task.Priority.dedicated
  let err ← IO.asTask child.stderr.readBinToEnd Task.Priority.dedicated
  let code ← child.wait
  let elapsed := (← IO.monoMsNow) - start
  let evidence := Json.mkObj (scope ++ [("command", toJson command), ("elapsed_seconds", .num ⟨Int.ofNat elapsed, 3⟩),
    ("exit_code", toJson code.toNat), ("stdout", .str (Driver.lossy (← IO.ofExcept out.get))),
    ("stderr", .str (Driver.lossy (← IO.ofExcept err.get)))])
  let log ← IO.FS.Handle.mk (directory / "focused-preparation.jsonl") .append
  log.putStr (dumps evidence ++ "\n")
  log.flush
  IO.println (dumps evidence)
  return code

def absolute (path : String) : IO String := do
  if path.startsWith "/" then return path
  return (← IO.currentDir).toString ++ "/" ++ path

private def Clock.fixedTerms (budget : Json) : List (String × Json) :=
  (entries budget).filter fun (key, _) => key != "stopped" && key != "paused"

private def leaseIdentity (binding : Json) : Json :=
  match get binding "budget" with
  | .obj _ => binding.setObjVal! "budget" (Json.mkObj (Clock.fixedTerms (get binding "budget")))
  | _ => binding

private def sameReturnedLease (issued observed : Json) : Bool :=
  leaseIdentity issued == leaseIdentity observed

private def leaseTrial (clock : List (String × Json)) : Json :=
  Json.mkObj [("returned", .str "plan"), ("unit", .str "U14"), ("budget", Json.mkObj
    ([("hours", toJson 1), ("bound_at", toJson 100), ("earlier_hours", toJson 2)] ++ clock))]

#guard sameReturnedLease (leaseTrial []) (leaseTrial [("paused", toJson 10)])
#guard sameReturnedLease (leaseTrial []) (leaseTrial [("paused", toJson 0),
  ("stopped", Json.mkObj [("by", .str "blocked"), ("since", toJson 120)])])
#guard !sameReturnedLease (leaseTrial []) ((leaseTrial []).setObjVal! "returned" (.str "other"))
#guard !sameReturnedLease (leaseTrial []) (leaseTrial [("hours", toJson 3)])
#guard !sameReturnedLease (leaseTrial []) (leaseTrial [("bound_at", toJson 120)])
#guard !sameReturnedLease (leaseTrial []) (leaseTrial [("earlier_hours", toJson 4)])
#guard !sameReturnedLease (leaseTrial []) ((leaseTrial []).setObjVal! "unit" (.str "U15"))
#guard !sameReturnedLease (leaseTrial []) (leaseTrial [("trailer_required", .bool true)])

def leaseCurrent (run : String) (binding : Json) : IO Bool := do
  let active ← OpenMath.Plan.queryActiveRuns ((← originSlug).getD "")
  return active.any fun row =>
    get row "run_id" == get binding "workflow_run_id" && get row "unit" == get binding "unit" &&
    get row "feature" == get binding "feature" && get row "holder" == .str ("speckit-flow:" ++ run) &&
    (!Reap.has (get row "binding") "returned" && !Reap.has binding "returned" ||
      sameReturnedLease (get row "binding") binding)

def checkUnit (run : String) (binding : Json) (listing : List String) (before : String) (change : List String)
    (afterTasks subject correction : String) : IO (Option String × List (String × List Json)) := do
  let path := bindingPlan binding
  let head ← git ["show", before ++ ":" ++ path]
  if !(← leaseCurrent run binding) then return (some "The bound lease is no longer active.", [])
  if Reap.has binding "returned" then
    unless (← git ["rev-parse", before]) == text (get binding "base_sha") &&
        get binding "returned" == .str (← sha256 afterTasks) &&
        (← IO.ofExcept (units afterTasks)).contains (unbound binding) &&
        (before != "HEAD" || listing.contains path) do
      throw (IO.userError s!"{subject} must deliver the exact leased plan revision")
  else
    unless afterTasks == head && (← IO.ofExcept (units head)).contains (unbound binding) do
      throw (IO.userError s!"{subject} must preserve the committed plan and bound unit")
  if let some wait ← prerequisiteWait run binding before afterTasks then return (some wait, [])
  if listing.any fun name => planPath name && name != path then
    throw (IO.userError s!"The unit can change only its own plan {path}.")
  let changed := outputLines (← git (["diff"] ++ change ++ ["--name-only", "--no-renames"]))
  for name in listing do
    if !changed.contains name then
      throw (IO.userError s!"{name} is listed in commit-paths.json and has no staged change.")
  let own ← changedMatching change (Reap.names (get binding "paths"))
  let pending ← pendingIds path head
  let mut owners : List (String × List Json) := listing.map fun name => (name, [])
  for unit in ← IO.ofExcept (units afterTasks) do
    let touched ← changedMatching change (Reap.names (get unit "paths"))
    owners := owners.map fun (name, found) => if touched.contains name then (name, found ++ [unit]) else (name, found)
  for (name, found) in owners do
    if !own.contains name && !found.isEmpty && found.all fun unit => overlap pending (Reap.names (get unit "tasks")) then
      let holders := ", ".intercalate (found.map fun unit => text (get unit "unit"))
      throw (IO.userError s!"{name} belongs to unit {holders}, which has not landed. {correction}")
  return (none, owners)

structure Staged where
  paths : List String
  undeclared : List String
  waiting : Option String

def messageOf (path : System.FilePath) : IO String := do
  if !(← isFile path) then return ""
  let data ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
  return strip (← IO.ofExcept (data.getObjValAs? String "message"))

def pathList (path : System.FilePath) : IO (List String) := do
  let paths ← IO.ofExcept (Json.parse (← IO.FS.readFile path) >>= fromJson? (α := List String))
  if paths.isEmpty || paths.eraseDups != paths || paths.any fun name =>
      name.isEmpty || name.contains '\x00' || name.startsWith "/" ||
      (name.splitOn "/").any (fun part => ["", ".", "..", ".git"].contains part) then
    throw (IO.userError s!"Expected a nonempty array of distinct repository paths in {path}")
  return paths.mergeSort (· ≤ ·)

def unitPaths (run : String) (binding : Json) : IO Staged := do
  let listing := runs / run / "commit-paths.json"
  let message := runs / run / "commit-message.json"
  if (← messageOf message).isEmpty then
    throw (IO.userError s!"Write the commit message of the bound unit in {message}, then: speckit-flow resume {run}")
  if !(← isFile listing) then
    let unit := text (get binding "unit")
    throw (IO.userError
      s!"Write the files of unit {unit}, as a JSON array in {listing}, then: speckit-flow resume {run}")
  let named ← pathList listing
  let path := bindingPlan binding
  let (waiting, owners) ← checkUnit run binding named "HEAD" ["--cached"] (← git ["show", ":" ++ path])
    ("The staged " ++ path) "Remove it from commit-paths.json and unstage it."
  return { paths := named, undeclared := (owners.filter (·.2.isEmpty)).map (·.1), waiting }

def commitIndex (message : String) (index : Option String := none) (extra : Array (String × Option String) := #[]) :
    IO Json := do
  let env : Array (String × Option String) := match index with
    | some path => #[("GIT_INDEX_FILE", some path)]
    | none => #[]
  let parent ← git ["rev-parse", "HEAD"]
  let before ← git ["write-tree"] none env
  let file ← git ["rev-parse", "--path-format=absolute", "--git-path", "speckit-unit-message"]
  IO.FS.writeFile file message
  let done ← (visible ["git", "commit", "-F", file] ((env ++ extra).push ("SPECKIT_COMMIT_MESSAGE_FILE", some file))).toBaseIO
  if ← System.FilePath.pathExists file then IO.FS.removeFile file
  if let .error problem := done then throw problem
  let tree ← git ["write-tree"] none env
  let revision ← git ["rev-parse", "HEAD"]
  if (← git ["show", "-s", "--format=%T", revision]) != tree || (← git ["show", "-s", "--format=%P", revision]) != parent then
    throw (IO.userError "The committed tree or parent changed during the operation.")
  if tree != before then
    let diff := ["diff", "--name-only", "--no-renames", "-z"]
    let submitted := parts (← git (diff ++ ["--diff-filter=AM", parent, before]))
    let rewritten := parts (← git (diff ++ [before, tree]))
    if !rewritten.all submitted.contains || !(← git (diff ++ ["--diff-filter=m", before, tree])).isEmpty then
      throw (IO.userError "A commit hook changed more than the submitted files.")
    if index.isSome then discard <| git ["read-tree", "-i", "-m", before, tree]
  return Json.mkObj [("commit", .str revision), ("tree", .str tree), ("parent", .str parent)]

partial def paired : List String → List (String × String)
  | record :: path :: rest => (record, path) :: paired rest
  | _ => []

def commitPaths (message : String) (paths : List String) (validate : Option String := none)
    (extra : Array (String × Option String) := #[]) : IO Json := do
  let index ← absolute (← git ["rev-parse", "--git-path", "speckit-unit-index"])
  let env : Array (String × Option String) := #[("GIT_INDEX_FILE", some index)]
  let raw := (← git (["diff", "--cached", "--raw", "--no-abbrev", "--no-renames", "-z", "--"] ++ paths)).splitOn "\x00"
  let entries := "".intercalate ((paired raw).map fun (record, path) =>
    let fields := (Driver.squeezed record).splitOn " "
    fields.getD 1 "" ++ " " ++ fields.getD 3 "" ++ "\t" ++ path ++ "\n")
  let work : IO Json := do
    discard <| git ["read-tree", "HEAD"] none env
    discard <| git ["update-index", "--index-info"] (some entries) env
    if let some run := validate then
      discard <| validatePlan run (← git ["write-tree"] none env)
    commitIndex message (some index) extra
  let done ← work.toBaseIO
  if ← System.FilePath.pathExists index then IO.FS.removeFile index
  IO.ofExcept done

def timing : String := "records/timing"

def publishTiming (extra : Array (String × Option String) := #[]) : IO (List String) := do
  visible ["ai-review-ci", "timing-publish", "."] extra
  let published := parts (← git ["ls-tree", "-r", "-z", "--name-only", "HEAD", "--", timing])
  let mut records : List String := []
  if ← System.FilePath.isDir timing then
    for path in ← System.FilePath.walkDir timing do
      let name := path.fileName.getD ""
      if name.endsWith ".jsonl" && !name.startsWith "." && (← isFile path) && !published.contains path.toString then
        records := records ++ [path.toString]
  let sorted := records.mergeSort fun a b => !decide (b < a)
  if !sorted.isEmpty then discard <| git (["add", "-f", "--"] ++ sorted)
  return sorted

def removeIfPresent (path : System.FilePath) : IO Unit := do
  if ← path.pathExists then IO.FS.removeFile path

def ancestor (older newer : String) : IO Bool := do
  let done ← quietly ["merge-base", "--is-ancestor", older, newer]
  return done.exitCode == 0

def settle (path : System.FilePath) (content : String) : IO Unit := do
  let draft := System.FilePath.mk (path.toString ++ ".new")
  IO.FS.writeFile draft content
  IO.FS.rename draft path

private def statusPaths : List String → List String
  | [] => []
  | line :: rest =>
    let path := (line.drop 3).toString
    if (line.take 2).any (fun ch => ch == 'R' || ch == 'C') then
      match rest with
      | old :: tail => path :: old :: statusPaths tail
      | [] => [path]
    else path :: statusPaths rest

def lastActivity (run : String) (bound : Int) : IO Int := do
  let dir := runs / run
  let status ← quietly ["--no-optional-locks", "status", "--porcelain", "-z", "--untracked-files=all"]
  if status.exitCode != 0 then throw (IO.userError status.stderr)
  let index := System.FilePath.mk (← git ["rev-parse", "--git-path", "index"])
  let mut last := bound
  for path in [dir / "state.json", dir / "commit-message.json", dir / "commit-paths.json", index] ++
      (statusPaths (parts status.stdout)).map System.FilePath.mk do
    if let .ok data ← path.symlinkMetadata.toBaseIO then
      last := max last (data.modified.sec * 1000 + data.modified.nsec.toNat / 1000000)
  return last

def Clock.save (path : System.FilePath) (binding : Json) (c : Clock) : IO Unit := do
  let other := Clock.fixedTerms (get binding "budget")
  let pause := match c.stopped with
    | none => []
    | some (since, reason) => [("stopped", Json.mkObj [("since", .num ⟨since, 3⟩), ("by", .str reason)])]
  let budget := Json.mkObj (other ++ [("paused", .num ⟨c.paused, 3⟩)] ++ pause)
  settle path (dumps (binding.mergeObj (Json.mkObj [("budget", budget)])) ++ "\n")

def Clock.observe (run : String) (action : String := "") : IO Unit := do
  let path := runs / run / "binding.json"
  let some binding ← load path | return
  let budget := get binding "budget"
  if !truthy budget then return
  let c := Clock.read budget
  let now ← Reap.clock
  let last ← if action == "block" || c.stopped.map Prod.snd == some "blocked" then pure c.bound
    else lastActivity run c.bound
  if let some next := c.transition now last action then next.save path binding

private def budgetLine (budget : Json) (tenths : Int) : Option String := do
  let .num ⟨limit, places⟩ := get budget "hours" | none
  let planned := Hours.shown ⟨limit.toNat, places⟩
  return s!"Spec-Kit-Budget: {text (get budget "milestone")} {tenths / 10}.{tenths % 10}h/{planned}h"

def budgetTrailer (budget : Json) (now : Int) : Option String :=
  budgetLine budget (Clock.tenths (Clock.totalMillis budget now))

private def landedHours (binding revision : Json) : IO (List (String × Json)) := do
  let budget := get binding "budget"
  if !truthy budget then return []
  let value ← git ["show", "-s", "--format=%(trailers:key=Spec-Kit-Budget,valueonly)", text revision]
  if value.isEmpty then
    if get budget "trailer_required" == .bool true then
      throw (IO.userError "Missing Spec-Kit-Budget: use the budget_trailer from speckit-flow next.")
    let stamp ← git ["show", "-s", "--format=%ct", text revision]
    let some seconds := stamp.toInt? | throw (IO.userError s!"Invalid commit time: {stamp}")
    let elapsed := (Clock.read budget).usageAt (seconds * 1000)
    let used := Clock.tenths (elapsed + Clock.millis (get budget "earlier_hours") 3600000)
    return [("milestone", get budget "milestone"), ("used_hours", .num ⟨used, 1⟩),
      ("budget_hours", get budget "hours")]
  let [milestone, fraction] := value.splitOn " " | throw (IO.userError s!"Invalid budget trailer: {value}")
  let [used, planned] := fraction.splitOn "h/" | throw (IO.userError s!"Invalid budget hours: {value}")
  let hours ← IO.ofExcept (Json.parse used)
  let some limit := trailerHours planned | throw (IO.userError s!"Invalid budget: {planned}")
  let tenths := Clock.millis hours 10
  if tenths < 0 || budgetLine budget tenths != some ("Spec-Kit-Budget: " ++ value) then
    throw (IO.userError s!"Spec-Kit-Budget: {value} does not match the bound unit.")
  return [("milestone", .str milestone), ("used_hours", hours), ("budget_hours", limit.json)]

def completedCommits (run : String) : IO Nat := do
  return ((← jsonLines (runs / run / "log.jsonl")).filter fun event =>
    get event "event" == .str "step_completed" && get event "step_id" == .str "git-commit-execute"
      && get event "status" == .str "completed").length

structure Payload where
  binding : Json := .null
  result : Json := .null
  event : Json := .null

def performWrites (run : String) (commit : IO Json) (writes : List UnitLife.Write) (initial : Payload) :
    IO Payload := do
  let directory := runs / run
  let mut payload := initial
  for write in writes do
    match write with
    | .commit => payload := { payload with result := ← commit }
    | .ledger =>
      let revision := get payload.result "commit"
      let wfRunId := text (get payload.binding "workflow_run_id")
      if !((← landedUnits run).any fun row => get row "sha" == revision) then
        let hours ← landedHours payload.binding revision
        let ledger ← IO.FS.Handle.mk (directory / "units.jsonl") .append
        let scope := if Reap.has payload.binding "derived_scope" then
          [("derived_scope", get payload.binding "derived_scope")] else []
        ledger.putStr (dumps (Json.mkObj ([("unit", get payload.binding "unit"), ("tasks", get payload.binding "tasks"),
          ("sha", revision), ("completed_commits", toJson (← completedCommits run))] ++ scope
          ++ hours)) ++ "\n")
        ledger.flush
      OpenMath.Plan.completeRunInStore wfRunId (text revision)
    | .event =>
      let stamp ← Driver.moment "+%Y-%m-%dT%H:%M:%S+00:00" #["-u"]
      let log ← IO.FS.Handle.mk (directory / "log.jsonl") .append
      log.putStr (dumps (payload.event.mergeObj (Json.mkObj [("timestamp", .str stamp)])) ++ "\n")
      log.flush
    | .binding => settle (directory / "binding.json") (dumps payload.binding ++ "\n")
    | .unbind => removeIfPresent (directory / "binding.json")
    | .clear =>
      removeIfPresent (directory / "commit-paths.json")
      removeIfPresent (directory / "commit-message.json")
  return payload

def landedCommit (binding : Json) : IO (Option Plan.Execution) := do
  let base := text (get binding "base_sha")
  let feature := text (get binding "feature")
  let unit := text (get binding "unit")
  let bound := Reap.names (get binding "tasks")
  return (← Plan.executions "." (base ++ "..HEAD")).find? fun receipt =>
    receipt.feature == feature && receipt.unit == unit && receipt.tasks == bound

def commitRecord (revision : String) (fields : List (String × Json)) : IO Json := do
  return Json.mkObj ([("commit", .str revision), ("tree", .str (← git ["rev-parse", revision ++ "^{tree}"])),
    ("parent", .str (← git ["rev-parse", revision ++ "^"]))] ++ fields)

def landedResult (run : String) (binding : Json) (revision : String) : IO Json := do
  let path := bindingPlan binding
  let parent ← git ["rev-parse", revision ++ "^"]
  let after ← git ["show", revision ++ ":" ++ path]
  let listing := (outputLines (← git ["diff", parent, revision, "--name-only", "--no-renames"])).filter fun name =>
    name != path && !name.startsWith (timing ++ "/")
  let (waiting, owners) ← checkUnit run binding listing parent [parent, revision]
    after s!"{path} in commit {revision}"
    s!"Revert commit {revision}, commit the unit without that file, then: speckit-flow resume {run}"
  if let some reason := waiting then
    throw (IO.userError s!"{reason} Revert commit {revision}, then: speckit-flow resume {run}")
  commitRecord revision [("unit", get binding "unit"), ("tasks", get binding "tasks"),
    ("undeclared", toJson ((owners.filter (·.2.isEmpty)).map (·.1)))]

def commitUnit (run step : String) (binding : Json) (staged : Staged)
    (extra : Array (String × Option String) := #[]) : IO Json := do
  let message ← messageOf (runs / run / "commit-message.json")
  let bound := ", ".intercalate (Reap.names (get binding "tasks"))
  let trailers := ["Spec-Kit-Run: " ++ run, "Spec-Kit-Step: " ++ step, "Spec-Kit-Tasks: " ++ bound]
    ++ (budgetTrailer (get binding "budget") (← Reap.clock)).toList
    ++ ["Spec-Kit-Feature: " ++ text (get binding "feature"), "Spec-Kit-Unit: " ++ text (get binding "unit")]
    ++ (if staged.undeclared.isEmpty then [] else ["Spec-Kit-Undeclared: " ++ ", ".intercalate staged.undeclared])
  let result ← commitPaths (message ++ "\n\n" ++ "\n".intercalate trailers ++ "\n")
    (staged.paths ++ (← publishTiming extra)) none extra
  return result.mergeObj (Json.mkObj [("unit", get binding "unit"), ("tasks", get binding "tasks")])

def hex40 (value : String) : Bool := value.length == 40 && value.all lowerHex

def automaticMerge (source remote : String) : IO (String × List String × String) := do
  let merged ← quietly ["merge-tree", "--write-tree", "--name-only", source, remote]
  let listing := lines merged.stdout
  if merged.exitCode == 0 then return (listing.headD "", [], merged.stdout)
  if merged.exitCode != 1 then throw (IO.userError merged.stdout)
  let conflicts := (listing.drop 1).takeWhile (· != "")
  if conflicts.isEmpty then
    throw (IO.userError s!"The conflict at {source} and {remote} has no conflicted path records.")
  return (listing.headD "", (unique conflicts).mergeSort fun a b => !decide (b < a), merged.stdout)

def resolvedTree (head automatic : String) (conflicts : List String) : IO String := do
  let unmerged ← git ["ls-files", "--unmerged"]
  if !unmerged.isEmpty then
    throw (IO.userError s!"The conflict resolution has unresolved index entries: {unmerged}")
  let staged := (unique (parts (← git ["diff", "--cached", "--name-only", "--no-renames", "-z", head, "--"]))).mergeSort
    fun a b => !decide (b < a)
  if !sameSet staged conflicts then
    throw (IO.userError <| s!"Staged paths {quoted staged} do not resolve exactly {quoted conflicts}. "
      ++ "Stage exactly the conflict paths, with the content of both versions, then resume the run.")
  let unstaged := (unique (parts (← git (["diff", "--name-only", "--no-renames", "-z", "--"] ++ conflicts)))).mergeSort
    fun a b => !decide (b < a)
  if !unstaged.isEmpty then
    throw (IO.userError s!"Conflict paths have further unstaged edits: {quoted unstaged}")
  let index ← git ["rev-parse", "--path-format=absolute", "--git-path", "speckit-conflict-index"]
  let env : Array (String × Option String) := #[("GIT_INDEX_FILE", some index)]
  let mut entries : List (String × String) := []
  for row in parts (← git (["ls-files", "--stage", "-z", "--"] ++ conflicts)) do
    match row.splitOn "\t" with
    | record :: rest@(_ :: _) =>
      match (Driver.squeezed record).splitOn " " with
      | [mode, oid, "0"] => entries := entries ++ [("\t".intercalate rest, mode ++ " " ++ oid)]
      | _ => throw (IO.userError s!"Unresolved index entry: {row}")
    | _ => throw (IO.userError s!"Unresolved index entry: {row}")
  let absent := "0 " ++ String.ofList (List.replicate 40 '0')
  let updates := conflicts.map fun path => ((entries.lookup path).getD absent) ++ "\t" ++ path
  let work : IO String := do
    discard <| git ["read-tree", automatic] none env
    discard <| git ["update-index", "--index-info"] (some ("\n".intercalate updates ++ "\n")) env
    git ["write-tree"] none env
  let done ← work.toBaseIO
  if ← System.FilePath.pathExists index then IO.FS.removeFile index
  IO.ofExcept done

def advanceToMerge (head merged : String) : IO Unit := do
  visible ["git", "read-tree", "-m", "-u", head, merged]
  discard <| git ["update-ref", "-m", "speckit: merge remote main", "refs/heads/main", merged, head]

def mergeStep := "merge-remote-main"

def mergeCommit (tree head remote : String) : IO String :=
  git ["commit-tree", tree, "-p", head, "-p", remote, "-m", "Merge remote main", "-m", "Spec-Kit-Step: " ++ mergeStep]

def recordedTree (record : Json) (automatic : String) : String :=
  if Reap.has record "tree" then text (get record "tree") else automatic

partial def followed (replaced : List Json) (commit : Json) : Json :=
  match replaced.find? fun row => get row "replaced" == commit with
  | some row => followed (replaced.filter fun other => get other "replaced" != commit) (get row "commit")
  | none => commit

def recordedUnit (run step : String) (state : Json) : IO (Option String) := do
  let landed ← landedUnits run
  if step == "git-push-execute" then
    if let some last := landed.getLast? then return some (text (get last "sha"))
  let output := get (get (get state "step_results") (step.replace "git-push-" "git-commit-")) "output"
  let printed := (lines (text (get output "stdout"))).filter fun line => !(strip line).isEmpty
  let some last := printed.getLast? | return none
  let replaced ← jsonLines (runs / run / "replaced-units.jsonl")
  match followed replaced (get (← IO.ofExcept (Json.parse last)) "commit") with
  | .str commit => return some commit
  | _ => return none

def releaseBase (run : String) (binding : Option Json) : IO String := do
  if let some bound := binding then return text (get bound "base_sha")
  let replaced ← jsonLines (runs / run / "replaced-units.jsonl")
  if let some last := (← landedUnits run).getLast? then
    if let .str sha := followed replaced (get last "sha") then return sha
  throw (IO.userError
    s!"Run {run} has no bound or landed unit to release. Run speckit-flow bind {run}, then speckit-flow resume {run}.")

def restOf (run : String) (state : Json) : IO (UnitLife.Rest × String) := do
  let path ← taskList run state none
  let committed ← git ["show", "HEAD:" ++ path]
  let assigned := listed (text (get (get state "inputs") "task_ids"))
  let left := (← pendingIds path committed).filter fun task => assigned.isEmpty || assigned.contains task
  if !left.isEmpty then
    return (.ready, s!"No unit is bound. Run speckit-flow bind {run}, then speckit-flow resume {run}.")
  if (← isFile (runs / run / "commit-paths.json")) || (← isFile (runs / run / "commit-message.json")) then
    return (.stray, s!"Run {run} has a commit to make and no bound unit. {returnedRoute run path}")
  if strip (← IO.FS.readFile path) != committed then
    return (.ready, s!"{path} differs from HEAD and no unit is bound. Next: speckit-flow bind {run}")
  return (.done, "")

def returnedUnchanged (run : String) (state : Json) : IO Bool := do
  if ← isFile (runs / run / "binding.json") then return false
  let (rest, reason) ← restOf run state
  if rest == .stray || (rest == .ready && !reason.startsWith "No unit") then throw (IO.userError reason)
  return rest == .done

def releasedRevision (run : String) (binding : Option Json) : IO (Option String) := do
  let mut found : Option String := none
  for event in ← jsonLines (runs / run / "log.jsonl") do
    if get event "event" == .str "unit_released" then found := some (text (get event "plan_revision"))
    else if get event "event" == .str "step_completed" && get event "step_id" == .str "git-commit-execute"
        && get event "status" == .str "completed" then found := none
  let some revision := found | return none
  let some bound := binding | return some revision
  let base := text (get bound "base_sha")
  return if revision != base && (← ancestor base revision) then some revision else none

structure Seen where
  life : UnitLife.State
  binding : Option Json := none
  staged : Option Staged := none
  result : Json := .null
  revision : Option String := none
  reason : String := ""
  unrestored : String := ""

def planOf (state binding : Json) : IO UnitLife.Plan := do
  let feature := text (get binding "feature")
  let path := bindingPlan binding
  let committed ← git ["show", "HEAD:" ++ path]
  let present ← IO.ofExcept (units committed)
  if present.contains (unbound binding) then
    let budget ← IO.ofExcept (plannedBudget committed (text (get binding "unit")))
    let issued := get binding "budget"
    return if (budget.lookup "token_limits") == (issued.getObjVal? "token_limits").toOption &&
        budget.all (fun (key, value) => get issued key == value) then .listed else .revised
  if Reap.has binding "returned" then return .revised
  return if ← replacedByDecomposition state binding feature present then .split else .replaced

def unrestored (binding : Json) : IO (Option String) := do
  let path := bindingPlan binding
  let unit := text (get binding "unit")
  if (← quietly ["diff", "--quiet", "HEAD", "--", path]).exitCode != 0
      || (← quietly ["diff", "--cached", "--quiet", "--", path]).exitCode != 0 then
    return some s!"{path} differs from HEAD in the working tree or the index."
  let patterns := (Reap.names (get binding "paths")).map globbed
  let staged := outputLines (← git (["diff", "--cached", "--name-only", "--no-renames", "--"] ++ patterns))
  if staged.isEmpty then return none
  return some s!"There is a staged change to a path of the bound unit {unit}: {", ".intercalate staged}."

def waitingAtHead (run : String) (binding : Json) : IO (Option String) := do
  if ← leaseCurrent run binding then return none
  return some "The bound lease is no longer active."

def gateOf (state : Json) : UnitLife.Gate :=
  let steps := (text (get state "current_step_id")).splitOn ":"
  if steps.contains "git-push-execute" then .past
  else if steps.contains "git-commit-execute" then .commit
  else .execute

def observeHeld (run : String) (state binding : Json) (delivered : Bool) (life : UnitLife.State) : IO Seen := do
  let path := bindingPlan binding
  let bound := Reap.names (get binding "tasks")
  let base := text (get binding "base_sha")
  let revision ← releasedRevision run (some binding)
  let problem ← unrestored binding
  let prepared := if problem.isNone then UnitLife.Prepared.nothing else .faulty
  let life := { life with prepared, released := revision.isSome }
  let holding (plan : UnitLife.Plan) (landing : UnitLife.Landing) (reason : String) : Seen :=
    { life := { life with held := some ⟨plan, landing⟩ }, binding := some binding, revision, reason,
      unrestored := problem.getD "" }
  let unprepared (plan : UnitLife.Plan) (reason : String) : IO Seen := do
    match ← waitingAtHead run binding with
    | some waiting => return holding .blocked .absent waiting
    | none => return holding plan .absent reason
  if let some receipt ← landedCommit binding then
    let commit := receipt.sha
    if receipt.run != run then
      return holding .replaced .foreign s!"Commit {commit} delivered {", ".intercalate bound} for another run."
    match ← (landedResult run binding commit).toBaseIO with
    | .ok result => return { holding .listed .own s!"Commit {commit} is unit {text (get binding "unit")} of run {run}." with result }
    | .error problem => return holding .listed .spoiled problem.toString
  let plan ← planOf state binding
  if plan == .replaced || plan == .split then
    return holding plan .absent s!"{path} {quoted bound} is no longer ready."
  if delivered then
    return ← unprepared plan s!"No delivery receipt for {", ".intercalate bound} after {base}. Use speckit-flow resume {run}."
  match ← (unitPaths run binding).toBaseIO with
  | .error problem => return ← unprepared plan problem.toString
  | .ok staged =>
    let ready := { life with prepared := .ready }
    match staged.waiting with
    | some reason => return { holding .blocked .absent reason with staged := some staged }
    | none => return { holding plan .absent "" with life := { ready with held := some ⟨plan, .absent⟩ }, staged := some staged }

def observeFree (run : String) (state : Json) : IO Seen := do
  let landed ← landedUnits run
  let completed ← completedCommits run
  let pending := landed.getLast?.filter fun row => get row "completed_commits" == toJson completed
  let life : UnitLife.State := ⟨gateOf state, none, .nothing, .ready, pending.isSome, false, !landed.isEmpty⟩
  if let some row := pending then
    let revision := text (get row "sha")
    let named := "Spec-Kit-Undeclared: "
    let body := lines (← git ["show", "-s", "--format=%B", revision])
    let undeclared := ((body.filter (·.startsWith named)).flatMap fun line => listed (line.drop named.length).toString)
    let result ← commitRecord revision [("unit", get row "unit"), ("tasks", get row "tasks"), ("undeclared", toJson undeclared)]
    return { life, result, reason := s!"Commit {revision} is unit {text (get row "unit")} of run {run}." }
  let revision ← releasedRevision run none
  return { life := { life with released := revision.isSome }, revision }

def boundRecord (run : String) : IO (Option Json) := do
  let file := runs / run / "binding.json"
  if ← isFile file then return some (← IO.ofExcept (Json.parse (← IO.FS.readFile file)))
  let some slug ← originSlug | return none
  let leases ← OpenMath.Plan.queryActiveRuns slug
  let matching := leases.filter fun row => get row "holder" == .str ("speckit-flow:" ++ run)
  if matching.length > 1 then throw (IO.userError s!"Multiple active leases for run {run}")
  let some lease := matching.head? | return none
  let binding := get lease "binding"
  unless get binding "workflow_run_id" == get lease "run_id" && get binding "feature" == get lease "feature"
      && get binding "unit" == get lease "unit" do
    throw (IO.userError s!"Missing or inconsistent stored binding for {run}")
  settle file (dumps binding ++ "\n")
  return some binding

def observe (run : String) (state : Json) (delivered : Bool) : IO Seen := do
  let seen ← observeFree run state
  if let some binding ← boundRecord run then
    return ← observeHeld run state binding delivered { seen.life with released := false }
  if seen.life.unreported || seen.life.released then return seen
  let (rest, reason) ← restOf run state
  return { seen with life := { seen.life with rest }, reason }

def instruct (run : String) (seen : Seen) (asked act : UnitLife.Act) : String :=
  let binding := seen.binding.getD .null
  let path := bindingPlan binding
  let unit := text (get binding "unit")
  let again := if seen.life.gate == .execute then
      s!"speckit-flow next {run}, then speckit-flow advance {run} OCCURRENCE executed"
    else s!"speckit-flow resume {run}"
  let released := (if seen.life.gate == .execute then
      s!"speckit-flow next {run}, then speckit-flow advance {run} OCCURRENCE task_done" else again)
    ++ " --plan-revision SHA --authority RECORD, where SHA is the planner's commit"
    ++ (if seen.life.gate == .execute then " (executed instead of task_done when HEAD lists none of the run's tasks as open)" else "")
  match act with
  | .release => s!"{seen.reason} Release the unit: {released}."
  | .restore =>
    let after := if seen.life.released then again else released
    s!"{seen.reason} {seen.unrestored} Restore {path} to HEAD and unstage the files of the unit, then: {after}."
  | .bind => if seen.life.held.isNone then seen.reason
    else s!"{seen.reason} The split replaced it. Run speckit-flow bind {run}, then {again}."
  | .land => s!"{seen.reason} Finish its commit step: {again}."
  | .proceed => s!"Run {run} publishes the unit that it committed. Finish that first: speckit-flow resume {run}."
  | .stage => if asked == .land then seen.reason
    else
      let tasks := ", ".intercalate (Reap.names (get binding "tasks"))
      let kept := if seen.life.held.any (·.plan == .listed) then
          s!"HEAD's {path} still lists unit {unit} with its tasks {tasks} as it is bound. The planner has not replaced it."
        else s!"Unit {unit} with its tasks {tasks} is bound."
      s!"{kept} Implement it, then commit its files: {again} --path FILE --message MESSAGE."
  | _ => seen.reason

def permit (run : String) (seen : Seen) (act : UnitLife.Act) : IO UnitLife.Step :=
  match UnitLife.decide act seen.life with
  | .ok taken => return taken
  | .error refusal => throw (IO.userError (instruct run seen act refusal.next))

def landUnit (run step : String) (state : Json) (delivered : Bool) (extra : Array (String × Option String) := #[]) :
    IO Json := do
  let seen ← observe run state delivered
  let taken ← permit run seen .land
  let binding := seen.binding.getD .null
  if taken.effect == .commit || taken.effect == .finish then
    let claim ← runContext run state
    if implementation.contains claim.workflow then
      discard <| requireCommission false claim ("native Git checkpoint for " ++ run)
  let commit : IO Json := match seen.staged with
    | some staged => commitUnit run step binding staged extra
    | none => throw (IO.userError "The unit has no checked index to commit.")
  let done ← performWrites run commit taken.writes { binding, result := seen.result }
  if taken.effect == .pass then
    return Json.mkObj (("commit", Json.null) :: (seen.revision.toList.map fun revision => ("plan_revision", Json.str revision)))
  return done.result

def releaseUnit (run revision authority : String) : IO (UnitLife.Step × Json) := do
  if (strip authority).isEmpty then
    throw (IO.userError "The planning authority is empty. Name the planner's accepted record with --authority.")
  let binding ← boundRecord run
  let base ← releaseBase run binding
  let path ← match binding with
    | some bound => pure (normal (text (get bound "feature")) ++ "/plan.json")
    | none => taskList run (← stateOf run) none
  let named := s!"Planning revision {revision}"
  if !hex40 revision || (← quietly ["cat-file", "-e", revision ++ "^{commit}"]).exitCode != 0 then
    throw (IO.userError s!"{named} is not 40 hexadecimal digits that name a commit.")
  if !(← ancestor revision "HEAD") then
    throw (IO.userError s!"{named} is not on the history of HEAD. Pull the planner's commit first.")
  if revision == base || !(← ancestor base revision) then
    throw (IO.userError s!"{named} does not descend from the base {base} of the released work.")
  let changed := outputLines (← git ["diff-tree", "--root", "--no-commit-id", "--name-only", "-r", "-m", revision])
  if !changed.any (·.startsWith "specs/") then
    throw (IO.userError s!"{named} changes no planning file under specs/.")
  let replaced ← jsonLines (runs / run / "replaced-units.jsonl")
  let recorded := ((← landedUnits run).map fun row => get row "sha")
    ++ replaced.flatMap fun row => [get row "replaced", get row "commit"]
  let owners := lines (← git ["log", "-1", "--format=%(trailers:key=Spec-Kit-Run,valueonly)", revision])
  if recorded.contains (.str revision) || owners.any (strip · == run) then
    throw (IO.userError s!"{named} is a commit of this run, not the planner's correction.")
  let state ← stateOf run
  if binding.isNone && ((← quietly ["diff", "--quiet", "HEAD", "--", path]).exitCode != 0
      || (← quietly ["diff", "--cached", "--quiet", "--", path]).exitCode != 0) then
    throw (IO.userError s!"{path} differs from HEAD in the working tree or the index. Restore it to HEAD first.")
  let taken ← permit run (← observe run state (← destination).isNone) .release
  let used ← match binding with
    | some bound => if truthy (get bound "budget") then pure [("used_hours", Json.num (← hoursSince bound))] else pure []
    | none => pure []
  return (taken, Json.mkObj (used ++ [("event", .str "unit_released"), ("step_id", .str "execute"),
    ("unit", (binding.map fun bound => get bound "unit").getD (.str "")),
    ("tasks", (binding.map fun bound => get bound "tasks").getD (.arr #[])),
    ("plan_revision", .str revision), ("authority", .str authority)]))

def recordRelease (run : String) (release : UnitLife.Step × Json) : IO Unit := do
  if let some binding ← boundRecord run then
    unless get binding "unit" == get release.2 "unit" && get binding "tasks" == get release.2 "tasks" do
      throw (IO.userError "The binding changed during planning release")
    if Reap.has binding "workflow_run_id" then
      unless ← leaseCurrent run binding do throw (IO.userError "No matching active lease for planning release")
      Plan.releaseRunInStore (text (get binding "workflow_run_id"))
  else if get release.2 "unit" != .str "" then
    throw (IO.userError "The binding disappeared during planning release")
  discard <| performWrites run (return .null) release.1.writes { event := release.2 }

def stageUnit (run message : String) (supplied : List String) : IO Unit := do
  if !currentRun run then throw (IO.userError "Use an actual native workflow run ID.")
  let directory := runs / run
  let state ← stateOf run
  let claim ← runContext run state
  if implementation.contains claim.workflow then
    discard <| requireCommission false claim ("checkpoint preparation for " ++ run)
  let step := (text (get state "current_step_id")).splitOn ":"
  let status := text (get state "status")
  if get state "workflow_id" != .str "owner-sdd"
      || !((status == "paused" && step.contains "execute") || (status == "failed" && step.contains "git-commit-execute")) then
    throw (IO.userError "Checkpoint inputs belong to a bound implementation or failed commit step.")
  let seen ← observe run state (← destination).isNone
  discard <| permit run seen .stage
  let binding := seen.binding.getD .null
  let tasks := bindingPlan binding
  let paths := unique supplied
  if (strip message).isEmpty || paths.isEmpty then throw (IO.userError "Supply changed file paths and a commit message.")
  let root ← Driver.resolved (← IO.currentDir).toString
  let configured ← setting "SPECKIT_EDITABLE_ROOTS"
  let roots ← if configured.isEmpty then pure none
    else do
      let stated ← IO.ofExcept (Json.parse configured)
      pure (some ((Reap.names stated).map fun path => normal (root ++ "/" ++ path)))
  for name in paths do
    let parts := name.splitOn "/"
    if name.startsWith "/" || parts.contains ".." || parts.contains ".git" || name.contains '\n' || (normal name == tasks && !Reap.has binding "returned")
        || (← System.FilePath.isDir name) then
      throw (IO.userError s!"Specify an individual repository-relative changed file: {name}")
    if let some allowed := roots then
      let full := normal (root ++ "/" ++ name)
      if (← Driver.resolved full) != full || !(allowed.any fun stem => full == stem || full.startsWith (stem ++ "/")) then
        throw (IO.userError s!"Path is outside the worker's editable directories: {name}")
  let content ← IO.FS.readFile tasks
  let head ← git ["show", "HEAD:" ++ tasks]
  unless (← returnedUnit head (strip content)).lookup "returned" == (binding.getObjVal? "returned").toOption do
    throw (IO.userError s!"The bound plan changed: {tasks}")
  discard <| git (["--literal-pathspecs", "add", "--"] ++ paths)
  IO.FS.writeFile (directory / "commit-paths.json") ((toJson paths).compress ++ "\n")
  IO.FS.writeFile (directory / "commit-message.json") ((Json.mkObj [("message",.str message)]).compress ++ "\n")

def bind (run : String) (supplied suppliedTasks : Option String) : IO Unit := do
  let attempted := "speckit-flow bind " ++ run
  requireMainPreflight run attempted
  let state ← stateOf run
  let inputs := get state "inputs"
  let status := text (get state "status")
  let step := text (get state "current_step_id")
  if (← setting "SPECKIT_IMPLEMENTATION_ONLY") == "1" && !(get state "workflow_id" == .str "owner-sdd"
      && status == "paused" && (step.splitOn ":").contains "execute" && supplied.isNone && suppliedTasks.isNone) then
    throw (IO.userError "This implementation worker may bind only at its implementation gate.")
  let file := runs / run / "binding.json"
  let previous ← boundRecord run
  let claim ← runContext run state
  let early := listed (text (get inputs "task_ids"))
  let guarded := implementation.contains claim.workflow
  let admitted ← if guarded then pure (some (← requireCommission false { claim with tasks := early } attempted))
    else pure none
  let commissioned := (admitted.map fun whole =>
    Reap.names (get (get (get whole "commission") "assignment") "tasks")).getD []
  let assigned := text (get inputs "task_ids")
  let recover := suppliedTasks.isSome && assigned.isEmpty && previous.isNone && status == "paused" && step == "intake"
    && truthy (get inputs "block_reason") && supplied.isSome
  if suppliedTasks.isSome && !recover && suppliedTasks != some assigned then
    throw (IO.userError "Use the exact task scope of the native assignment.")
  let path ← if recover then featurePlan (normal (supplied.getD ""))
    else taskList run state (if previous.isSome then none else supplied)
  let feature := parentOf path
  let content := strip (← IO.FS.readFile path)
  let plan ← IO.ofExcept (units content)
  if previous.isSome && supplied.any (fun value => normal value != feature) then
    throw (IO.userError s!"Run {run} is bound to {feature}, not to {supplied.getD ""}.")
  let expired ← match previous with
    | some record => do
      if status != "failed" || gateOf state != .commit || !Reap.has record "returned" ||
          !Reap.has record "workflow_run_id" || supplied.isSome || suppliedTasks.isSome ||
          get record "base_sha" != .str (← git ["rev-parse", "HEAD"]) ||
          get record "returned" != .str (← sha256 content) || (← leaseCurrent run record) then
        pure none
      else pure (some record)
    | none => pure none
  let seen ← match (if expired.isSome then none else previous) with
    | some record => do
      let held ← observeHeld run state record (← destination).isNone (← observeFree run state).life
      pure { held with reason := s!"A binding is open in {file}. {held.reason}" }
    | none => observeFree run state
  let taken ← permit run seen .bind
  let unready (rest : UnitLife.Rest) (reason : String) : IO Unit :=
    discard <| permit run { seen with life := { seen.life with held := none, rest }, reason } .bind
  let base ← git ["rev-parse", "HEAD"]
  let committed ← git ["show", base ++ ":" ++ path]
  let proposal := committed != content
  let existing ← IO.ofExcept (units committed)
  let inserted := plan.find? fun unit => !existing.contains unit
  let refuseProposal (reason : String) : IO Unit := do
    if guarded then
      if let some unit := inserted then
        discard <| requireCommission false {claim with feature := some feature, tasks := unitScope unit} attempted
    throw (IO.userError reason)
  let atExecute := status == "paused" && (step.splitOn ":").contains "execute"
  if proposal && (recover || (!atExecute && expired.isNone) || !(← reviewReturned run state)) then
    refuseProposal s!"Commit {path} before binding unless the latest contribution review returned work"
  let pending ← pendingIds path committed
  let returned ← returnedUnit committed content
  let graph ← taskGraph run path base
  let graph ← if proposal then pure graph else
    Plan.availableGraph ((← originSlug).getD "") path ("speckit-flow:" ++ run)
      (← IO.ofExcept (Plan.parseText committed)) graph
  if !proposal && (rows (get graph "ready")).isEmpty then
    let waiting := "\n".intercalate (Reap.names (get graph "waiting"))
    if waiting.isEmpty then unready .done s!"{path} has no unfinished unit."
    else unready .waiting waiting
  let stated := if recover then suppliedTasks.getD "" else assigned
  let scope := if stated.isEmpty then (exactScope claim.identity).getD "" else stated
  let landed ← if returned.isEmpty then pure none else landedScope state
  let derived := if scope.isEmpty then landed.getD commissioned else []
  let offered := rows (get graph "ready")
  let first := if proposal then inserted.toList else offered.take 1
  let reviewed ← if derived.isEmpty || returned.isEmpty then pure false else reviewReturned run state
  let back := (!scope.isEmpty && !returned.isEmpty && !overlap (scope.splitOn ",") pending)
    || (reviewed && !overlap derived pending)
  if proposal && (!back || inserted.isNone) then
    refuseProposal "Finish the assigned tasks before binding one returned unit"
  let within := if scope.isEmpty then derived else scope.splitOn ","
  let ready := if back then first.filter fun unit => some unit == inserted
    else if within.isEmpty then first
    else offered.filter fun unit => (Reap.names (get unit "tasks")).all within.contains
  let chosen := if scope.isEmpty && !back then ready.head?.orElse fun _ => first.head? else ready.head?
  if chosen.isNone then
    let unfinished := scope.isEmpty || overlap (scope.splitOn ",") pending
    unready (if unfinished then .waiting else .stray) (s!"{path}: the assigned tasks {",".intercalate within} are not ready."
      ++ if unfinished then " " ++ " ".intercalate (Reap.names (get graph "waiting"))
        else s!" They already have completion receipts. {returnedRoute run path}")
  let unit := chosen.getD .null
  let tasks := Reap.names (get unit "tasks")
  if guarded then
    discard <| requireCommission false
      { claim with feature := some feature, tasks := if back then (if early.isEmpty then derived else early) else tasks }
      attempted
  if recover then
    let owner := get (get graph "ready_by_issue") (text (get inputs "work_unit")).toLower
    if owner == .null || get owner "feature" != .str feature || tasks != (suppliedTasks.getD "").splitOn "," then
      throw (IO.userError "The blocked intake must bind the exact previously assigned unit of its owning issue.")
    recordFeature run feature
  if !returned.isEmpty && some unit != inserted then
    unready .stray s!"Complete the ready unit {text (get unit "unit")} before adding another unit."
  let name := text (get unit "unit")
  let stated ← IO.ofExcept (plannedBudget content name)
  let earlier ← earlierHours run tasks
  let budget ← if stated.isEmpty then pure [] else
    pure [("budget", Json.mkObj (stated ++ [("bound_at", .num ⟨← Reap.clock, 3⟩), ("trailer_required", .bool true)]
      ++ if earlier.mantissa == 0 then [] else [("earlier_hours", .num earlier)]))]
  let held := if back && !derived.isEmpty then [("derived_scope", toJson derived)] else []
  if let some remote ← destination then
    keepOwned (← git ["remote", "get-url", "--push", remote]) { claim with feature := some feature, tasks }
  let featureSlug := (feature.splitOn "/").getLastD feature
  let slug := (← originSlug).getD ""
  let native := unit.mergeObj (Json.mkObj (returned ++ budget ++ held ++ [("base_sha", .str base), ("feature", .str feature)]))
  let native ← match expired with
    | some record => do
      let candidate := (native.setObjVal! "budget" (get record "budget")).setObjVal!
        "workflow_run_id" (get record "workflow_run_id")
      unless proposal && candidate == record do
        throw (IO.userError "The returned task no longer matches its expired assignment.")
      pure record
    | none => pure native
  let p ← IO.ofExcept (OpenMath.Plan.parseText content)
  let some unitId := OpenMath.Plan.unitIdForTasks p tasks
    | throw (IO.userError s!"No unit matches {tasks} in {feature}")
  let some rid ← OpenMath.Plan.bindUnitInStore slug featureSlug unitId ("speckit-flow:" ++ run) (some native)
    | throw (IO.userError s!"Cannot acquire lease for {slug}/{featureSlug}/{unitId}")
  let record := native.mergeObj (Json.mkObj [("workflow_run_id", Json.str rid)])
  discard <| performWrites run (return .null) taken.writes { binding := record }
  IO.println (dumps (workerBinding record))


def pushedTogether (run : String) (state : Json) (unit : String) : IO (List String × List String) := do
  let landed ← landedUnits run
  let own := (landed.filter fun row => get row "sha" == .str unit).map fun row => text (get row "unit")
  let claim ← runContext run state
  match own.head?, claim.feature with
  | some first, some feature =>
    let content ← git ["show", unit ++ ":" ++ (← featurePlan feature)]
    let together := match ← IO.ofExcept (unitMilestone content first) with
      | some entry => own ++ ((landed.map fun row => text (get row "unit")).filter fun name => entry.budgets.any (·.1 == name))
      | none => own
    let commits := (landed.filter fun row => together.contains (text (get row "unit"))).map fun row => text (get row "sha")
    let patterns := ((← IO.ofExcept (planned content)).filter fun entry => together.contains entry.name).flatMap (·.paths)
    return (commits, patterns)
  | _, _ => return ([unit], [])

def heldCommits (before revision : String) : IO (List (String × String)) := do
  let log ← git ["log", "--format=%H%x09%(trailers:key=Spec-Kit-Run,valueonly)", before ++ ".." ++ revision]
  let mut found := []
  for line in outputLines log do
    let [commit, owner] := line.splitOn "\t" | continue
    if currentRun owner && (← isFile (unpublishedRecord owner)) then
      found := (commit, owner) :: found
  return found.reverse

def pendingForRun (run : String) (state : Json) (revision : String) : IO (Option Json) := do
  let landed ← landedUnits run
  let claim ← runContext run state
  match landed.getLast?, claim.feature with
  | some last, some feature =>
    let path ← featurePlan feature
    let content ← git ["show", revision ++ ":" ++ path]
    let plan ← IO.ofExcept (Plan.parseText content)
    let (receipts, _) ← Plan.receipts "." revision [plan]
    let pending := (plan.orderedTasks.map (·.id)).filter fun id => !receipts.contains (plan.feature, id)
    IO.ofExcept (pendingMilestone content pending last)
  | _, _ => return none

def heldMilestone (run : String) (state : Json) (head remote : String) : IO (Option Json) := do
  let revision := if head != remote && (← ancestor head remote) then remote else head
  if let some held ← pendingForRun run state revision then return some held
  if revision == remote then return none
  for (commit, owner) in ← heldCommits remote head do
    if owner == run then continue
    let some last := (← landedUnits owner).getLast? | continue
    if get last "sha" != .str commit then continue
    if let some held ← pendingForRun owner (← stateOf owner) head then return some held
  return none

structure Pushing where
  life : Publish.State
  held : Json := .null
  head : String := ""
  remote : String := ""
  unit : String := ""
  inside : List String := []
  outside : List String := []
  automatic : String := ""
  conflicts : List String := []
  resolution : Except IO.Error String := .ok ""
  earlier : String := ""
  replacement : Json := .null

def conflictRecord (run : String) : System.FilePath := runs / run / "merge-conflict.json"

def replacementRecord (run : String) : System.FilePath := runs / run / "replacement.json"

def replacingNow (record : Json) (head : String) : IO Publish.Replacing := do
  let parent := text (get record "parent")
  if head == parent || (← ancestor (text (get record "head")) head) then return .begun
  if (Driver.squeezed (← git ["show", "-s", "--format=%P", head])) == parent then return .made
  throw (IO.userError (s!"The replacement of the unit commit {text (get record "replaced")} stopped, and main moved to {head} since. " ++
    s!"Put {text (get record "head")} back under it."))

def stagedCorrection (run step : String) (state : Json) : IO (Option (String × List String × List String)) := do
  let attempt := runs / run / "push-attempt.json"
  let tried ← if ← isFile attempt then
      pure (get (← IO.ofExcept (Json.parse (← IO.FS.readFile attempt))) "step" == .str step)
    else pure false
  if get (get (get state "step_results") step) "status" != .str "failed" && !tried then return none
  let staged := parts (← git ["diff", "--cached", "--name-only", "--no-renames", "-z"])
  let some unit ← recordedUnit run step state | return none
  if staged.isEmpty then return none
  let (commits, patterns) ← pushedTogether run state unit
  let mut changed : List String := []
  for commit in commits do
    changed := changed ++ parts (← git ["diff-tree", "--no-commit-id", "--name-only", "-r", "--no-renames", "-z",
      commit ++ "^", commit])
  let matching ← changedMatching ["--cached"] patterns
  let order := fun (items : List String) => (unique items).mergeSort fun a b => !decide (b < a)
  let inside := order (staged.filter fun path => changed.contains path || matching.contains path)
  return some (unit, inside, order (staged.filter fun path => !inside.contains path))

def observePush (run step remote : String) (corrects : Bool) : IO Pushing := do
  let state ← stateOf run
  let head ← git ["rev-parse", "HEAD"]
  let free : Publish.State := ⟨false, .no, false, false, .none, false, .contained⟩
  let seen : Pushing := { life := free, head, remote }
  if let some held ← heldMilestone run state head remote then return { seen with life := { free with held := true }, held }
  if ← (replacementRecord run).pathExists then
    let replacement ← IO.ofExcept (Json.parse (← IO.FS.readFile (replacementRecord run)))
    return { seen with replacement, life := { free with replacing := ← replacingNow replacement head } }
  let checkpoint := conflictRecord run
  if ← checkpoint.pathExists then
    let record ← IO.ofExcept (Json.parse (← IO.FS.readFile checkpoint))
    let earlier := text (get record "remote")
    if get record "run" == .str run && get record "step" == .str step && get record "source" == .str head
        && (← ancestor earlier remote) then
      let (automatic, conflicts, _) ← automaticMerge head earlier
      if recordedTree record automatic == automatic && Reap.names (get record "conflicts") == conflicts then
        let resolution ← (resolvedTree head automatic conflicts).toBaseIO
        return { seen with automatic, conflicts, resolution, earlier, life := { free with
          question := if earlier == remote then .present else .earlier
          answered := resolution.toBool
          remote := .conflicting } }
    removeIfPresent checkpoint
  let found ← if corrects then stagedCorrection run step state else pure none
  let (unit, inside, outside) := found.getD ("", [], [])
  let parents := (Driver.squeezed (← git ["show", "-s", "--format=%P", head])).splitOn " "
  let ownMerge := parents.length == 2 && parents.head? == some unit
    && (← git ["show", "-s", "--format=%(trailers:key=Spec-Kit-Step,valueonly,separator=%x2C)", head]) == mergeStep
  let life := { free with correction := !inside.isEmpty, others := head != unit && !ownMerge }
  let seen := { seen with unit, inside, outside }
  if ← ancestor remote head then return { seen with life }
  if ← ancestor head remote then return { seen with life := { life with remote := .ahead } }
  let (automatic, conflicts, _) ← automaticMerge head remote
  return { seen with automatic, conflicts, life := { life with
    remote := if conflicts.isEmpty then .clean else .conflicting } }

def recordReplacement (run : String) (replacement : Json) (head : String) : IO Unit := do
  let replaced := get replacement "replaced"
  let path := runs / run / "replaced-units.jsonl"
  if !(← jsonLines path).any fun row => get row "replaced" == replaced && get row "commit" == .str head then
    let record ← IO.FS.Handle.mk path .append
    record.putStr (dumps (← commitRecord head [("replaced", replaced)]) ++ "\n")
    record.flush
  let ledger := runs / run / "units.jsonl"
  if ← isFile ledger then
    let rewritten := (← jsonLines ledger).map fun row =>
      if get row "sha" == replaced then row.mergeObj (Json.mkObj [("sha", .str head)]) else row
    IO.FS.writeFile ledger ("".intercalate (rewritten.map fun row => dumps row ++ "\n"))
  removeIfPresent (replacementRecord run)

def restoreReplaced (run : String) (replacement : Json) (head : String) : IO Unit := do
  if .str head == get replacement "parent" then
    discard <| git ["update-ref", "-m", "speckit: keep the unit commit", "refs/heads/main", text (get replacement "head"), head]
  removeIfPresent (replacementRecord run)

def replaceUnit (run : String) (seen : Pushing) (extra : Array (String × Option String)) : IO Unit := do
  let index ← absolute (← git ["rev-parse", "--git-path", "speckit-unit-index"])
  let delta := index ++ ".patch"
  let env : Array (String × Option String) := #[("GIT_INDEX_FILE", some index)]
  let parent ← git ["rev-parse", seen.unit ++ "^"]
  let replacement := Json.mkObj [("replaced", .str seen.unit), ("head", .str seen.head), ("parent", .str parent)]
  let work : IO Unit := do
    discard <| git (["diff", "--cached", "--binary", "--full-index", "--no-renames", "--output=" ++ delta, seen.head, "--"]
      ++ seen.inside)
    discard <| git ["read-tree", seen.unit] none env
    let applied ← IO.Process.output { cmd := "git", args := #["apply", "--cached", delta], env := env }
    if applied.exitCode != 0 then
      throw (IO.userError (s!"The staged correction of {", ".intercalate seen.inside} does not apply to the unit commit {seen.unit}: " ++
        applied.stderr))
    IO.FS.writeFile (replacementRecord run) (dumps replacement ++ "\n")
    discard <| git ["update-ref", "-m", "speckit: replace the unit commit", "refs/heads/main", parent, seen.head]
    if let .error problem ← (commitIndex ((← git ["show", "-s", "--format=%B", seen.unit]) ++ "\n") (some index) extra).toBaseIO then
      restoreReplaced run replacement (← git ["rev-parse", "HEAD"])
      throw problem
  let done ← work.toBaseIO
  removeIfPresent index
  removeIfPresent delta
  IO.ofExcept done
  recordReplacement run replacement (← git ["rev-parse", "HEAD"])

def followUnit (run step : String) (seen : Pushing) (extra : Array (String × Option String)) : IO Unit := do
  let subject ← git ["show", "-s", "--format=%s", seen.unit]
  discard <| commitPaths (s!"Correct \"{subject}\"\n\nThe checks of the push refused {seen.unit}. Commits of others are above it, so this " ++
    s!"correction follows them.\n\nSpec-Kit-Run: {run}\nSpec-Kit-Step: {step}\n") seen.inside none extra

def performMove (run step : String) (seen : Pushing) (extra : Array (String × Option String)) : Publish.Move → IO Unit
  | .hold => do
    let url := ((extra.toList.lookup "SPECKIT_GIT_REMOTE_URL").getD none).getD ""
    let place := match ← Owners.store url run seen.head with
      | .ok _ => ("kept_at", Json.str s!"{Owners.waiting run} on the push remote, commit {seen.head}")
      | .error reason => ("only_in_this_checkout", Json.str (s!"Commit {seen.head} is on no remote, so removing this "
          ++ s!"checkout loses finished work: {reason}"))
    let held := seen.held.mergeObj (Json.mkObj [("on_main", .bool false), ("kept_commit", .str seen.head), place])
    IO.FS.writeFile (unpublishedRecord run) (dumps held ++ "\n")
    if (step.splitOn ":").contains "git-push-audit-contribution" then
      let pending := ", ".intercalate (Reap.names (get held "waits_for_units"))
      throw (IO.userError s!"Milestone {text (get held "milestone")} awaits {pending}. Once it reaches main, run speckit-flow resume {run}.")
    IO.println (dumps (Json.mkObj [("held", held)]))
  | .restore => restoreReplaced run seen.replacement seen.head
  | .record => recordReplacement run seen.replacement seen.head
  | .replace => replaceUnit run seen extra
  | .follow => followUnit run step seen extra
  | .settle | .resolve => do
    advanceToMerge seen.head (← mergeCommit (← IO.ofExcept seen.resolution) seen.head seen.earlier)
    removeIfPresent (conflictRecord run)
  | .forward => advanceToMerge seen.head seen.remote
  | .merge => do advanceToMerge seen.head (← mergeCommit seen.automatic seen.head seen.remote)
  | .ask => do
    let record := Json.mkObj [("run", .str run), ("step", .str step), ("source", .str seen.head), ("remote", .str seen.remote),
      ("tree", .str seen.automatic), ("conflicts", toJson seen.conflicts)]
    IO.FS.writeFile (conflictRecord run) (dumps record ++ "\n")
    throw (IO.userError (s!"The branch at {seen.head} and the remote main at {seen.remote} conflict in {quoted seen.conflicts}. "
      ++ s!"Stage these paths with the content of both versions, then: speckit-flow resume {run}"))
  | .wait => discard <| IO.ofExcept seen.resolution
  | .push => return

def readyToPush (run step remote : String) (extra : Array (String × Option String)) (corrects : Bool) : Nat → IO Bool
  | 0 => throw (IO.userError "The branch changed during every step of the push. Resume the run when no other writer is at work.")
  | left + 1 => do
    let seen ← observePush run step remote corrects
    let move := Publish.next seen.life
    if corrects && !seen.outside.isEmpty then
      IO.eprintln (s!"Staged paths outside the unit commit {seen.unit} stay staged and are not part of its correction: " ++
        ", ".intercalate seen.outside)
    performMove run step seen extra move
    if Publish.last move then return move == .push
    let corrected := move == .record || move == .replace || move == .follow
    readyToPush run step remote extra (corrects && !corrected && seen.life.question == .none) left

def definitions : String := "spec-kit/workflows/"

def ownPaths (trivial : Bool) (paths : List String) : Bool :=
  trivial || (!paths.isEmpty && paths.all fun path => path.startsWith definitions)

theorem ownPaths_definitions {paths : List String} (own : ownPaths false paths = true) {path : String}
    (member : path ∈ paths) : path.startsWith definitions = true := by
  simp only [ownPaths, Bool.false_or, Bool.and_eq_true, List.all_eq_true] at own
  exact own.2 path member

def nativeWorkflows : List String :=
  ["owner-sdd", "writing", "source-transfer", "mathematical-monograph", "decompose", "workflow-design"]

def activeStage (operation : String) : IO (String × String) := do
  let run ← setting "SPECKIT_GIT_RUN"
  let step ← setting "SPECKIT_GIT_STEP"
  if !currentRun run || !step.startsWith ("git-" ++ operation ++ "-") then
    throw (IO.userError "Use the current native Spec Kit workflow stage, not raw git or a trivial declaration.")
  let state ← stateOf run
  let current := text (get state "current_step_id")
  let status := get state "status"
  if get state "run_id" != .str run || !nativeWorkflows.contains (text (get state "workflow_id"))
      || status != .str "running" || !(current.splitOn ":").contains step then
    throw (IO.userError s!"Native workflow {run} is not executing {step}; its state is {Driver.said status} at {current}.")
  return (run, current)

def guardCommit : IO Unit := do
  let run ← setting "SPECKIT_GIT_RUN"
  if (← destination).isNone && run.isEmpty then return
  let trivial := (← setting "SPECKIT_TRIVIAL") == "1"
  if run.isEmpty && ownPaths trivial (outputLines (← git ["diff", "--cached", "--name-only", "--no-renames"])) then return
  let step ← setting "SPECKIT_GIT_STEP"
  if step.startsWith "git-push-" then
    let (active, _) ← activeStage "push"
    let unit ← recordedUnit active step (← stateOf active)
    let correcting ← match unit with
      | some commit => do
        let head ← git ["rev-parse", "HEAD"]
        pure (head == (← git ["rev-parse", commit ++ "^"]) || (head != commit && (← ancestor commit head)))
      | none => pure false
    if !correcting then
      throw (IO.userError "A push step commits only the correction of its run's unit commit: in its place, or above the commits of others.")
  else
    discard <| activeStage "commit"
  if (← git ["symbolic-ref", "--short", "HEAD"]) != "main" then
    throw (IO.userError "Native workflow checkpoints belong on main.")

def zero (value : String) : Bool := !value.isEmpty && value.all (· == '0')

def guardPush (url refs : String) : IO Unit := do
  let run ← setting "SPECKIT_GIT_RUN"
  if remoteSlug url != target && (← destination).isNone && run.isEmpty then return
  let updates := ((lines (← IO.FS.readFile refs)).filter (· != "")).map fun line =>
    (Driver.squeezed (strip line)).splitOn " "
  if updates.isEmpty then return
  if run.isEmpty then
    let mut commits : List String := []
    for update in updates do
      let new := update.getD 1 ""
      let old := update.getD 3 ""
      if !zero new then
        commits := commits ++ outputLines (← git (["rev-list", new] ++ (if zero old then [] else ["^" ++ old])))
    let mut own := !commits.isEmpty
    for commit in commits do
      if !ownPaths false (outputLines (← git ["diff-tree", "--no-commit-id", "--name-only", "-r", "--no-renames", commit])) then
        own := false
    if (← setting "SPECKIT_TRIVIAL") == "1" || own then return
    throw (IO.userError
      "This push holds commits that no native step made. Push a trivial task's commits with: SPECKIT_TRIVIAL=1 git push")
  discard <| activeStage "push"
  let pushed ← match ← destination with
    | some remote => pure (url == (← git ["remote", "get-url", "--push", remote]))
    | none => pure false
  if !pushed then throw (IO.userError "The push destination differs from the workflow's owned remote.")
  match updates with
  | [[_, new, ref, old]] =>
    if ref != "refs/heads/main" || new != (← git ["rev-parse", "HEAD"]) || zero old then
      throw (IO.userError "Native publication must advance the existing main ref to the current revision.")
    if !(← ancestor old new) then
      throw (IO.userError s!"git merge-base --is-ancestor {old} {new} returned exit status 1")
  | _ => throw (IO.userError "Native publication updates one main ref.")

def projectRepository (directory : String) : Option String :=
  let pieces := directory.splitOn "/"
  let found := (List.range pieces.length).reverse.find? fun at_ =>
    at_ ≥ 1 && pieces.getD at_ "" == "projects" && (pieces.getD (at_ + 1) "").startsWith "p-"
      && (pieces.getD (at_ + 1) "").length > 2 && pieces.getD (at_ + 2) "" == "repo"
  found.map fun at_ => "/".intercalate (pieces.take (at_ + 3))

def attachedRepository (url : String) : IO (Option String) := do
  let some attached := projectRepository (← IO.currentDir).toString | return none
  let mut named : List String := []
  for name in outputLines (← git ["-C", attached, "remote"]) do
    named := named ++ [remoteSlug (← git ["-C", attached, "remote", "get-url", name])]
  if !named.contains (remoteSlug url) then
    throw (IO.userError s!"The Open Math project repository {attached} has no remote that names {remoteSlug url}.")
  return some attached

def requestPlatformPush (run remote url revision attached : String) (extra : Array (String × Option String)) :
    IO Unit := do
  let hook ← absolute (← git ["rev-parse", "--git-path", "hooks/pre-push"])
  if (← IO.Process.output { cmd := "test", args := #["-x", hook] }).exitCode == 0 then
    let fetched ← git ["rev-parse", "FETCH_HEAD"]
    visible [hook, remote, url] extra s!"HEAD {revision} refs/heads/main {fetched}\n"
  let request := dumps (Json.mkObj [("branch", .str "main"), ("commit", .str revision)])
  let common := ["rev-parse", "--path-format=absolute", "--git-common-dir"]
  let fetch ← if (← git common) != (← git (["-C", attached] ++ common)) then
      pure [shell ["git", "-C", attached, "fetch", (← IO.currentDir).toString, revision]]
    else pure []
  let steps := fetch ++ ["github_push " ++ request, "speckit-flow resume " ++ run]
  throw (IO.userError (s!"An Open Math project publishes through the platform. Remote main lacks {revision}. " ++
    "Do these in order; github_push is the platform's agent tool, the other lines are shell commands:\n" ++
    "\n".intercalate steps))

def checkpointSteps : List String :=
  ["execute", "write", "transfer", "develop-subject", "independent-review", "audit-contribution"]

def validatingSteps : List String := ["git-commit-tasks", "git-commit-repair-artifacts",
   "git-commit-analysis-corrections", "git-commit-write-tasks"]

def planningSteps : List String :=
  ["specify", "revise-spec", "plan", "plan-repair", "checklist", "tasks", "repair-artifacts",
   "specification-corrections", "analysis-corrections"]

def suffix (step : String) : String :=
  let commit := (after "git-commit-" step).getD step
  (after "git-push-" commit).getD commit

def publishedPlanning (operation run : String) : IO (Option String) := do
  let [remote] := ownedSlugs (← pushSlugs) | return none
  let route := s!"The workflow makes no commits in this repository, because speckit.nativeGit is not set here. Commit the planning files with the repository's own hooks, publish them with git push {remote} HEAD:main, then: speckit-flow resume {run}"
  let staged := outputLines (← git ["diff", "--cached", "--name-only", "--no-renames"])
  if !staged.isEmpty then
    throw (IO.userError s!"Planning files of this run are not committed: {", ".intercalate staged}. {route}")
  if operation != "push" then return none
  discard <| git ["fetch", ← git ["remote", "get-url", "--push", remote], "refs/heads/main"]
  let revision ← git ["rev-parse", "HEAD"]
  if !(← ancestor revision "FETCH_HEAD") then
    throw (IO.userError s!"The planning commit {revision} of this run is not on {remote} main. {route}")
  return some revision

def releasePublishedHolds (url run before revision : String) : IO Unit := do
  for (commit, owner) in ← heldCommits before revision do
    if owner == run || !(← isFile (unpublishedRecord owner)) then continue
    let record ← IO.ofExcept (Json.parse (← IO.FS.readFile (unpublishedRecord owner)))
    let latest := (← landedUnits owner).getLast?.getD .null
    let kept := (record.getObjVal? "kept_commit").toOption.getD (get latest "sha")
    if kept != .str commit then continue
    removeIfPresent (unpublishedRecord owner)
    Owners.unstore url owner

def execute (operation : String) : IO Unit := do
  let remote ← destination
  let named ← setting "SPECKIT_GIT_STEP"
  let validating := operation == "commit" && validatingSteps.contains named
  let mut split : Option Json := none
  if operation == "commit" && named == "git-commit-checklist" then
    let (run, _) ← activeStage operation
    let claim ← runContext run (← stateOf run)
    let name ← Feature.selected (← Feature.project) (claim.feature.getD "")
    let dir := "specs/" ++ name
    let revision ← if remote.isSome then git ["write-tree"] else pure "worktree"
    let spec := dir ++ "/spec.json"
    let hasSpec ← if revision == "worktree" then isFile spec else Plan.atRevision "." revision spec
    let plan ← if hasSpec then pure none else
      some <$> IO.ofExcept (Plan.parseText (← revisionText revision (dir ++ "/plan.json")))
    Feature.checkBundle dir name revision plan true
    recordFeature run dir
  if operation == "commit" && named == "git-commit-write-tasks" then
    split := some (← decompositionWrite (← activeStage operation).1)
  else if validating then
    let (run, _) ← activeStage operation
    if !truthy (get (get (← stateOf run) "inputs") "task_ids") || remote.isNone then
      discard <| validatePlan run (← if remote.isSome then git ["write-tree"] else pure "worktree")
  let some remote := remote
    | do
      if named == "git-commit-execute" then
        let (run, step) ← activeStage operation
        if hasTaskList (← stateOf run) then
          IO.println (dumps (← landUnit run step (← stateOf run) true))
          return
      if planningSteps.contains (suffix named) then
        if let some revision ← publishedPlanning operation (← activeStage operation).1 then
          IO.println (dumps (Json.mkObj [("published", .str revision)]))
          return
      IO.println (dumps (Json.mkObj ([("skipped", Json.str "repository uses its existing delivery path")]
        ++ split.toList.map fun found => ("split", found))))
  let (run, step) ← activeStage operation
  let url ← git ["remote", "get-url", "--push", remote]
  let extra : Array (String × Option String) := #[("SPECKIT_GIT_REMOTE_URL", some url)]
  if (← git ["symbolic-ref", "--short", "HEAD"]) != "main" then
    throw (IO.userError "Use main for native Git operations.")
  let state ← stateOf run
  let claim ← runContext run state (operation == "push")
  keepOwned url claim
  if checkpointSteps.contains (suffix step) then
    if implementation.contains claim.workflow then
      discard <| requireCommission false claim s!"native Git checkpoint {step} for {run}"
  let trailers := s!"\n\nSpec-Kit-Run: {run}\nSpec-Kit-Step: {step}\n"
  if operation == "commit" && ["audit-contribution", "independent-review"].contains (suffix step) then
    IO.println (dumps (Json.mkObj [("commit", .null)]))
    return
  if operation == "commit" then
    let file := runs / run / "commit-message.json"
    if (step.splitOn ":").contains "git-commit-execute" && hasTaskList state then
      IO.println (dumps (← landUnit run step state false extra))
      return
    if let some found := split then
      let message ← messageOf file
      if message.isEmpty then
        throw (IO.userError s!"Write the commit message of the split in {file}, then: speckit-flow resume {run}")
      let replaces := Reap.names (get found "replaces")
      let replaced := if replaces.isEmpty then "work unit" else ", ".intercalate replaces
      let result ← commitPaths (message ++ s!"\n\nSpec-Kit-Run: {run}\nSpec-Kit-Step: {step}\nSpec-Kit-Replaces: {replaced}\n")
        (Reap.names (get found "paths") ++ (← publishTiming extra)) none extra
      IO.FS.removeFile file
      IO.println (dumps (result.mergeObj (Json.mkObj [("replaces", get found "replaces"),
        ("replacements", get found "replacements")])))
      return
    if get state "workflow_id" == .str "owner-sdd" && truthy (get (get state "inputs") "task_ids") then
      let listing := runs / run / "commit-paths.json"
      if !(← listing.pathExists) && !(← file.pathExists) then
        if validating then discard <| validatePlan run "HEAD"
        IO.println (dumps (Json.mkObj [("commit", .null)]))
        return
      let message ← messageOf file
      if !(← isFile listing) || message.isEmpty then
        throw (IO.userError "List the run's attributable staged paths in commit-paths.json and write commit-message.json.")
      let paths ← pathList listing
      let staged := outputLines (← git ["diff", "--cached", "--name-only", "--no-renames"])
      if paths.isEmpty || !paths.all staged.contains then
        throw (IO.userError "The scoped checkpoint requires exactly its own staged paths.")
      let result ← commitPaths (message ++ trailers) (paths ++ (← publishTiming extra))
        (if validating then some run else none) extra
      IO.FS.removeFile file
      IO.FS.removeFile listing
      IO.println (dumps result)
      return
    let changed := (← quietly ["diff", "--cached", "--quiet"]).exitCode
    if changed == 0 then
      IO.println (dumps (Json.mkObj [("commit", .null)]))
      return
    if changed != 1 then throw (IO.userError "Cannot read the staged changes.")
    let message ← messageOf file
    if message.isEmpty then throw (IO.userError "Write the commit message in the native run's commit-message.json.")
    discard <| publishTiming extra
    let result ← commitIndex (message ++ trailers) none extra
    IO.FS.removeFile file
    IO.println (dumps result)
    return
  discard <| git ["fetch", url, "refs/heads/main"]
  let asked ← (conflictRecord run).pathExists
  let fetched ← git ["rev-parse", "FETCH_HEAD"]
  let attempt := runs / run / "push-attempt.json"
  if !(← readyToPush run step fetched extra (!asked) 4) then return
  IO.FS.writeFile attempt (dumps (Json.mkObj [("step", .str step)]) ++ "\n")
  let revision ← git ["rev-parse", "HEAD"]
  if !(← ancestor revision "FETCH_HEAD") then
    match ← attachedRepository url with
    | none => visible ["git", "push", remote, "HEAD:refs/heads/main"] extra
    | some attached => requestPlatformPush run remote url revision attached extra
  discard <| git ["fetch", url, "refs/heads/main"]
  if !(← ancestor revision "FETCH_HEAD") then
    throw (IO.userError s!"git merge-base --is-ancestor {revision} FETCH_HEAD returned exit status 1")
  IO.FS.removeFile attempt
  removeIfPresent (unpublishedRecord run)
  Owners.unstore url run
  if named == "git-push-execute" then releasePublishedHolds url run fetched revision
  IO.println (dumps (Json.mkObj [("published", .str revision)]))

def operations : List String :=
  ["guard-commit", "guard-push", "bind", "assign", "admit-unit", "validate-tasks", "prepare-focused", "stage-unit",
   "commit", "push", "guard-commission"]

def run (arguments : List String) : IO UInt32 := do
  IO.Process.setCurrentDir (← git ["rev-parse", "--show-toplevel"])
  let optional := fun (at_ : Nat) => (arguments.getD at_ "" |> filled)
  match arguments with
  | ["guard-commit"] => guardCommit
  | ["guard-push", url, refs] => guardPush url refs
  | "bind" :: name :: _ => bind name (optional 2) (optional 3)
  | "assign" :: repository :: busy => IO.println (dumps (← assign repository busy))
  | ["admit-unit", issue, feature, tasks] => admitUnit issue feature tasks
  | ["validate-tasks"] =>
    let name := (← IO.getEnv "SPECKIT_GIT_RUN").getD ""
    if name.isEmpty then throw (IO.userError "'SPECKIT_GIT_RUN'")
    IO.println (dumps (← validatePlan name (if (← destination).isSome then "HEAD" else "worktree")))
  | ["prepare-focused"] => return ← prepareFocused
  | "stage-unit" :: name :: message :: paths => stageUnit name message paths
  | ["guard-commission"] => guardCommission
  | ["commit"] => execute "commit"
  | ["push"] => execute "push"
  | _ =>
    let named := arguments.headD ""
    throw (IO.userError (if operations.contains named then s!"Malformed arguments for {named}"
      else s!"'{named}' is not a valid Operation"))
  return 0

def answer (name : String) (data : Json) : IO Json := do
  match name with
  | "task-documents" =>
    let optional := fun (name : String) => match get data name with
      | .str value => some value
      | _ => none
    taskDocuments (text (get data "revision")) (optional "wanted") (optional "candidate")
  | other => throw (IO.userError s!"Unknown stage reading {other}")

def read (name : String) : IO UInt32 := do
  let work : IO Json := do
    answer name (← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd)))
  match ← work.toBaseIO with
  | .ok found =>
    IO.println found.compress
    return 0
  | .error problem =>
    IO.eprintln (toString problem)
    return 1

def main (arguments : List String) : IO UInt32 := do
  if let ["read", name] := arguments then return ← read name
  match ← (run arguments).toBaseIO with
  | .ok code => return code
  | .error problem =>
    IO.eprintln s!"Spec Kit Git gate refused: {problem}"
    IO.eprintln ("Read AGENTS.md, 'Workflow-owned Git checkpoints' (chat-on-steroids), " ++
      "and ~/ai/spec-kit/workflows/README.md#native-git-checkpoints. " ++
      "Inspect the existing run with speckit-flow next RUN_ID; do not bypass the hook.")
    return 1

end OpenMath.Stage
