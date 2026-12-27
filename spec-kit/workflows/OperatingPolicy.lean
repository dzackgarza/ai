import TaskRouting
import TaskEstimation
import Socratic
import Generate
import Intake
import Table

namespace Policy

open OpenMath OpenMath.Execution

inductive QuestionResult where
  | answerOnly | answerAndRepair | explainCauseAndRepair
  deriving Repr, DecidableEq

inductive QuestionFact where
  | why | complaint | unfinished
  deriving Repr, DecidableEq

def questionTree : DecisionTree QuestionFact QuestionResult :=
  .ask .why (.leaf .explainCauseAndRepair)
    (.ask .complaint (.leaf .answerAndRepair)
      (.ask .unfinished (.leaf .answerAndRepair) (.leaf .answerOnly)))

def question (asksWhyAgentActed complaintAfterFailure answerExposesUnfinishedAssignment : Bool) :
    QuestionResult :=
  questionTree.eval fun
    | .why => asksWhyAgentActed
    | .complaint => complaintAfterFailure
    | .unfinished => answerExposesUnfinishedAssignment

theorem stop_iff (why complaint gap : Bool) :
    question why complaint gap = .answerOnly ↔ why = false ∧ complaint = false ∧ gap = false := by
  cases why <;> cases complaint <;> cases gap <;> decide

inductive Delivery where
  | workflowCheckpoint | directDocsSkipCI | directWithHooks
  deriving Repr, DecidableEq, Lean.ToJson

inductive DeliveryFact where
  | direct | docsOnly
  deriving Repr, DecidableEq

def deliveryTree : DecisionTree DeliveryFact Delivery :=
  .ask .direct (.ask .docsOnly (.leaf .directDocsSkipCI) (.leaf .directWithHooks))
    (.leaf .workflowCheckpoint)

def delivery (r : Route) (docsOnly : Bool) : Delivery :=
  deliveryTree.eval fun
    | .direct => r == .direct
    | .docsOnly => docsOnly

theorem skip_iff (r : Route) (docs : Bool) :
    delivery r docs = .directDocsSkipCI ↔ r = .direct ∧ docs = true := by
  cases r <;> cases docs <;> decide

inductive Evidence where
  | absent | stale | incomplete | invalid | current
  deriving Repr, DecidableEq, Lean.FromJson

inductive ReviewAction where
  | obtainEvidence | correctAndReview | handleDebtAndContinue | assignOwnerAndContinue | proceed
  deriving Repr, DecidableEq, Lean.ToJson

inductive Review where
  | design | specification | plan | contribution | research | analysis | decomposition
  deriving Repr, DecidableEq, Lean.FromJson

inductive ReviewFact where
  | current | holding | capped | limitReached | other
  deriving Repr, DecidableEq

def reviewTree : DecisionTree ReviewFact ReviewAction :=
  .ask .current
    (.ask .holding
      (.ask .capped
        (.ask .limitReached (.leaf .assignOwnerAndContinue) (.leaf .correctAndReview))
        (.leaf .correctAndReview))
      (.ask .other (.leaf .handleDebtAndContinue) (.leaf .proceed)))
    (.leaf .obtainEvidence)

def review (kind : Review) (evidence : Evidence) (rounds : Nat)
    (holding otherFindings : Bool) : ReviewAction :=
  reviewTree.eval fun
    | .current => evidence == .current
    | .holding => holding
    | .capped => [.design, .specification, .plan].contains kind
    | .limitReached => decide (3 ≤ rounds)
    | .other => otherFindings

theorem evidence_required (k : Review) (e : Evidence) (n : Nat) (h d : Bool) :
    review k e n h d = .obtainEvidence ↔ e ≠ .current := by
  by_cases limit : n ≥ 3 <;> cases e <;> cases k <;> cases h <;> cases d <;>
    simp [review, reviewTree, limit]

theorem acceptance_uncapped (k : Review) (n : Nat) (d : Bool)
    (h : k = .contribution ∨ k = .research) :
    review k .current n true d = .correctAndReview := by
  rcases h with rfl | rfl <;> rfl

inductive EscalationFact where
  | decided | inScope | changesAction | reversible | urgent | important | agentCanResolve
  deriving Repr, DecidableEq

def escalationTree : DecisionTree EscalationFact Bool :=
  let stop := DecisionTree.leaf (Q := EscalationFact) false
  .ask .decided stop
    (.ask .inScope
      (.ask .changesAction
        (.ask .reversible stop
          (.ask .urgent
            (.ask .important (.ask .agentCanResolve stop (.leaf true)) stop) stop)) stop) stop)

def askOwner (decidedByAuthority inScope changesAction reversible urgent important
    agentCanResolve : Bool) : Bool :=
  escalationTree.eval fun
    | .decided => decidedByAuthority
    | .inScope => inScope
    | .changesAction => changesAction
    | .reversible => reversible
    | .urgent => urgent
    | .important => important
    | .agentCanResolve => agentCanResolve

inductive NotificationFact where
  | asked | goalReached | needsOwner
  deriving Repr, DecidableEq

def notificationTree : DecisionTree NotificationFact Bool :=
  .ask .asked (.leaf true)
    (.ask .goalReached (.leaf true) (.ask .needsOwner (.leaf true) (.leaf false)))

def notifyOwner (asked goalReached needsOwner : Bool) : Bool :=
  notificationTree.eval fun
    | .asked => asked
    | .goalReached => goalReached
    | .needsOwner => needsOwner

theorem ask_iff (a b c d e f g : Bool) :
    askOwner a b c d e f g = true ↔ ¬a ∧ b ∧ c ∧ ¬d ∧ e ∧ f ∧ ¬g := by
  cases a <;> cases b <;> cases c <;> cases d <;> cases e <;> cases f <;> cases g <;> decide

theorem notify_iff (a b c : Bool) : notifyOwner a b c = true ↔ a ∨ b ∨ c := by
  cases a <;> cases b <;> cases c <;> decide

theorem escalation_requires_owner (a b c d e f g : Bool)
    (h : askOwner a b c d e f g) : a = false ∧ g = false := by
  simp only [ask_iff, Bool.not_eq_true] at h
  exact ⟨h.1, h.2.2.2.2.2.2⟩

theorem unsolicited_iff (goal needsOwner : Bool) :
    notifyOwner false goal needsOwner ↔ goal ∨ needsOwner := by
  simp [notify_iff]

inductive FailureEvidence where
  | oneEnvironment | code | environmentOwnerControlled | externalConstraint | controlUnverified
  deriving Repr, DecidableEq, Lean.FromJson

inductive FailureAction where
  | compareMainOnDeclaredHost | diagnoseOnly | regressionFirst | repairOrFileAtOwner
  | recordConstraint | reportUnknownControl
  deriving Repr, DecidableEq

inductive FailureFact where
  | isolated | code | ownerControlled | external | diagnosisOnly
  deriving Repr, DecidableEq

def failureTree : DecisionTree FailureFact FailureAction :=
  .ask .isolated (.leaf .compareMainOnDeclaredHost)
    (.ask .code (.ask .diagnosisOnly (.leaf .diagnoseOnly) (.leaf .regressionFirst))
      (.ask .ownerControlled (.ask .diagnosisOnly (.leaf .diagnoseOnly) (.leaf .repairOrFileAtOwner))
        (.ask .external (.leaf .recordConstraint) (.leaf .reportUnknownControl))))

def failure (e : FailureEvidence) (diagnosisOnly : Bool) : FailureAction :=
  failureTree.eval fun
    | .isolated => e == .oneEnvironment
    | .code => e == .code
    | .ownerControlled => e == .environmentOwnerControlled
    | .external => e == .externalConstraint
    | .diagnosisOnly => diagnosisOnly

theorem repair_requires_attribution (e : FailureEvidence) (d : Bool) :
    (failure e d = .regressionFirst ∨ failure e d = .repairOrFileAtOwner) ↔
      (e = .code ∨ e = .environmentOwnerControlled) ∧ d = false := by
  cases e <;> cases d <;> decide

inductive ReviewOwner where
  | clerk | rack | independentSubagent
  deriving Repr, DecidableEq, Lean.ToJson

inductive ReviewerFact where
  | registered | rackAvailable
  deriving Repr, DecidableEq

def reviewerTree : DecisionTree ReviewerFact ReviewOwner :=
  .ask .registered (.leaf .clerk)
    (.ask .rackAvailable (.leaf .rack) (.leaf .independentSubagent))

def reviewer (k : Review) (rackAvailable : Bool) : ReviewOwner :=
  reviewerTree.eval fun
    | .registered => k == .contribution || k == .research
    | .rackAvailable => rackAvailable

theorem registered_verdict_iff (k : Review) (available : Bool) :
    reviewer k available = .clerk ↔ k = .contribution ∨ k = .research := by
  cases k <;> cases available <;> decide

theorem cap_iff (k : Review) (n : Nat) (d : Bool) :
    review k .current n true d = .assignOwnerAndContinue ↔
      (k = .design ∨ k = .specification ∨ k = .plan) ∧ 3 ≤ n := by
  by_cases limit : 3 ≤ n <;> cases k <;> simp [review, reviewTree, limit]

def source : Route → Option Workflow
  | .direct => none
  | .«owner-sdd» => some Definitions.OwnerSdd.workflow
  | .«source-transfer» => some Definitions.SourceTransfer.workflow
  | .«mathematical-monograph» => some Definitions.MathematicalMonograph.workflow
  | .writingDraft | .writingReview => some Definitions.Writing.workflow
  | .«research-plan» => some Definitions.ResearchPlan.workflow
  | .«research-task» => some Definitions.ResearchTask.workflow

def intake : Route → Option String
  | .writingDraft => some "draft"
  | .writingReview => some "review"
  | _ => none

def acceptsChoice (w : Workflow) (gate choice : String) : Bool :=
  w.nodes.any fun
    | .gate id g => id == gate && (g.first :: g.alternatives).contains choice
    | _ => false

def bound (r : Route) : Bool :=
  match source r with
  | none => r == .direct
  | some w =>
    r != .direct && Table.workflows.contains w.id &&
    (Generate.catalog.countP (fun entry => entry.2.id == w.id) == 1) &&
    match intake r with
    | none => true
    | some choice => acceptsChoice w "intake" choice

set_option maxRecDepth 16384 in
theorem bound_for_every_route (r : Route) : bound r = true := by
  cases r <;> decide +kernel

set_option maxRecDepth 16384 in
theorem owner_choices_bound (stage : Intake.Route) (intent : Intake.Intent) :
    acceptsChoice Definitions.OwnerSdd.workflow "intake" stage.name = true ∧
    ∀ choice, intent.authorization = some choice →
      acceptsChoice Definitions.OwnerSdd.workflow "authorization" choice = true := by
  constructor
  · cases stage <;> decide +kernel
  · cases intent <;> simp [Intake.Intent.authorization] <;> decide +kernel

def actions (w : Workflow) : List String :=
  w.steps.filterMap fun
    | .gate k _ | .shell k _ => some k
    | _ => none

def obligations (w : Workflow) : List Paths.Promise :=
  w.guarantees ++ (actions w).map fun k =>
    ⟨s!"A successful run completed {k}", [], .since k ""⟩

def accepts (w : Workflow) (decoded : Code) : Bool :=
  decide (decoded = w.code) && w.mandates && !(obligations w).isEmpty &&
    (obligations w).all (·.held decoded)

theorem visible_steps (rs : List Receipt) :
    Paths.steps (rs.filter visible) = Paths.steps rs := by
  unfold Paths.steps
  induction rs with
  | nil => rfl
  | cons r rs ih =>
    cases r with
    | move o result => cases o <;> simp_all [List.filter_cons, visible]
    | _ => simp_all [List.filter_cons, visible]

theorem successful_run {w : Workflow} {decoded : Code} (checked : accepts w decoded)
    {env out : Env} (fresh : ∀ k, k.startsWith "inputs." = false → env k = "")
    {trace : List Receipt}
    (ran : runVisible (start decoded env) trace = some (.active ⟨[],out⟩))
    (good : out "$failed" = "") :
    decoded = w.code ∧ w.mandates = true ∧ obligations w ≠ [] ∧
    ∀ p ∈ obligations w, p.claim.holds (·.holds out (Paths.steps trace)) = true := by
  obtain ⟨⟨full, projection, replayed⟩, _⟩ := (runVisible_exact _ _ _).mp ran
  simp only [accepts, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true'] at checked
  refine ⟨checked.1.1.1, checked.1.1.2, ?_, ?_⟩
  · intro empty
    have nonempty := checked.1.2
    simp [empty] at nonempty
  intro p hp
  rw [← projection, visible_steps]
  exact Paths.conclusion (List.all_eq_true.mp checked.2 p hp) fresh replayed good

def covers (decoded : List (String × Code)) (w : Workflow) : Bool :=
  (decoded.lookup w.id).any (accepts w)

theorem catalog_run {decoded : List (String × Code)}
    (validated : Generate.catalog.all (fun entry => covers decoded entry.2) = true)
    {entry : String × Workflow} (member : entry ∈ Generate.catalog)
    {code : Code} (selected : decoded.lookup entry.2.id = some code)
    {env out : Env} (fresh : ∀ k, k.startsWith "inputs." = false → env k = "")
    {trace : List Receipt}
    (ran : runVisible (start code env) trace = some (.active ⟨[],out⟩))
    (good : out "$failed" = "") :
    ∀ p ∈ entry.2.guarantees, p.claim.holds (·.holds out (Paths.steps trace)) = true := by
  have checked : covers decoded entry.2 = true := List.all_eq_true.mp validated entry member
  simp only [covers, selected, Option.any] at checked
  intro p hp
  exact (successful_run checked fresh ran good).2.2.2 p (List.mem_append_left _ hp)

def audit (documents : Lean.Json) : IO Unit := do
  let decoded ← IO.ofExcept (OpenMath.load documents)
  let catalog := Generate.catalog.map Prod.snd
  let ids := catalog.map (·.id)
  unless (decoded.map Prod.fst).mergeSort == ids.mergeSort && ids.mergeSort == Table.workflows.mergeSort &&
      decide ids.Nodup do throw (IO.userError "Workflow inventory differs from the native catalogue")
  for w in catalog do
    IO.ofExcept w.validate
    IO.ofExcept (checkWorkflowFlow w)
    let some code := decoded.lookup w.id | throw (IO.userError w.id)
    let some document := (Wire.rows documents).find? (fun d =>
      Wire.get (Wire.get d "workflow") "id" == .str w.id) | throw (IO.userError w.id)
    let emitted ← IO.ofExcept (Lean.Json.parse w.document.compress)
    unless document.compress == emitted.compress do throw (IO.userError s!"{w.id}: export differs")
    unless covers decoded w do
      for p in obligations w do
        unless p.held code do throw (IO.userError s!"{w.id}: {p.says} {p.counterexample code}")
      throw (IO.userError s!"{w.id}: control flow, coverage or mandatory step mismatch")
    IO.println s!"{w.id} {w.version} {(obligations w).length} obligations"

theorem source_member {r : Route} {w : Workflow} (h : source r = some w) :
    w ∈ Generate.catalog.map Prod.snd := by
  cases r <;> simp only [source, Option.some.injEq, reduceCtorEq] at h
  all_goals
    subst w
    simp [Generate.catalog]

theorem assignment_run (a : Assignment) {r : Route} (selected : r ∈ a.routes)
    {w : Workflow} (native : source r = some w)
    {decoded : List (String × Code)}
    (validated : Generate.catalog.all (fun entry => covers decoded entry.2) = true)
    {code : Code} (loaded : decoded.lookup w.id = some code)
    {env out : Env} (fresh : ∀ k, k.startsWith "inputs." = false → env k = "")
    {trace : List Receipt}
    (ran : runVisible (start code env) trace = some (.active ⟨[],out⟩))
    (good : out "$failed" = "") :
    a.routes.any (fun route => (source route).any (·.id == w.id)) = true ∧
    ∀ p ∈ w.guarantees, p.claim.holds (·.holds out (Paths.steps trace)) = true := by
  refine ⟨List.any_eq_true.mpr ⟨r, selected, by simp [native]⟩, ?_⟩
  obtain ⟨entry, member, rfl⟩ := List.mem_map.mp (source_member native)
  exact catalog_run validated member loaded fresh ran good

theorem every_task_bound (a : Assignment) (ready : a.observations = []) (t : Task)
    (h : t ∈ a.parts) :
    ∃ s ∈ a.selections, a.resolve t = .ok s ∧
      match s with
      | .route r => r ∈ a.routes ∧ bound r = true
      | .existing id => id ∈ a.runs
      | .originalTasks => a.routes ≠ [] ∨ a.runs ≠ [] := by
  obtain ⟨complete, original, _⟩ := a.observations_iff.mp ready
  obtain ⟨s, selected⟩ := a.resolved complete h
  have mem := a.selection_mem h selected
  refine ⟨s, mem, selected, ?_⟩
  cases s with
  | route r => exact ⟨List.mem_filterMap.mpr ⟨_, mem, rfl⟩, bound_for_every_route r⟩
  | existing => exact List.mem_eraseDups.mpr (List.mem_filterMap.mpr ⟨_, mem, rfl⟩)
  | originalTasks => exact original

theorem no_assumed_exemption (a : Assignment) (work : a.read .preparation = some false)
    (content : a.read .unchanged = some false) (tokens : a.estimate = none) (size : a.size = none) :
    trivialTree.resolve a.read = .error .focused := by
  have unknown : a.read .focused = none := by simp [Assignment.read, tokens, size]
  simp [trivialTree, DecisionTree.resolve, work, content, unknown]

def Assignment.checkpoint (a : Assignment) : Option Delivery :=
  if a.observations.isEmpty then
    some (if a.runs.isEmpty && a.routes.all (· == .direct) then delivery .direct a.documentsOnly
      else .workflowCheckpoint)
  else none

theorem mixed_checkpoint (a : Assignment) (ready : a.observations = []) (r : Route)
    (mem : r ∈ a.routes) (h : r ≠ .direct) :
    a.checkpoint = some .workflowCheckpoint := by
  have notAll : a.routes.all (· == .direct) ≠ true :=
    fun all => h (eq_of_beq (List.all_eq_true.mp all r mem))
  simp [Assignment.checkpoint, ready, notAll]

theorem recorded_run_owns_checkpoint (a : Assignment) (ready : a.observations = [])
    (t : Task) (member : t ∈ a.parts) (id : RunId) (recorded : t.run = some id) :
    id ∈ a.runs ∧ a.checkpoint = some .workflowCheckpoint := by
  have mem := a.existing_run t member id recorded
  have ne : a.runs ≠ [] := by intro h; simp [h] at mem
  exact ⟨mem, by simp [Assignment.checkpoint, ready, List.isEmpty_iff, ne]⟩

structure Destination where
  route : Route
  workflow : Option String
  intake : Option String
  authorization : Option String
  inputs : List String
  deriving Lean.ToJson

def Assignment.destination (a : Assignment) (r : Route) : Destination :=
  match source r with
  | none => ⟨r, none, none, none, []⟩
  | some w =>
    let stage := if r == .«owner-sdd» then a.stage.toOption.join.map Intake.Route.name else intake r
    let authorization := if r == .«owner-sdd» then a.software.bind Intake.Intent.authorization else none
    ⟨r, some w.id, stage, authorization, w.inputs.filterMap fun
      | .required k _ | .choice k _ => some k
      | .optional .. => none⟩

open Lean in
def fieldInputs : String → Json
  | "estimate" => json% { "anyOf": [
      {"estimate": {"taskTokens": "positiveInteger", "contextTokens": "positiveInteger"}},
      {"size": $(toJson [Estimation.Size.xs, .s, .m, .l, .xl])}] }
  | "mode" => toJson [Mode.preparation, .spike, .mvp, .maintenance, .development, .longTail]
  | "complexity" | "drift" | "ambiguity" => toJson [Rating.low, .moderate, .high]
  | "specification" => toJson [Specification.absent, .partial, .detailed]
  | "plan" | "checklist" | "tasks" => toJson [Currency.stale, .current]
  | "rest" => json% [{"bucket": "Bucket", "operation": "Operation"}]
  | _ => toJson [true, false]

inductive Dispatch where
  | observe (fields : List String) (inputs : Lean.Json)
  | ready (destinations : List Destination) (runs : List RunId) (checkpoint : Delivery)
  deriving Lean.ToJson

def Assignment.dispatch (a : Assignment) : Dispatch :=
  match a.checkpoint with
  | none => .observe a.observations (Lean.Json.mkObj (a.observations.map fun k => (k, fieldInputs k)))
  | some d => .ready (a.routes.eraseDups.map a.destination) a.runs d

theorem dispatch_iff (a : Assignment) :
    (∃ ds d, a.dispatch = .ready ds a.runs d) ↔ a.observations = [] := by
  simp [Assignment.dispatch, Assignment.checkpoint, List.isEmpty_iff]
  split <;> simp_all

def taskCatalogue : Lean.Json := Lean.Json.mkObj [
  ("buckets", .arr (Bucket.all.toArray.map fun b => Lean.Json.mkObj [
    ("number", Lean.toJson (b.ctorIdx + 1)), ("family", Lean.toJson b.profile.1),
    ("bucket", Lean.toJson b), ("work", Lean.toJson b.profile.2),
    ("routes", Lean.toJson b.profile.2.possibleRoutes)])),
  ("operations", .arr (Operation.all.toArray.map fun op => Lean.Json.mkObj [
    ("operation", Lean.toJson op), ("outcome", Lean.toJson op.outcome)])),
  ("targets", .arr (Target.all.toArray.map fun t => Lean.Json.mkObj [
    ("target", Lean.toJson t), ("routes", Lean.toJson t.work.possibleRoutes)]))]

def Assignment.result (a : Assignment) : Lean.Json :=
  let tasks := a.parts.map fun t =>
    let item := Lean.Json.mkObj [
      ("task", Lean.toJson t), ("family", Lean.toJson t.bucket.profile.1),
      ("work", Lean.toJson t.work), ("outcome", Lean.toJson t.operation.outcome)]
    match a.resolve t with
    | .ok (.route route) => item.setObjVal! "route" (Lean.toJson route)
    | .ok (.existing _) | .ok .originalTasks => item
    | .error q => item.setObjVal! "observe" (Lean.toJson q.field)
  (Lean.toJson a.dispatch).setObjVal! "tasks" (Lean.toJson tasks)

inductive Answer where
  | literal | missing | incorrect | incomplete
  deriving DecidableEq, Lean.FromJson

structure Exchange where
  asksWhyAgentActed : Bool
  complaintAfterFailure : Bool
  assignedByOwner : Bool
  presentedAsComplete : Bool
  answer : Answer
  deriving Lean.FromJson

def Exchange.result (x : Exchange) : QuestionResult :=
  question x.asksWhyAgentActed x.complaintAfterFailure
    (x.assignedByOwner && x.presentedAsComplete && x.answer != .literal)

theorem complaint_never_stops (x : Exchange) (h : x.complaintAfterFailure) :
    x.result ≠ .answerOnly := by
  intro stop
  exact Bool.noConfusion (h.symm.trans ((stop_iff _ _ _).mp stop).2.1)

theorem unrelated_gap_stops (x : Exchange) (why : x.asksWhyAgentActed = false)
    (heat : x.complaintAfterFailure = false) (other : x.assignedByOwner = false) :
    x.result = .answerOnly := by
  simp [Exchange.result, question, questionTree, why, heat, other]

inductive FindingKind where
  | substantive | wording | ambiguousTerm | locator | citation | example
  | alternative | unstatedCase | equivalentReadings
  deriving DecidableEq, Lean.FromJson

structure Finding where
  id : String
  source : String
  kind : FindingKind
  outcome : Bool
  consequence : Bool
  shortEdit : Bool
  assignedOwner : Option String
  deriving Lean.FromJson

def Finding.holds (f : Finding) : Bool :=
  f.kind == .substantive && f.outcome && f.consequence

inductive Disposition where
  | correct | assignOwner | editNow | keepInFiledReview | enterDebt
  deriving DecidableEq, Lean.ToJson

structure ReviewRecord where
  kind : Review
  evidence : Evidence
  rounds : Nat
  findings : List Finding
  rackAvailable : Bool
  deriving Lean.FromJson

def ReviewRecord.action (r : ReviewRecord) : ReviewAction :=
  review r.kind r.evidence r.rounds (r.findings.any Finding.holds)
    (r.findings.any fun f => !f.holds)

theorem contribution_holding_requires_review (r : ReviewRecord)
    (kind : r.kind = .contribution) (valid : r.evidence = .current)
    (f : Finding) (member : f ∈ r.findings) (holding : f.holds) :
    r.action = .correctAndReview := by
  have found : r.findings.any Finding.holds := List.any_eq_true.mpr ⟨f, member, holding⟩
  unfold ReviewRecord.action
  rw [kind, valid, found]
  exact acceptance_uncapped _ _ _ (.inl rfl)

def ReviewRecord.disposition (r : ReviewRecord) (f : Finding) : Disposition :=
  if f.holds then
    if r.action == .assignOwnerAndContinue then .assignOwner else .correct
  else if f.shortEdit then .editNow
  else if r.kind == .contribution then .keepInFiledReview else .enterDebt

def ReviewRecord.decisions (r : ReviewRecord) : List (String × Disposition) :=
  if r.evidence == .current then r.findings.map fun f => (f.id, r.disposition f)
  else []

def ReviewRecord.ownersRecorded (r : ReviewRecord) : Bool :=
  r.findings.all fun f =>
    !f.holds || f.assignedOwner.any (fun name => !name.trimAscii.isEmpty)

theorem retains_findings (r : ReviewRecord) (valid : r.evidence = .current) :
    r.decisions.map Prod.fst = r.findings.map Finding.id := by
  simp [ReviewRecord.decisions, valid, Function.comp_def]

theorem debt_never_holds (r : ReviewRecord) (f : Finding) (debt : f.holds = false) :
    r.disposition f ≠ .correct ∧ r.disposition f ≠ .assignOwner := by
  simp [ReviewRecord.disposition, debt]
  split <;> simp_all
  split <;> simp_all

def ReviewRecord.result (r : ReviewRecord) : Except String Lean.Json := do
  if r.findings.any (fun f => f.id.trimAscii.isEmpty || f.source.trimAscii.isEmpty) ||
      !(r.findings.map Finding.id).Nodup then
    throw "Each finding needs a distinct ID and a source"
  return Lean.Json.mkObj [
    ("action", Lean.toJson r.action),
    ("reviewer", Lean.toJson (reviewer r.kind r.rackAvailable)),
    ("findings", Lean.toJson r.decisions)]

structure Report where
  decidedByAuthority : Bool
  inScope : Bool
  changesAction : Bool
  reversible : Bool
  urgent : Bool
  important : Bool
  agentCanResolve : Bool
  asked : Bool
  ownerResearchGoalReached : Bool
  deriving Lean.FromJson

def Report.needed (r : Report) :=
  askOwner r.decidedByAuthority r.inScope r.changesAction r.reversible r.urgent r.important
    r.agentCanResolve

def Report.send (r : Report) := notifyOwner r.asked r.ownerResearchGoalReached r.needed

theorem report_iff (r : Report) :
    r.send = true ↔ r.asked ∨ r.ownerResearchGoalReached ∨
      (¬r.decidedByAuthority ∧ r.inScope ∧ r.changesAction ∧ ¬r.reversible ∧
        r.urgent ∧ r.important ∧ ¬r.agentCanResolve) := by
  simp only [Report.send, notify_iff, Report.needed, ask_iff]

theorem visible_equivalence {w : Workflow} {code : Code} (checked : accepts w code)
    (env : Env) (trace : List Receipt) (last : Run) :
    runVisible (start code env) trace = some last ↔
    (∃ full, full.filter visible = trace ∧ replay (start w.code env) full = some last) ∧
      consume last internal = none := by
  have eq := of_decide_eq_true
    (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp checked).1).1).1
  rw [eq]
  exact runVisible_exact _ _ _

inductive Activity where
  | git | testFile | justfile | jsonYaml | skillFile | agentText
  | sshTmux | math | mathProse | mathObject | lean | pdf
  | zotero | game | design | colour | responsive | rendered
  | review | remediate | feedback | labels | external | install
  | memory | plan | specKit | transcript | chatOnSteroids | report
  | goal | coordination | workflow | copy | cli | correction
  | confusion | priorArt | toolRequest | parity | narration | instead
  deriving Repr, DecidableEq, Lean.FromJson

inductive Skill where
  | «git-guidelines» | «test-guidelines» | «justfile»
  | «config-file-editing» | «creating-skills» | «writing-for-agent-audiences»
  | «ssh-workstation-and-tmux» | «mathematics» | «mathematical-writing-policy»
  | «mathematics/objects-in-code» | «lean4» | «reading-pdfs»
  | «zotero» | «game-development» | «design-taste-frontend»
  | «design» | «responsive-design» | «reviewing-llm-code»
  | «anti-slop» | «policy-index» | «fixing-slop»
  | «pr-feedback-triage» | «label-routing» | «known-solution-first»
  | «tool-provisioning-and-environment-hygiene» | «system-conventions» | «agent-memory»
  | «speckit-plan» | «plan» | «reading-transcripts»
  | «response-preparation» | «writing-goals»
  | «procedure-enforcement» | «technical-copy» | «writing-scripts-and-cli-interfaces»
  | «handling-corrections» | «vault-maintenance»
  deriving Repr, DecidableEq, Lean.ToJson

inductive Duty where
  | load (skill : Skill)
  | agent024 | houseStyle | beforeLayout | colourEncoding
  | wideAndNarrow | renderAndNavigate | matchingSpecKit
  | coordinationRules | confusionReference | citeSurvey | existingToolsFirst
  | surveyOwner | resumeWork | requestedAlternative
  deriving Repr, DecidableEq, Lean.ToJson

inductive SkillFact where
  | vaultFailed
  deriving Repr, DecidableEq

def requirements : Activity → DecisionTree SkillFact (List Duty)
  | .git => .leaf [.load .«git-guidelines»]
  | .testFile => .leaf [.load .«test-guidelines»]
  | .justfile => .leaf [.load .«justfile»]
  | .jsonYaml => .leaf [.load .«config-file-editing»]
  | .skillFile => .leaf [.load .«creating-skills», .load .«writing-for-agent-audiences»]
  | .agentText => .leaf [.load .«writing-for-agent-audiences», .agent024]
  | .sshTmux => .leaf [.load .«ssh-workstation-and-tmux»]
  | .math => .leaf [.load .«mathematics»]
  | .mathProse => .leaf [.load .«mathematical-writing-policy», .houseStyle]
  | .mathObject => .leaf [.load .«mathematics/objects-in-code»]
  | .lean => .leaf [.load .«lean4»]
  | .pdf => .leaf [.load .«reading-pdfs»]
  | .zotero => .leaf [.load .«zotero»]
  | .game => .leaf [.load .«game-development»]
  | .design => .leaf [.load .«design-taste-frontend», .load .«design», .beforeLayout]
  | .colour => .leaf [.load .«design», .colourEncoding]
  | .responsive => .leaf [.load .«responsive-design», .wideAndNarrow]
  | .rendered => .leaf [.load .«design», .renderAndNavigate]
  | .review => .leaf [.load .«reviewing-llm-code», .load .«anti-slop», .load .«policy-index»]
  | .remediate => .leaf [.load .«fixing-slop»]
  | .feedback => .leaf [.load .«pr-feedback-triage»]
  | .labels => .leaf [.load .«label-routing»]
  | .external => .leaf [.load .«known-solution-first»]
  | .install => .leaf [.load .«tool-provisioning-and-environment-hygiene», .load .«system-conventions»]
  | .memory => .ask .vaultFailed
      (.leaf [.load .«agent-memory», .load .«vault-maintenance»])
      (.leaf [.load .«agent-memory»])
  | .plan => .leaf [.load .«speckit-plan», .load .«plan»]
  | .specKit => .leaf [.matchingSpecKit]
  | .transcript | .chatOnSteroids => .leaf [.load .«reading-transcripts»]
  | .report => .leaf [.load .«response-preparation»]
  | .goal => .leaf [.load .«writing-goals»]
  | .coordination => .leaf [.coordinationRules]
  | .workflow => .leaf [.load .«procedure-enforcement»]
  | .copy => .leaf [.load .«technical-copy»]
  | .cli => .leaf [.load .«writing-scripts-and-cli-interfaces»]
  | .correction => .leaf [.load .«handling-corrections»]
  | .confusion => .leaf [.confusionReference]
  | .priorArt => .leaf [.load .«known-solution-first», .citeSurvey]
  | .toolRequest => .leaf [.load .«known-solution-first», .existingToolsFirst]
  | .parity => .leaf [.load .«known-solution-first», .surveyOwner]
  | .narration => .leaf [.resumeWork]
  | .instead => .leaf [.requestedAlternative]

structure Activities where
  operations : List Activity
  vaultFailed : Option Bool
  deriving Lean.FromJson

def Activities.read (a : Activities) : SkillFact → Bool
  | .vaultFailed => a.vaultFailed.getD false

def Activities.duties (a : Activities) : List Duty :=
  (a.operations.flatMap fun op => (requirements op).eval a.read).eraseDups

theorem transcript_duties (source : Activity) (h : source = .transcript ∨ source = .chatOnSteroids)
    (vaultFailed : Option Bool) :
    (Activities.mk [source] vaultFailed).duties = [.load .«reading-transcripts»] := by
  rcases h with rfl | rfl <;> rfl

theorem duty_iff (a : Activities) (d : Duty) :
    d ∈ a.duties ↔ ∃ op ∈ a.operations, d ∈ (requirements op).eval a.read := by
  simp [Activities.duties]

theorem vault_iff (a : Activities) :
    .load .«vault-maintenance» ∈ a.duties ↔ .memory ∈ a.operations ∧ a.vaultFailed = some true := by
  rw [duty_iff]
  constructor
  · rintro ⟨op, mem, required⟩
    cases op <;> simp [requirements, Activities.read] at required
    exact ⟨mem, by cases h : a.vaultFailed with
      | none => simp [h] at required
      | some b => cases b <;> simp_all⟩
  · rintro ⟨mem, failed⟩
    exact ⟨.memory, mem, by simp [requirements, Activities.read, failed]⟩

inductive WorkFact where
  | verified | allLanded | untrackedResolved | overBudget | ownerPaused | authorizedStep
  | eventDue | requiresOwner
  deriving Repr, DecidableEq, Lean.FromJson

inductive NextAction where
  | conclude | preservePause | decompose | continueWork | causeAndVerify | askOwner | diagnoseBlocker
  | landFinishedTasks | accountForUntracked
  deriving Repr, DecidableEq, Lean.ToJson

def continuation : DecisionTree WorkFact NextAction :=
  .ask .ownerPaused (.leaf .preservePause)
    (.ask .verified
      (.ask .untrackedResolved
        (.ask .allLanded (.leaf .conclude) (.leaf .landFinishedTasks))
        (.leaf .accountForUntracked))
      (.ask .overBudget (.leaf .decompose)
        (.ask .authorizedStep (.leaf .continueWork)
          (.ask .eventDue (.leaf .causeAndVerify)
            (.ask .requiresOwner (.leaf .askOwner) (.leaf .diagnoseBlocker))))))

theorem completion_iff (read : WorkFact → Bool) :
    continuation.eval read = .conclude ↔
      ¬read .ownerPaused ∧ read .verified ∧ read .untrackedResolved ∧ read .allLanded := by
  simp only [continuation, DecisionTree.eval_ask, DecisionTree.eval_leaf]
  split <;> simp_all <;> repeat' split <;> simp_all

theorem work_precedes_escalation (read : WorkFact → Bool)
    (h : continuation.eval read = .askOwner) :
    read .authorizedStep = false ∧ read .eventDue = false ∧ read .requiresOwner = true := by
  simp only [continuation, DecisionTree.eval_ask, DecisionTree.eval_leaf] at h
  repeat' split at h
  all_goals simp_all

inductive PublicationFact where
  | upstream | settingsBlockMain | pushUnavailable | heavyCI
  deriving Repr, DecidableEq, Lean.FromJson

inductive Publication where
  | useOwnedSource | resolveSettings | ownedPullRequest | pushMain
  deriving Repr, DecidableEq, Lean.ToJson

def publication : DecisionTree PublicationFact Publication :=
  .ask .upstream (.leaf .useOwnedSource)
    (.ask .settingsBlockMain (.leaf .resolveSettings)
      (.ask .pushUnavailable (.leaf .ownedPullRequest)
        (.ask .heavyCI (.leaf .ownedPullRequest) (.leaf .pushMain))))

theorem no_upstream_proposal (read : PublicationFact → Bool) (h : read .upstream) :
    publication.eval read = .useOwnedSource := by
  simp [publication, h]

theorem owned_pr_iff (read : PublicationFact → Bool) :
    publication.eval read = .ownedPullRequest ↔
    ¬read .upstream ∧ ¬read .settingsBlockMain ∧
      (read .pushUnavailable ∨ read .heavyCI) := by
  simp only [publication, DecisionTree.eval_ask, DecisionTree.eval_leaf]
  repeat' split
  all_goals simp_all

namespace Procedure

inductive Rule where
  | scope | interpret | authority | cost | package | privilege | editing | deletion
  | history | branch | checks | feedback | heavyJob | scan | schedule | resume | cleanup
  | worktree | environment | architecture | implementation | model | tooling | guidance
  | record | findings | research | transfer | handoff | privacy | audio | tags
  | issueCorrection | hook | testimony | deliveryEvidence | bugReview | access | evidence
  | regression | contribution | reading | skills | memory | event | delegation
  deriving DecidableEq, Lean.FromJson, Lean.ToJson

inductive Fact where
  | namedByRequest | strictlyRequired | requiredByRepo | exampleMarker
  | continuationMarker | planConflictsWithHigherRule | ownerDecided | policyDecided
  | specDecided | planDecided | includedScriptedRoute | separatelyBilled | repoDependency
  | temporaryRunnerAvailable | systemPackageAvailable | privilegeRequired | passwordless
  | jsonOrYaml | symbolicRefactor | urlScreenshot | authorized | trashInstalled
  | destructiveGit | explicitlyRequested | editBlocksUpdate | hookRewrote | concurrent
  | interactingFiles | cheaperThanSerial | allPathsDocumentation | timedOut | failed
  | boundaryCheck | evidenceCurrent | broadCampaign | selectorAvailable
  | pressureMeasured | persistentFullStalls | canOffload | initialIndex
  | explicitVerification | trackingReliable | combinedLoadMeasured | quietComparisonMade
  | turnUnfinished | visibleOriginalPrompt | liveOrUserOwned | warmCacheNeeded
  | disposableVerified | ownTemporaryCheckout | committed | pushVerified
  | undeclaredHostRequirement | researchComputation | needsFullSage | smallImageExists
  | canShareVenv | significantDesign | alreadyPlanned | ownerChose | surveyComplete
  | existingSolution | fitsDirectly | referenceExists | ownerApproved | engineOwnsMachine
  | stateful | decision | thirdScriptUse | reachableByAgent | agentWork | researchInquiry
  | ownerPreference | pastChange | externalTrap | durableInvariant | openObligation
  | changingInventory | durableLesson | actingNow | deferred | documentRequested
  | durableUse | privateMaterial | mathematical | sourcesPreserved | publishedAtOwner
  | transferring | inputsDelivered | ambientTaskRecorded | completionCriteriaRecorded
  | verifiedStatusRecorded | rankedWorkRecorded | privateMessage | permissionToQuote
  | nativeListeningSucceeded | shortClipTried | substantiveMath | completeLiteralAnswer
  | editingBody | activelyMisleading | editingDirective | agentCanAct | curatedInput
  | inputsChanged | evidenceComplete | evidenceValid | coversFinalContribution
  | localReview | toolReported | thirdPartySource | forkFits | factObserved
  | supportedInference | reportedBehaviorReproduced | realPathTestWritten
  | failureDemonstrated | redLanded | fixApplied | policyIdsMissing | nonobviousRule
  | regressionRun | regressionPassed | layoutInspected | governingFilesRead
  | markdownScanned | wikiCovered | planningWork | discussionsRead | codeWork
  | designSourcesRead | cliAvailable | alreadyLoaded | memoryRequested
  | durableExpectation | eventStarted | durationExceeded | resultAvailable
  | eventSucceeded | sharedBudgetSet | selectorAndBoundSet | logsAndBuildOwnerSet
  deriving DecidableEq, Lean.FromJson, Lean.ToJson

inductive Action where
  | perform | exclude | applyPrinciple | enumeratePattern | readLiterally
  | returnToPlanning | followOwner | followPolicy | followSpec | implementPlan
  | applyReportDecision | useScript | useIncludedRoute | addManagedAndCommitLocks
  | runTemporary | installSystem | buildFromSource | useNoninteractiveSudo
  | giveExactCommand | runUnprivileged | editWithStructuredTool | useSyntaxTreeOrLsp
  | useShotScraper | editNativeSource | useTrash | reportMissingTrash | preserve
  | commitAsIsThenMergeMain | restageAndCommit | useCheckpoint | branchPermitted
  | advanceWorkflow | correctAndReview | assignReviewOwners
  | serializeOnMain | skipHooksAndCi | useHooksAndCi | inspectLoadLogsAndRepair
  | readCompleteEvidence | workflowRunsAcceptance | reuseEvidence | scheduleAtMilestone
  | runFocusedCase | addSelector | pauseOwnBatchAndOffload | pauseOwnBatchAndDefer
  | runWithinSharedBudget | measureHostPressure | fullScan | measureRepeatAndReuse
  | recoveryScan | enableSchedule | compareQuietAndScheduled | measureCombinedLoad
  | resumeOriginalThread | recoverTerminalInput | leaveFinishedThread | cleanOutsideHooks
  | trashAndPrune | verifyPush | declareEnvironment | useSageContainer | useSmallImage
  | addSmallImage | reuseManagedVenv | createManagedVenv | implementChoice
  | presentAlternatives | useSimplestDesign | reuse | adaptThinly | followReference
  | obtainDesignDecision | searchSources | useNativeSource | modelCheckTla
  | proveLeanTree | checkStaticGraph | encodeAndDocument | delegateRepair | fileAtOwner
  | amendAgentGuidance | amendOwningRepoGuidance | preserveAtResearchSource
  | applyGuidance | commitBody | projectTraps | maintainedDocs | owningArtifact
  | queryAuthority | memoryVault | integrateInWork | trackAtOwner
  | writeAndSynthesizeIssues | answerInChat | preserveAtPrivateOwner
  | integrateAtMathematicalOwner | extendMaintainedNotes | allowHandoffCheck
  | deliverActualInputs | allowClosureCheck | publishAtOwner
  | replaceAuthoritativeHandoff | rankRemainingWork | recordVerifiedStatus
  | recordAcceptanceAndStubs | recordTaskScopeAndDecisions | useAuthorizedText
  | paraphrasePrivately | usePublicMaterial | assessRecording | withholdListeningVerdict
  | listenToShortClip | mathAndAnswer | math | answer | noTag
  | commentAndPruneMisleadingText | commentAndStrikeThrough | commentCorrection
  | editHookMarkdown | useInstalledHook | routeToAgent | keepOwnerSelection
  | repeatAffectedAcceptance | acceptEvidence | renewCoverage | obtainEvidence
  | useDiagnostic | reserveForRemoteReview | fileAndTriageIssue | useOwnedFork
  | absorbIntoOwnedRepository | useOwnedRepository | stateObservation | labelInference
  | stateUnknown | rerunUnchangedTest | fixRootCause | landRedTest | establishFailure
  | writeIntendedBehaviorTest | reproduceOnExistingCode | addPolicyIds | citePolicyId
  | checkContributionRules
  | retainRegression | diagnoseFailure | inspectLayout | readGoverningFiles
  | scanMarkdown | readWiki | readIssuesAndDiscussions | readDesignSources | beginWork
  | installSkills | loadSelectedSkill | reuseContext | useGuidanceOwner
  | causeEvent | diagnoseDelay | monitorEvent | useVerifiedResult | reviseAndRepeat
  | setSharedBudget | specifyCaseAndBound | assignLogsAndBuild | delegateWithinBudget
  deriving Lean.ToJson

def tree : Rule → DecisionTree Fact Action
  | .scope => .ask .namedByRequest (.leaf .perform)
      (.ask .strictlyRequired (.leaf .perform)
        (.ask .requiredByRepo (.leaf .perform) (.leaf .exclude)))
  | .interpret => .ask .exampleMarker (.leaf .applyPrinciple)
      (.ask .continuationMarker (.leaf .enumeratePattern) (.leaf .readLiterally))
  | .authority => .ask .planConflictsWithHigherRule (.leaf .returnToPlanning)
      (.ask .ownerDecided (.leaf .followOwner)
        (.ask .policyDecided (.leaf .followPolicy)
          (.ask .specDecided (.leaf .followSpec)
            (.ask .planDecided (.leaf .implementPlan) (.leaf .applyReportDecision)))))
  | .cost => .ask .includedScriptedRoute (.leaf .useScript)
      (.ask .separatelyBilled (.leaf .exclude) (.leaf .useIncludedRoute))
  | .package => .ask .repoDependency (.leaf .addManagedAndCommitLocks)
      (.ask .temporaryRunnerAvailable (.leaf .runTemporary)
        (.ask .systemPackageAvailable (.leaf .installSystem) (.leaf .buildFromSource)))
  | .privilege => .ask .privilegeRequired
      (.ask .passwordless (.leaf .useNoninteractiveSudo) (.leaf .giveExactCommand)) (.leaf .runUnprivileged)
  | .editing => .ask .jsonOrYaml (.leaf .editWithStructuredTool)
      (.ask .symbolicRefactor (.leaf .useSyntaxTreeOrLsp)
        (.ask .urlScreenshot (.leaf .useShotScraper) (.leaf .editNativeSource)))
  | .deletion => .ask .authorized
      (.ask .trashInstalled (.leaf .useTrash) (.leaf .reportMissingTrash)) (.leaf .preserve)
  | .history => .ask .destructiveGit
      (.ask .explicitlyRequested (.leaf .perform) (.leaf .preserve))
      (.ask .editBlocksUpdate (.leaf .commitAsIsThenMergeMain)
        (.ask .hookRewrote (.leaf .restageAndCommit) (.leaf .useCheckpoint)))
  | .branch => .ask .concurrent
      (.ask .interactingFiles
        (.ask .cheaperThanSerial (.leaf .branchPermitted) (.leaf .serializeOnMain)) (.leaf .serializeOnMain)) (.leaf .serializeOnMain)
  | .checks => .ask .allPathsDocumentation (.leaf .skipHooksAndCi) (.leaf .useHooksAndCi)
  | .feedback => .ask .timedOut (.leaf .inspectLoadLogsAndRepair)
      (.ask .failed (.leaf .readCompleteEvidence)
        (.ask .boundaryCheck (.leaf .workflowRunsAcceptance)
          (.ask .evidenceCurrent (.leaf .reuseEvidence)
            (.ask .broadCampaign (.leaf .scheduleAtMilestone)
              (.ask .selectorAvailable (.leaf .runFocusedCase) (.leaf .addSelector))))))
  | .heavyJob => .ask .pressureMeasured
      (.ask .persistentFullStalls
        (.ask .canOffload (.leaf .pauseOwnBatchAndOffload) (.leaf .pauseOwnBatchAndDefer)) (.leaf .runWithinSharedBudget)) (.leaf .measureHostPressure)
  | .scan => .ask .initialIndex (.leaf .fullScan)
      (.ask .explicitVerification (.leaf .fullScan)
        (.ask .trackingReliable (.leaf .measureRepeatAndReuse) (.leaf .recoveryScan)))
  | .schedule => .ask .combinedLoadMeasured
      (.ask .quietComparisonMade (.leaf .enableSchedule) (.leaf .compareQuietAndScheduled)) (.leaf .measureCombinedLoad)
  | .resume => .ask .turnUnfinished
      (.ask .visibleOriginalPrompt (.leaf .resumeOriginalThread) (.leaf .recoverTerminalInput)) (.leaf .leaveFinishedThread)
  | .cleanup => .ask .liveOrUserOwned (.leaf .preserve)
      (.ask .warmCacheNeeded (.leaf .preserve)
        (.ask .disposableVerified (.leaf .cleanOutsideHooks) (.leaf .preserve)))
  | .worktree => .ask .ownTemporaryCheckout
      (.ask .committed
        (.ask .pushVerified (.leaf .trashAndPrune) (.leaf .verifyPush)) (.leaf .preserve)) (.leaf .preserve)
  | .environment => .ask .undeclaredHostRequirement (.leaf .declareEnvironment)
      (.ask .researchComputation
        (.ask .needsFullSage (.leaf .useSageContainer)
          (.ask .smallImageExists (.leaf .useSmallImage) (.leaf .addSmallImage)))
        (.ask .canShareVenv (.leaf .reuseManagedVenv) (.leaf .createManagedVenv)))
  | .architecture => .ask .significantDesign
      (.ask .alreadyPlanned (.leaf .implementPlan)
        (.ask .ownerChose (.leaf .implementChoice) (.leaf .presentAlternatives))) (.leaf .useSimplestDesign)
  | .implementation => .ask .surveyComplete
      (.ask .existingSolution
        (.ask .fitsDirectly (.leaf .reuse) (.leaf .adaptThinly))
        (.ask .referenceExists (.leaf .followReference)
          (.ask .ownerApproved (.leaf .implementChoice) (.leaf .obtainDesignDecision)))) (.leaf .searchSources)
  | .model => .ask .engineOwnsMachine (.leaf .useNativeSource)
      (.ask .stateful (.leaf .modelCheckTla)
        (.ask .decision (.leaf .proveLeanTree) (.leaf .checkStaticGraph)))
  | .tooling => .ask .thirdScriptUse (.leaf .encodeAndDocument)
      (.ask .reachableByAgent (.leaf .delegateRepair) (.leaf .fileAtOwner))
  | .guidance => .ask .agentWork (.leaf .amendAgentGuidance) (.leaf .amendOwningRepoGuidance)
  | .record => .ask .researchInquiry (.leaf .preserveAtResearchSource)
      (.ask .ownerPreference (.leaf .applyGuidance)
        (.ask .pastChange (.leaf .commitBody)
          (.ask .externalTrap (.leaf .projectTraps)
            (.ask .durableInvariant (.leaf .maintainedDocs)
              (.ask .openObligation (.leaf .owningArtifact)
                (.ask .changingInventory (.leaf .queryAuthority)
                  (.ask .durableLesson (.leaf .memoryVault) (.leaf .applyReportDecision))))))))
  | .findings => .ask .actingNow (.leaf .integrateInWork)
      (.ask .deferred (.leaf .trackAtOwner)
        (.ask .documentRequested (.leaf .writeAndSynthesizeIssues)
          (.ask .durableUse (.leaf .writeAndSynthesizeIssues) (.leaf .answerInChat))))
  | .research => .ask .privateMaterial (.leaf .preserveAtPrivateOwner)
      (.ask .mathematical (.leaf .integrateAtMathematicalOwner) (.leaf .extendMaintainedNotes))
  | .transfer => .ask .sourcesPreserved
      (.ask .publishedAtOwner
        (.ask .transferring
          (.ask .inputsDelivered (.leaf .allowHandoffCheck) (.leaf .deliverActualInputs)) (.leaf .allowClosureCheck)) (.leaf .publishAtOwner)) (.leaf .preserveAtResearchSource)
  | .handoff => .ask .ambientTaskRecorded
      (.ask .completionCriteriaRecorded
        (.ask .verifiedStatusRecorded
          (.ask .rankedWorkRecorded (.leaf .replaceAuthoritativeHandoff) (.leaf .rankRemainingWork)) (.leaf .recordVerifiedStatus)) (.leaf .recordAcceptanceAndStubs)) (.leaf .recordTaskScopeAndDecisions)
  | .privacy => .ask .privateMessage
      (.ask .permissionToQuote (.leaf .useAuthorizedText) (.leaf .paraphrasePrivately)) (.leaf .usePublicMaterial)
  | .audio => .ask .nativeListeningSucceeded (.leaf .assessRecording)
      (.ask .shortClipTried (.leaf .withholdListeningVerdict) (.leaf .listenToShortClip))
  | .tags => .ask .substantiveMath
      (.ask .completeLiteralAnswer (.leaf .mathAndAnswer) (.leaf .math))
      (.ask .completeLiteralAnswer (.leaf .answer) (.leaf .noTag))
  | .issueCorrection => .ask .editingBody
      (.ask .activelyMisleading (.leaf .commentAndPruneMisleadingText) (.leaf .commentAndStrikeThrough)) (.leaf .commentCorrection)
  | .hook => .ask .editingDirective (.leaf .editHookMarkdown) (.leaf .useInstalledHook)
  | .testimony => .ask .agentCanAct (.leaf .routeToAgent)
      (.ask .curatedInput (.leaf .keepOwnerSelection) (.leaf .applyReportDecision))
  | .deliveryEvidence => .ask .inputsChanged (.leaf .repeatAffectedAcceptance)
      (.ask .evidenceComplete
        (.ask .evidenceValid
          (.ask .coversFinalContribution (.leaf .acceptEvidence) (.leaf .renewCoverage)) (.leaf .renewCoverage)) (.leaf .obtainEvidence))
  | .bugReview => .ask .localReview
      (.ask .toolReported (.leaf .useDiagnostic) (.leaf .reserveForRemoteReview)) (.leaf .fileAndTriageIssue)
  | .access => .ask .thirdPartySource
      (.ask .forkFits (.leaf .useOwnedFork) (.leaf .absorbIntoOwnedRepository)) (.leaf .useOwnedRepository)
  | .evidence => .ask .factObserved (.leaf .stateObservation)
      (.ask .supportedInference (.leaf .labelInference) (.leaf .stateUnknown))
  | .regression => .ask .reportedBehaviorReproduced
      (.ask .realPathTestWritten
        (.ask .failureDemonstrated
          (.ask .redLanded
            (.ask .fixApplied
              (.ask .regressionRun
                (.ask .regressionPassed (.leaf .retainRegression) (.leaf .diagnoseFailure))
                (.leaf .rerunUnchangedTest))
              (.leaf .fixRootCause))
            (.leaf .landRedTest))
          (.leaf .establishFailure))
        (.leaf .writeIntendedBehaviorTest))
      (.leaf .reproduceOnExistingCode)
  | .contribution => .ask .policyIdsMissing (.leaf .addPolicyIds)
      (.ask .nonobviousRule (.leaf .citePolicyId) (.leaf .checkContributionRules))
  | .reading =>
    let code : DecisionTree Fact Action := .ask .codeWork
      (.ask .designSourcesRead (.leaf .beginWork) (.leaf .readDesignSources)) (.leaf .beginWork)
    .ask .layoutInspected
      (.ask .governingFilesRead
        (.ask .markdownScanned
          (.ask .wikiCovered
            (.ask .planningWork
              (.ask .discussionsRead code (.leaf .readIssuesAndDiscussions)) code)
            (.leaf .readWiki))
          (.leaf .scanMarkdown))
        (.leaf .readGoverningFiles))
      (.leaf .inspectLayout)
  | .skills => .ask .alreadyLoaded (.leaf .reuseContext)
      (.ask .cliAvailable (.leaf .loadSelectedSkill) (.leaf .installSkills))
  | .memory => .ask .memoryRequested (.leaf .memoryVault)
      (.ask .durableExpectation (.leaf .memoryVault) (.leaf .useGuidanceOwner))
  | .event => .ask .eventStarted
      (.ask .resultAvailable
        (.ask .eventSucceeded (.leaf .useVerifiedResult) (.leaf .reviseAndRepeat))
        (.ask .durationExceeded (.leaf .diagnoseDelay) (.leaf .monitorEvent)))
      (.leaf .causeEvent)
  | .delegation => .ask .sharedBudgetSet
      (.ask .selectorAndBoundSet
        (.ask .logsAndBuildOwnerSet (.leaf .delegateWithinBudget) (.leaf .assignLogsAndBuild))
        (.leaf .specifyCaseAndBound))
      (.leaf .setSharedBudget)

theorem model_selection (read : Fact → Bool) :
    (tree .model).eval read =
      if read .engineOwnsMachine then .useNativeSource
      else if read .stateful then .modelCheckTla
      else if read .decision then .proveLeanTree else .checkStaticGraph := by
  simp [tree]

theorem all_paths_reachable (rule : Rule) : (tree rule).unreachable = [] := by
  cases rule <;> decide

theorem docs_only (read : Fact → Bool) :
    (tree .checks).eval read = .skipHooksAndCi ↔ read .allPathsDocumentation := by
  cases h : read .allPathsDocumentation <;> simp [tree, h]

theorem red_before_fix (read : Fact → Bool)
    (h : (tree .regression).eval read = .fixRootCause) :
    read .reportedBehaviorReproduced ∧ read .realPathTestWritten ∧
    read .failureDemonstrated ∧ read .redLanded := by
  simp only [tree, DecisionTree.eval_ask, DecisionTree.eval_leaf] at h
  repeat' split at h
  all_goals simp_all

inductive Occasion where
  | request | repository | skill | install | command | edit | delete | gitUpdate
  | concurrentWork | commit | hookChange | issueEdit | vendorChange | check
  | batch | recurringScan | timer | interruptedTurn | disk | checkout | compute
  | design | build | formalize | brokenTool | preference | inquiry | report
  | researchTransfer | handoff | recording | inbox | reply | review | bugAudit
  | codeDefect | externalEvent | delegate
  deriving Lean.FromJson

def obligations : Occasion → List Rule
  | .request => [.interpret, .authority, .scope]
  | .repository => [.reading]
  | .skill => [.skills]
  | .install => [.cost, .package, .privilege]
  | .command => [.cost, .privilege]
  | .edit => [.editing]
  | .delete => [.deletion]
  | .gitUpdate => [.history]
  | .concurrentWork => [.branch]
  | .commit => [.contribution, .history, .checks]
  | .hookChange => [.hook, .editing]
  | .issueEdit => [.privacy, .issueCorrection]
  | .vendorChange => [.access]
  | .check => [.feedback]
  | .batch => [.heavyJob]
  | .recurringScan => [.scan]
  | .timer => [.schedule]
  | .interruptedTurn => [.resume]
  | .disk => [.cleanup]
  | .checkout => [.worktree]
  | .compute => [.cost, .environment]
  | .design => [.architecture]
  | .build => [.implementation]
  | .formalize => [.implementation, .model]
  | .brokenTool => [.tooling]
  | .preference => [.privacy, .guidance, .memory]
  | .inquiry => [.privacy, .record, .research]
  | .report => [.privacy, .evidence, .record, .findings, .tags]
  | .researchTransfer => [.privacy, .transfer, .handoff]
  | .handoff => [.privacy, .handoff]
  | .recording => [.audio]
  | .inbox => [.testimony]
  | .reply => [.privacy, .evidence, .tags]
  | .review => [.deliveryEvidence]
  | .bugAudit => [.bugReview]
  | .codeDefect => [.regression]
  | .externalEvent => [.event]
  | .delegate => [.delegation]

def select (events : List Occasion) : List Rule :=
  (events.flatMap obligations).eraseDups

theorem selected_iff (events : List Occasion) (r : Rule) :
    r ∈ select events ↔ ∃ e ∈ events, r ∈ obligations e := by
  simp [select]

theorem every_rule_has_trigger (r : Rule) : ∃ e, r ∈ obligations e := by
  let triggers : List Occasion := [.request, .repository, .skill, .install, .edit,
    .delete, .concurrentWork, .commit, .hookChange, .issueEdit, .vendorChange, .check,
    .batch, .recurringScan, .timer, .interruptedTurn, .disk, .checkout, .compute,
    .design, .formalize, .brokenTool, .preference, .inquiry, .report, .researchTransfer,
    .recording, .inbox, .review, .bugAudit, .codeDefect, .externalEvent, .delegate]
  have h : r ∈ select triggers := by cases r <;> decide +revert
  obtain ⟨e, _, mem⟩ := (selected_iff _ _).mp h
  exact ⟨e, mem⟩

def observations (rules : List Rule) (yes no : List Fact) : Except String (Fact → Option Bool) := do
  if yes.any no.contains then
    throw "A fact cannot be both true and false"
  for fact in yes ++ no do
    unless rules.any (fun r => (tree r).paths.any (fun p => (p.lookup fact).isSome)) do
      throw s!"Unexpected fact {Lean.toJson fact} for the selected rules"
  return fun q => if yes.contains q then some true
    else if no.contains q then some false else none

structure Input where
  rule : Rule
  yes : List Fact
  no : List Fact
  deriving Lean.FromJson

def route (input : Input) : Except String Lean.Json := do
  let seen ← observations [input.rule] input.yes input.no
  match (tree input.rule).resolve seen with
  | .error q => return Lean.Json.mkObj [("observe", Lean.toJson q)]
  | .ok a => return Lean.Json.mkObj [("action", Lean.toJson a)]

structure Context where
  first : Occasion
  rest : Option (List Occasion)
  assignment : Option Assignment
  review : Option ReviewRecord
  yes : List Fact
  no : List Fact
  deriving Lean.FromJson

def Context.rules (c : Context) : List Rule :=
  ([Rule.scope, Rule.cost, Rule.privacy] ++ select (c.first :: c.rest.getD []) ++
    (if c.review.isSome then [Rule.deliveryEvidence] else [])).eraseDups

def checkpointAction : Delivery → Action
  | .workflowCheckpoint => .advanceWorkflow
  | .directDocsSkipCI => .skipHooksAndCi
  | .directWithHooks => .useHooksAndCi

def Context.decision (c : Context) (r : Rule) : DecisionTree Fact Action :=
  match r with
  | .checks =>
    match c.assignment.bind Assignment.checkpoint with
    | some d => .leaf (checkpointAction d)
    | none => .leaf .obtainEvidence
  | .deliveryEvidence =>
    match c.review with
    | none => .leaf .obtainEvidence
    | some record =>
      match record.action with
      | .obtainEvidence => .leaf .obtainEvidence
      | .correctAndReview => .leaf .correctAndReview
      | .assignOwnerAndContinue =>
        if record.ownersRecorded then tree r else .leaf .assignReviewOwners
      | .handleDebtAndContinue | .proceed => tree r
  | _ => tree r

def restricts : Action → Bool
  | .advanceWorkflow | .correctAndReview | .assignReviewOwners => true
  | .exclude | .preserve | .returnToPlanning | .reportMissingTrash | .giveExactCommand
  | .paraphrasePrivately | .pauseOwnBatchAndOffload | .pauseOwnBatchAndDefer
  | .withholdListeningVerdict | .leaveFinishedThread | .reserveForRemoteReview
  | .repeatAffectedAcceptance | .renewCoverage | .obtainEvidence | .verifyPush
  | .obtainDesignDecision | .presentAlternatives | .declareEnvironment => true
  | _ => false

theorem ready_requires_permission (c : Context) (seen : Fact → Option Bool)
    (xs : List (Rule × Action))
    (ready : DecisionTree.assess c.rules c.decision seen restricts = .ready xs)
    (r : Rule) (selected : r ∈ c.rules) :
    ∃ a, (c.decision r).resolve seen = .ok a ∧ restricts a = false :=
  (DecisionTree.ready_iff _ _ _ _).mp ⟨xs, ready⟩ r selected

theorem mandatory_constraints (c : Context) :
    Rule.scope ∈ c.rules ∧ Rule.cost ∈ c.rules ∧ Rule.privacy ∈ c.rules := by
  simp [Context.rules]

theorem excluded_never_ready (c : Context) (seen : Fact → Option Bool)
    (denied : (tree .scope).resolve seen = .ok .exclude) (xs : List (Rule × Action)) :
    DecisionTree.assess c.rules c.decision seen restricts ≠ .ready xs := by
  intro ready
  obtain ⟨a, ha, safe⟩ := ready_requires_permission c seen xs ready .scope
    (mandatory_constraints c).1
  change (tree .scope).resolve seen = .ok a at ha
  rw [denied] at ha
  injection ha with eq
  subst a
  contradiction

theorem commit_requires_direct_assignment (c : Context) (seen : Fact → Option Bool)
    (xs : List (Rule × Action)) (commit : Occasion.commit ∈ c.first :: c.rest.getD [])
    (ready : DecisionTree.assess c.rules c.decision seen restricts = .ready xs) :
    ∃ a d, c.assignment = some a ∧ a.checkpoint = some d ∧ d ≠ .workflowCheckpoint := by
  have checks : Rule.checks ∈ select (c.first :: c.rest.getD []) :=
    (selected_iff _ _).mpr ⟨.commit, commit, by decide⟩
  obtain ⟨act, ha, safe⟩ := ready_requires_permission c seen xs ready .checks
    (by simp [Context.rules, checks])
  cases h : c.assignment with
  | none => simp [Context.decision, h, DecisionTree.resolve] at ha; subst act; contradiction
  | some a =>
    cases hd : a.checkpoint with
    | none => simp [Context.decision, h, hd, DecisionTree.resolve] at ha; subst act; contradiction
    | some d =>
      refine ⟨a, d, rfl, hd, ?_⟩
      intro owned
      simp [Context.decision, h, hd, owned, DecisionTree.resolve, checkpointAction] at ha
      subst act
      contradiction

theorem holding_blocks_delivery (c : Context) (seen : Fact → Option Bool)
    (r : ReviewRecord) (record : c.review = some r)
    (holding : r.action = .correctAndReview) (xs : List (Rule × Action)) :
    DecisionTree.assess c.rules c.decision seen restricts ≠ .ready xs := by
  intro ready
  obtain ⟨act, ha, safe⟩ := ready_requires_permission c seen xs ready .deliveryEvidence
    (by simp [Context.rules, record])
  simp [Context.decision, record, holding, DecisionTree.resolve] at ha
  subst act
  contradiction

def output {α : Type} [Lean.ToJson α] (key : String) (pairs : List (Rule × α)) :
    Except String Lean.Json := do
  let entries ← pairs.mapM fun (r, value) => do
    return (← (Lean.toJson r).getStr?, Lean.toJson value)
  return Lean.Json.mkObj [(key, Lean.Json.mkObj entries)]

def Context.route (c : Context) : Except String Lean.Json := do
  let seen ← observations c.rules c.yes c.no
  if let some a := c.assignment then
    if let some docs := seen .allPathsDocumentation then
      if docs != a.documentsOnly then throw "Documentation status disagrees with assignment changes"
  let effective := if seen .inputsChanged == some true then
      { c with review := c.review.map fun r => { r with evidence := .stale } }
    else c
  let details ← effective.review.mapM ReviewRecord.result
  let decision ← match DecisionTree.assess effective.rules effective.decision seen restricts with
    | .restricted reasons => output "restricted" reasons
    | .pending missing => output "observe" missing
    | .ready actions => output "ready" actions
  match details with
  | none => return decision
  | some result => return decision.setObjVal! "review" result

end Procedure

def evaluate (request : Lean.Json) : IO Unit := do
  match request with
  | .obj fields =>
    match fields.toList with
    | [("context", value)] =>
      let c : Procedure.Context ← IO.ofExcept (Lean.fromJson? value)
      IO.println (← IO.ofExcept c.route).compress
    | [("procedure", value)] =>
      let input : Procedure.Input ← IO.ofExcept (Lean.fromJson? value)
      IO.println (← IO.ofExcept (Procedure.route input)).compress
    | [("continuation", value)] =>
      let facts : List WorkFact ← IO.ofExcept (Lean.fromJson? value)
      IO.println (Lean.toJson (continuation.eval facts.contains)).compress
    | [("publication", value)] =>
      let facts : List PublicationFact ← IO.ofExcept (Lean.fromJson? value)
      IO.println (Lean.toJson (publication.eval facts.contains)).compress
    | [("activities", value)] =>
      let a : Activities ← IO.ofExcept (Lean.fromJson? value)
      IO.println (Lean.toJson a.duties).compress
    | [("catalogue", .str "tasks")] => IO.println taskCatalogue.compress
    | [("socratic", history)] =>
      IO.println (← IO.ofExcept (Socratic.route history)).compress
    | [("score", value)] =>
      IO.println (← IO.ofExcept (Estimation.score value)).compress
    | [("rubric", value)] =>
      let r : Estimation.Rubric ← IO.ofExcept (Lean.fromJson? value)
      IO.println r.result.compress
    | [("predict", value)] =>
      let h : Estimation.History ← IO.ofExcept (Lean.fromJson? value)
      IO.println (Lean.toJson (← IO.ofExcept h.predict)).compress
    | [("backtest", value)] =>
      let h : Estimation.History ← IO.ofExcept (Lean.fromJson? value)
      IO.println (← IO.ofExcept h.backtest).compress
    | [("estimate", value)] =>
      IO.println (← IO.ofExcept (Estimation.estimate Assignment.result value)).compress
    | [("assignment", value)] =>
      let a : Assignment ← IO.ofExcept (Lean.fromJson? value)
      IO.println a.result.compress
    | [("question", value)] =>
      let x : Exchange ← IO.ofExcept (Lean.fromJson? value)
      IO.println (repr x.result)
    | [("intake", value)] =>
      let assigned : Bool ← IO.ofExcept (Lean.fromJson? (Wire.get value "assigned"))
      let seen ← IO.ofExcept (Contract.check Intake.observation (Wire.get value "observation"))
      IO.println (Intake.route (Intake.facts assigned seen)).name
    | [("review", value)] =>
      let r : ReviewRecord ← IO.ofExcept (Lean.fromJson? value)
      IO.println (← IO.ofExcept r.result).compress
    | [("report", value)] =>
      let r : Report ← IO.ofExcept (Lean.fromJson? value)
      IO.println (repr (r.needed, r.send))
    | [("failure", value)] =>
      let e ← IO.ofExcept (Lean.fromJson? (Wire.get value "evidence"))
      let d ← IO.ofExcept (Lean.fromJson? (Wire.get value "diagnosisOnly"))
      IO.println (repr (failure e d))
    | _ => throw (IO.userError "Expected one policy input from docs/operating-constraints.md")
  | _ => throw (IO.userError "Expected a request object")

end Policy

def main (args : List String) : IO Unit := do
  let data ← IO.ofExcept (Lean.Json.parse (← (← IO.getStdin).readToEnd))
  match args with
  | ["audit"] => Policy.audit data
  | ["route"] =>
    match data with
    | .arr requests => for request in requests do Policy.evaluate request
    | _ => Policy.evaluate data
  | _ => throw (IO.userError "Expected route or audit")
