import Wire

open Lean

namespace OpenMath.Contract

open Wire

inductive Schema where
  | text (name : String) (fits : String → Bool)
  | path
  | literal (values : List Json)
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

theorem review_user_refused {record : Json} (ok : admitted record = none) :
    (get record "repair_workflow" == .str "review") = false := by
  unfold admitted admittedBy at ok
  repeat (split at ok <;> try contradiction)
  simp_all

def sealed : Schema := .record "SealedCommission" true [need "commission" commission, need "sha256" sha]

end OpenMath.Contract
