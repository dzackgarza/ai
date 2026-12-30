import Wire

open Lean

namespace OpenMath.Contract

open Wire

inductive Schema where
  | text (name : String) (fits : String → Bool)
  | path
  | literal (values : List Json)
  | integer (least : Int)
  | flag
  | list (item : Schema)
  | optional (item : Schema)
  | map (item : Schema)
  | record (name : String) (closed : Bool) (fields : List (String × Schema × Option Json))
  | union (options : List Schema)
  | refine (item : Schema) (rule : Json → Option String)

def tidy (value : String) : String :=
  let root := if value.startsWith "//" && !value.startsWith "///" then "//" else "/"
  root ++ "/".intercalate ((value.splitOn "/").filter fun part => part != "" && part != ".")

partial def check : Schema → Json → Except String Json
  | .text name fits, .str value =>
    if fits value then .ok (.str value) else .error s!"Invalid {name}: {(Json.str value).compress}"
  | .text name _, _ => .error s!"{name} needs a string"
  | .path, .str value =>
    if value.startsWith "/" && !(value.splitOn "/").contains ".." then .ok (.str (tidy value))
    else .error "Use a normalized absolute checkout path"
  | .path, _ => .error "A checkout path needs a string"
  | .literal values, value =>
    if values.contains value then .ok value
    else .error s!"{value.compress} is not one of {(Json.arr values.toArray).compress}"
  | .integer least, .num value =>
    if value.exponent == 0 && least ≤ value.mantissa then .ok (.num value)
    else .error s!"An integer of at least {least} is required"
  | .integer _, _ => .error "An integer is required"
  | .flag, .bool value => .ok (.bool value)
  | .flag, _ => .error "A boolean is required"
  | .list item, .arr values => do return .arr (← values.mapM (check item))
  | .list _, _ => .error "A list is required"
  | .optional _, .null => .ok .null
  | .optional item, value => check item value
  | .map item, .obj fields => do
    return Json.mkObj (← fields.toList.mapM fun (key, value) => do
      return (key, ← (check item value).mapError (s!"{key}: " ++ ·)))
  | .map _, _ => .error "An object is required"
  | .record name closed fields, .obj given => do
    if closed then
      if let some extra := (given.toList.map (·.1)).find? fun key => !(fields.map (·.1)).contains key then
        throw s!"{name}: unknown field {extra}"
    return Json.mkObj (← fields.mapM fun (key, schema, fallback) =>
      match (Json.obj given).getObjVal? key, fallback with
      | .ok value, _ => do return (key, ← (check schema value).mapError (s!"{name}.{key}: " ++ ·))
      | .error _, some value => pure (key, value)
      | .error _, none => throw s!"{name}: {key} is required")
  | .record name _ _, _ => .error s!"{name} needs an object"
  | .union options, value =>
    let results := options.map (check · value)
    match results.filterMap (·.toOption) with
    | first :: _ => .ok first
    | [] => .error (" | ".intercalate (results.filterMap fun result =>
        match result with
        | .error reason => some reason
        | .ok _ => none))
  | .refine item rule, value => do
    let checked ← check item value
    match rule checked with
    | some reason => throw reason
    | none => return checked

def digits (base : Nat) (value : Nat) : String := String.ofList (Nat.toDigits base value)

def escape (value : String) : String :=
  value.foldl (fun out c => out ++
    if c == '"' then "\\\"" else if c == '\\' then "\\\\" else if c == '\n' then "\\n"
    else if c == '\r' then "\\r" else if c == '\t' then "\\t" else if c.val == 8 then "\\b"
    else if c.val == 12 then "\\f"
    else if c.val < 32 then "\\u00" ++ (if c.val < 16 then "0" else "") ++ digits 16 c.val.toNat
    else c.toString) ""

partial def canonical : Json → String
  | .str value => "\"" ++ escape value ++ "\""
  | .arr items => "[" ++ ",".intercalate (items.toList.map canonical) ++ "]"
  | .obj fields =>
    "{" ++ ",".intercalate (fields.toList.map fun (key, value) =>
      "\"" ++ escape key ++ "\":" ++ canonical value) ++ "}"
  | value => value.compress

def need (key : String) (schema : Schema) : String × Schema × Option Json := (key, schema, none)

def preset (key : String) (schema : Schema) (value : Json) : String × Schema × Option Json :=
  (key, schema, some value)

def among (values : List String) : Schema := .literal (values.map Json.str)

def kind (value : String) : String × Schema × Option Json := preset "kind" (among [value]) value

def string : Schema := .text "string" fun _ => true

def lowerHex (c : Char) : Bool := c.isDigit || ('a' ≤ c && c ≤ 'f')

def slugPart (value : String) : Bool :=
  !value.isEmpty && value.all fun (c : Char) => c.isLower || c.isDigit || "_.-".contains c

def repositorySlug (value : String) : Bool :=
  match value.splitOn "/" with
  | [owner, name] => slugPart owner && slugPart name
  | _ => false

def issueId (value : String) : Bool :=
  match value.splitOn "#" with
  | [slug, number] => repositorySlug slug && !number.isEmpty && number.all Char.isDigit
    && !number.startsWith "0"
  | _ => false

def taskId (value : String) : Bool :=
  let rest := value.toList.drop 1
  let tail := rest.dropWhile Char.isDigit
  value.startsWith "T" && !(rest.takeWhile Char.isDigit).isEmpty
    && (tail.isEmpty || (tail.length == 1 && tail.all Char.isLower))

def locator (value : String) : Bool :=
  !value.isEmpty && !value.contains '\n'
    && value.toList.head?.all (!space ·) && value.toList.getLast?.all (!space ·)

def issue : Schema := .text "IssueId" issueId

def slug : Schema := .text "RepositorySlug" repositorySlug

def workUnit : Schema := .text "StableWorkUnitId" fun value => !value.isEmpty && value.all (!space ·)

def session : Schema :=
  .text "SessionId" fun value => value.startsWith "ses_" && value.length > 4
    && (value.toList.drop 4).all Char.isAlphanum

def runId : Schema := .text "RunId" fun value => !value.isEmpty && value.all fun (c : Char) => lowerHex c || c == '-'

def workflowId : Schema :=
  .text "WorkflowId" fun value => !value.isEmpty && value.all fun (c : Char) => c.isLower || c.isDigit || c == '-'

def feature : Schema :=
  .text "FeatureDirectory" fun value => value.startsWith "specs/" && value.length > 6
    && (value.toList.drop 6).all fun (c : Char) => c != '/' && c != ':'

def task : Schema := .text "TaskId" taskId

def revision : Schema := .text "GitRevision" fun value => value.length == 40 && value.all lowerHex

def sha : Schema := .text "Sha256" fun value => value.length == 64 && value.all lowerHex

def evidence : Schema := .text "EvidenceLocator" locator

def permission : Schema :=
  .record "PermissionAdmittedAction" true [kind "permission_admitted_action",
    need "agent" (among ["orchestrator"]), need "action" (among ["question", "edit"])]

def claim : Schema :=
  .union [permission, .record "NarrativeCausalClaim" true
    [need "kind" (among ["narrative"]), need "premise" string, need "conclusion" string]]

def harness : Schema :=
  .record "HarnessPermissionOwner" true [kind "harness-permission",
    preset "path" (among ["opencode/agents/orchestrator.md"]) "opencode/agents/orchestrator.md"]

def owner : Schema :=
  .union [harness, .record "OtherStructuralOwner" true
    [need "kind" (among ["runtime-supervision", "native-git", "workflow", "product", "worker-capacity"]),
     need "locator" evidence]]

def child : Schema :=
  .record "CompletedChildResult" true [need "locator" evidence, need "unprocessed" (.literal [true])]

def agent : Schema :=
  .record "EffectiveAgent" true [need "agent" (among ["orchestrator", "general"]),
    need "action" (among ["question", "edit"]), need "resolved" (among ["allow", "deny"]),
    need "matched_action" (among ["*", "question", "edit"]),
    need "later_matching_denials" (.list (.record "PermissionRule" true
      [need "action" string, need "resource" (among ["*"]), need "effect" (among ["allow", "deny"])]))]

def acts (record : Json) (field name action : String) : Bool :=
  get (get record field) "agent" == .str name && get (get record field) "action" == .str action

def configuration : Schema :=
  .refine (.record "EffectiveConfiguration" true [need "locator" evidence, need "orchestrator_question" agent,
    need "orchestrator_edit" agent, need "general_question" agent]) fun record =>
    if !acts record "orchestrator_question" "orchestrator" "question" then
      some "The Orchestrator question evidence is mismatched"
    else if !acts record "orchestrator_edit" "orchestrator" "edit" then
      some "The Orchestrator edit evidence is mismatched"
    else if !acts record "general_question" "general" "question" then
      some "The built-in general control is mismatched"
    else none

def incident : Schema :=
  .record "IncidentEvidence" true [need "incident" workUnit,
    need "invocation" (.record "ToolInvocation" true [need "record_type" (among ["session_part"]),
      need "session_id" session, need "action" (among ["question", "edit"]), need "locator" evidence]),
    need "outcome" (.record "ModalOutcome" true [need "record_type" (among ["session_v2", "tmux"]),
      need "unattended" (.literal [true]), need "modal" (.literal [true]),
      need "completed_children" (.list child)]),
    need "completed_child_results" (.list child)]

def mechanical (name label : String) : Schema :=
  .record name true [kind label, need "conclusion" permission, need "owner" harness,
    need "evidence" (.list evidence)]

def first : Schema := mechanical "F1MechanicalMatch" "f1-modal-question-permission"

def second : Schema := mechanical "F2MechanicalMatch" "f2-direct-edit-permission"

def unsettled : Schema :=
  .record "PredicateUnsettled" true [kind "predicate-unsettled",
    need "reason" (among ["missing", "mistyped", "unrecognized", "conflicting", "different-claim-or-owner"])]

def observation : Schema := .union [first, second, unsettled]

def accepted : Schema :=
  .record "AcceptedCausalAssessment" true [kind "accepted-independent-assessment",
    need "investigation_run" runId, need "review_run" runId,
    preset "review_workflow" (among ["review"]) "review",
    preset "review_status" (among ["completed"]) "completed", need "request_sha256" sha,
    need "conclusion" claim, need "owner" owner, need "evidence" (.list evidence)]

def adverse : Schema :=
  .record "AdverseCausalAssessment" true [kind "adverse-independent-assessment",
    need "verdict" (among ["repair"]), need "request_sha256" sha]

def assessment : Schema := .union [accepted, adverse]

def assignment : Schema :=
  .refine (.record "Assignment" true [need "issue" issue, preset "feature" (.optional feature) .null,
    preset "tasks" (.list task) (.arr #[])]) fun record =>
    if (rows (get record "tasks")).eraseDups.length != (rows (get record "tasks")).length then
      some "Assigned task IDs must be distinct"
    else if !(rows (get record "tasks")).isEmpty && get record "feature" == .null then
      some "Task-scoped assignments need their feature"
    else none

def route : Schema :=
  .union [.record "StartRoute" true [kind "start", need "workflow" workflowId, need "work_unit" workUnit,
      preset "feature" (.optional feature) .null, preset "tasks" (.list task) (.arr #[])],
    .record "NextRoute" true [kind "next", need "run" runId]]

def delivery : Schema :=
  .union [.record "NativeMainDelivery" true [kind "native-main", need "remote" string,
      preset "ref" (among ["refs/heads/main"]) "refs/heads/main"],
    .record "ExistingWorkflowDelivery" true [kind "existing-workflow-delivery", need "workflow" workflowId]]

def admittedBy (record admission : Json) : Option String :=
  if get admission "kind" == .str "accepted-independent-assessment"
      && get admission "review_run" == get admission "investigation_run" then
    some "The causal assessor must be a distinct native review run"
  else if (rows (get record "evidence")).isEmpty then some "A repair commission needs causal evidence"
  else if get record "conclusion" != get admission "conclusion" || get record "owner" != get admission "owner" then
    some "The commission differs from its admitted conclusion or owner"
  else if get record "evidence" != get admission "evidence" then
    some "The commission differs from its admitted evidence"
  else if get (get record "assignment") "issue" != get record "issue" then
    some "Commission and assignment identities differ"
  else if get record "repair_workflow" == .str "review" then
    some "A review user cannot own a repair commission"
  else none

def admitted (record : Json) : Option String := admittedBy record (get record "admission")

def commission : Schema :=
  .refine (.record "RepairCommission" true [need "issue" issue, need "assignment" assignment,
    need "admission" (.union [first, second, accepted]), need "conclusion" claim, need "owner" owner,
    need "evidence" (.list evidence), need "repository" slug, need "checkout" .path,
    need "repair_workflow" workflowId, need "route" route, need "delivery" delivery,
    need "original_operation" (.record "OriginalOperation" true
      [need "operation" (.list string), need "expected_evidence" (.list evidence)]),
    preset "red_regression" (.optional evidence) .null,
    preset "enforcement" (among ["pending"]) "pending"]) admitted

/-- The conclusion, the owner and the evidence with which an investigation ends without a repair. -/
def diagnosis : Schema :=
  .refine (.record "Diagnosis" true [need "conclusion" claim, need "owner" owner, need "evidence" (.list evidence)])
    fun record => if (rows (get record "evidence")).isEmpty then some "A diagnosis needs causal evidence" else none

theorem review_user_refused {record : Json} (ok : admitted record = none) :
    (get record "repair_workflow" == .str "review") = false := by
  unfold admitted admittedBy at ok
  repeat (split at ok <;> try contradiction)
  simp_all

def repositoryPath : Schema :=
  .text "RepositoryPath" fun value => !value.isEmpty && !value.startsWith "/"
    && value.all (fun (c : Char) => !space c)
    && (value.splitOn "/").all fun part => part != "" && part != "." && part != ".."

def holder : Schema := .text "HolderId" fun value => !value.isEmpty && !value.contains '\n'

def occurrence : Schema :=
  .text "OccurrenceId" fun value => !value.isEmpty
    && value.all fun (c : Char) => c.isAlphanum || "_./:-".contains c

def orientation : Schema :=
  .record "Orientation" true [need "receipt" evidence, need "layout_inspected" (.literal [true]),
    need "governing_documents_read" (.literal [true]), need "markdown_paths_scanned" (.literal [true]),
    need "unfamiliar_files_opened" (.literal [true]), need "relevant_documents_read" (.literal [true])]

def command : Schema :=
  .refine (.record "NativeCommand" true [need "argv" (.list string), need "expected_result" evidence,
    need "result_log" evidence,
    need "bound" (.record "ProcessBound" true [need "seconds" (.integer 1),
      need "source" (among ["focused-default", "native-preparation", "frozen-graph", "accepted-measured-plan"])])])
    fun record =>
    if (rows (get record "argv")).isEmpty || (rows (get record "argv")).any (fun part => blank (text part)) then
      some "The declared advance argv must be exact and complete"
    else none

def recovery : Schema :=
  .union [.record "NextRoute" true [kind "next", need "run" runId],
    .record "ResumeRoute" true [kind "resume", need "run" runId]]

/-- One name against one part of a pattern, where `*` stands for any text without a `/`. -/
def named : List Char → List Char → Bool
  | [], [] => true
  | [], _ :: _ => false
  | '*' :: rest, [] => named rest []
  | '*' :: rest, c :: more => named rest (c :: more) || named ('*' :: rest) more
  | _ :: _, [] => false
  | p :: rest, c :: more => p == c && named rest more
termination_by pattern name => pattern.length + name.length

/-- A path against a pattern, both as lists of names. `**` stands for any number of names. What lies below a matched
directory matches too. `above` is the answer when the path ends first, thus when the pattern may lie below it. -/
def along (above : Bool) : List String → List String → Bool
  | [], _ => true
  | "**" :: rest, [] => along above rest [] || above
  | "**" :: rest, name :: more => along above rest (name :: more) || along above ("**" :: rest) more
  | _ :: _, [] => above
  | part :: rest, name :: more => named part.toList name.toList && along above rest more
termination_by pattern path => pattern.length + path.length

/-- Whether an assigned path, which can be a pattern, contains this file. -/
def assigns (pattern path : String) : Bool := along false (pattern.splitOn "/") (path.splitOn "/")

/-- Whether an owner surface lies in an assigned path or contains it. -/
def covers (surface path : String) : Bool := along true (path.splitOn "/") (surface.splitOn "/")

theorem along_above (pattern path : List String) (found : along false pattern path = true) :
    along true pattern path = true := by
  fun_induction along false pattern path <;> simp_all [along]
  rcases found with found | found <;> simp_all

theorem assigned_covered (pattern path : String) (found : assigns pattern path = true) :
    covers path pattern = true := along_above _ _ found

def complete (record : Json) : Option String :=
  if (rows (get record "assigned_paths")).isEmpty then some "The operation contract needs assigned paths"
  else if !(rows (get record "assigned_paths")).any (fun path => covers (text (get record "owner_surface")) (text path)) then
    some "The operation contract owner surface must come from its assigned paths"
  else if get record "kind" == .str "corrective-implementation" && get record "prior_failure" == .null then
    some "A corrective contract needs the retained hook failure"
  else if get record "kind" == .str "initial-implementation" && get record "prior_failure" != .null then
    some "An initial contract cannot claim a prior hook failure"
  else none

def operation : Schema :=
  .refine (.record "DelegatedOperationContract" true [
    preset "kind" (among ["initial-implementation", "corrective-implementation"]) "initial-implementation",
    need "work_type" workflowId, need "run" runId, need "occurrence" occurrence, need "holder" holder,
    need "checkout" .path, need "orientation" orientation, need "owner_surface" repositoryPath,
    need "assigned_paths" (.list repositoryPath), need "advance" command, need "commission_sha256" sha,
    need "recovery" recovery, preset "prior_failure" (.optional evidence) .null]) complete

def persisted : Schema :=
  .record "PersistedOperationContract" true [need "contract" operation, need "sha256" sha]

def turn : Schema :=
  .record "TurnObservation" true [need "state" (among ["running", "idle", "ended"]),
    need "orientation_complete" .flag, need "owner_surface_inspected" .flag,
    need "scoped_writes_used" (.integer 0), need "advance_attempted" .flag,
    need "repeated_or_unrelated_activity" .flag, preset "result" (.optional evidence) .null,
    preset "blocker" (.optional evidence) .null]

def contracted : Schema :=
  .union [
    .record "InitialImplementationContract" true [kind "initial-implementation", need "orientation" orientation,
      need "owner_surface" repositoryPath, need "assigned_paths" (.list repositoryPath), need "advance" command],
    .record "CorrectiveImplementationContract" true [kind "corrective-implementation",
      need "prior_failure" evidence, need "owner_surface" repositoryPath,
      need "assigned_paths" (.list repositoryPath), need "advance_or_resume" command],
    .record "ArtifactOperationContract" true [
      need "kind" (among ["specification", "planning", "prose", "independent-review"]),
      need "required_result" evidence, need "operations" (.list command)],
    .record "NativeOperationContract" true [
      need "kind" (among ["focused-check", "native-preparation", "build", "export", "proof", "native-shell",
        "mathematical-candidates"]),
      need "command" command, preset "candidate_limit" (.optional (.integer 1)) .null]]

def observedOperation : Schema :=
  .record "OperationObservation" true [
    need "occurrence" (.optional (.record "NativeOccurrence" true [need "run" runId,
      need "occurrence" occurrence, need "holder" session, need "parent" session, need "checkout" .path,
      need "operation" contracted, need "recovery" recovery])),
    need "turn" turn,
    preset "actual_job" (.optional (.record "ActualJob" true [need "session_id" session, need "run" runId,
      need "occurrence" occurrence, need "kind" string, need "status" (among ["running"]),
      need "operation" command, need "elapsed_seconds" (.integer 0)])) .null]

def whole : Schema := .integer (-9223372036854775808)

def jobRecord : Schema :=
  .record "NativeJobRecord" false [need "id" string, need "sessionID" session,
    preset "childSessionID" (.optional session) .null, need "kind" string, need "status" string,
    need "time" (.record "NativeJobTime" false [need "started" whole])]

def persistedObservation : Schema :=
  .refine (.record "PersistedOperationObservation" true [preset "persisted" (.optional persisted) .null,
    preset "holder" (.optional session) .null, preset "parent" (.optional session) .null, need "turn" turn,
    preset "attempted" (.optional (.record "AttemptedNativeOperation" true [need "session_id" session,
      need "run" runId, need "occurrence" occurrence, need "operation" command])) .null,
    preset "job" (.optional jobRecord) .null,
    preset "elapsed_seconds" (.optional (.integer 0)) .null]) fun record =>
    if (get record "job" == .null) != (get record "elapsed_seconds" == .null) then
      some "A job observation needs its elapsed seconds"
    else none

def inventory : Schema :=
  .refine (.record "LegacyMigrationInventory" true [need "roots" (.list session),
    need "old_roots_inactive_and_archived" .flag, need "returns_consumed_or_replacements_live" .flag,
    need "unfinished_owned_automations" (.integer 0),
    need "attended_unrelated_active_work_preserved" .flag, need "source_preserved" .flag]) fun record =>
    if (rows (get record "roots")).length != 2 then some "Two legacy roots are required" else none

def sealed : Schema := .record "SealedCommission" true [need "commission" commission, need "sha256" sha]

end OpenMath.Contract
