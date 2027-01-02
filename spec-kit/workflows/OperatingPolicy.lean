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
  deriving Repr, DecidableEq, Lean.ToJson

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
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

inductive ReviewAction where
  | obtainEvidence | correctAndReview | handleDebtAndContinue | assignOwnerAndContinue | proceed
  deriving Repr, DecidableEq, Lean.ToJson

inductive Review where
  | design | specification | plan | contribution | research | analysis | decomposition
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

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
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

inductive FailureAction where
  | compareMainOnDeclaredHost | diagnoseOnly | regressionFirst | repairOrFileAtOwner
  | recordConstraint | reportUnknownControl
  deriving Repr, DecidableEq, Lean.ToJson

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
  | clerk | session
  deriving Repr, DecidableEq, Lean.ToJson

inductive ReviewerFact where
  | registered
  deriving Repr, DecidableEq

def reviewerTree : DecisionTree ReviewerFact ReviewOwner :=
  .ask .registered (.leaf .clerk) (.leaf .session)

def reviewer (k : Review) : ReviewOwner :=
  reviewerTree.eval fun
    | .registered => k != .analysis && k != .decomposition

theorem registered_verdict_iff (k : Review) :
    reviewer k = .clerk ↔ k = .design ∨ k = .specification ∨ k = .plan ∨ k = .contribution ∨ k = .research := by
  cases k <;> decide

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
    ⟨s!"A successful run completed {k}", [], .since k "", []⟩

/-- A promise with a range speaks only of the runs that stay in it, and this policy speaks of every run. -/
def accepts (w : Workflow) (decoded : Code) : Bool :=
  decide (decoded = w.code) && w.mandates && !(obligations w).isEmpty &&
    (obligations w).all fun p => p.range.isEmpty && p.held decoded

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
  have both := List.all_eq_true.mp checked.2 p hp
  simp only [Bool.and_eq_true, List.isEmpty_iff] at both
  exact Paths.conclusion both.2 fresh (by simp [both.1, Paths.Range.admitsAll, Paths.Range.admits]) replayed good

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
  | "estimate" => json% {"size": $(toJson [Estimation.Size.xs, .s, .m, .l, .xl])}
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
  deriving DecidableEq, Lean.FromJson, Lean.ToJson

structure Exchange where
  asksWhyAgentActed : Bool
  complaintAfterFailure : Bool
  assignedByOwner : Bool
  presentedAsComplete : Bool
  answer : Answer
  deriving Lean.FromJson, Lean.ToJson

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
  deriving DecidableEq, Lean.FromJson, Lean.ToJson

structure Finding where
  id : String
  source : String
  kind : FindingKind
  outcome : Bool
  consequence : Bool
  shortEdit : Bool
  assignedOwner : Option String
  deriving Lean.FromJson, Lean.ToJson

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
  deriving Lean.FromJson, Lean.ToJson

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
    ("reviewer", Lean.toJson (reviewer r.kind)),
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
  deriving Lean.FromJson, Lean.ToJson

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
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

inductive Skill where
  | «git-guidelines» | «test-guidelines» | «justfile»
  | «config-file-editing» | «creating-skills» | «writing-for-agent-audiences»
  | «ssh-workstation-and-tmux» | «mathematics» | «mathematical-writing-policy»
  | «mathematics/objects-in-code» | «lean4» | «reading-pdfs»
  | «zotero» | «game-development» | «design-taste-frontend»
  | «design» | «responsive-design» | «reviewing-llm-code»
  | «anti-slop» | «policy-index» | «fixing-slop»
  | «pr-feedback-triage» | «label-routing» | «known-solution-first»
  | «tool-provisioning-and-environment-hygiene» | «system-conventions»
  | «speckit-plan» | «plan» | «reading-transcripts»
  | «response-preparation» | «writing-goals»
  | «procedure-enforcement» | «technical-copy» | «writing-scripts-and-cli-interfaces»
  | «handling-corrections»
  deriving Repr, DecidableEq, Lean.ToJson

inductive Duty where
  | load (skill : Skill)
  | agent024 | houseStyle | beforeLayout | colourEncoding
  | wideAndNarrow | renderAndNavigate | matchingSpecKit
  | coordinationRules | confusionReference | citeSurvey | existingToolsFirst
  | surveyOwner | resumeWork | requestedAlternative
  deriving Repr, DecidableEq, Lean.ToJson

def requirements : Activity → DecisionTree Empty (List Duty)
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
  | .memory => .leaf [.load .«reading-transcripts»]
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
  deriving Lean.FromJson

def Activities.read (_ : Activities) : Empty → Bool :=
  nofun

def Activities.duties (a : Activities) : List Duty :=
  (a.operations.flatMap fun op => (requirements op).eval a.read).eraseDups

theorem transcript_duties (source : Activity) (h : source = .transcript ∨ source = .chatOnSteroids) :
    (Activities.mk [source]).duties = [.load .«reading-transcripts»] := by
  rcases h with rfl | rfl <;> rfl

theorem duty_iff (a : Activities) (d : Duty) :
    d ∈ a.duties ↔ ∃ op ∈ a.operations, d ∈ (requirements op).eval a.read := by
  simp [Activities.duties]

inductive WorkFact where
  | verified | allLanded | untrackedResolved | ownerPaused | authorizedStep
  | eventDue | requiresOwner
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

inductive NextAction where
  | conclude | preservePause | continueWork | causeAndVerify | askOwner | diagnoseBlocker
  | landFinishedTasks | accountForUntracked
  deriving Repr, DecidableEq, Lean.ToJson

def continuation : DecisionTree WorkFact NextAction :=
  .ask .ownerPaused (.leaf .preservePause)
    (.ask .verified
      (.ask .untrackedResolved
        (.ask .allLanded (.leaf .conclude) (.leaf .landFinishedTasks))
        (.leaf .accountForUntracked))
      (.ask .authorizedStep (.leaf .continueWork)
        (.ask .eventDue (.leaf .causeAndVerify)
          (.ask .requiresOwner (.leaf .askOwner) (.leaf .diagnoseBlocker)))))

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
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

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
  | scope | interpret | authority | package | privilege | editing | deletion
  | history | branch | checks | feedback | heavyJob | scan | schedule | resume | cleanup
  | worktree | environment | architecture | implementation | model | tooling | guidance
  | record | findings | research | transfer | handoff | privacy | audio | tags
  | issueCorrection | hook | testimony | deliveryEvidence | bugReview | access | evidence
  | regression | contribution | reading | skills | memory | event | delegation | landing
  deriving DecidableEq, Lean.FromJson, Lean.ToJson

inductive Fact where
  | namedByRequest | strictlyRequired | requiredByRepo | exampleMarker
  | continuationMarker | planConflictsWithHigherRule | ownerDecided | policyDecided
  | specDecided | planDecided | repoDependency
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
  | eventSucceeded | selectorAndBoundSet | logsAndBuildOwnerSet
  | savesWork | workOnRemote | routerDecides
  deriving DecidableEq, Lean.FromJson, Lean.ToJson

inductive Action where
  | perform | exclude | applyPrinciple | enumeratePattern | readLiterally
  | returnToPlanning | followOwner | followPolicy | followSpec | implementPlan
  | applyReportDecision | addManagedAndCommitLocks
  | runTemporary | installSystem | buildFromSource | useNoninteractiveSudo
  | giveExactCommand | runUnprivileged | editWithStructuredTool | useSyntaxTreeOrLsp
  | useShotScraper | editNativeSource | useTrash | reportMissingTrash | preserve
  | commitAsIsThenMergeMain | restageAndCommit | useCheckpoint | branchPermitted
  | advanceWorkflow | correctAndReview | assignReviewOwners
  | serializeOnMain | skipHooksAndCi | useHooksAndCi | inspectLoadLogsAndRepair
  | readCompleteEvidence | workflowRunsAcceptance | reuseEvidence | scheduleAtMilestone
  | runFocusedCase | addSelector | pauseOwnBatchAndOffload | pauseOwnBatchAndDefer
  | measureHostPressure | fullScan | measureRepeatAndReuse
  | recoveryScan | enableSchedule | compareQuietAndScheduled | measureCombinedLoad
  | resumeOriginalThread | recoverTerminalInput | leaveFinishedThread | cleanOutsideHooks
  | removeDisposable | removeAndPrune | verifyPush | declareEnvironment | useSageContainer | useSmallImage
  | addSmallImage | reuseManagedVenv | createManagedVenv | implementChoice
  | presentAlternatives | useSimplestDesign | reuse | adaptThinly | followReference
  | obtainDesignDecision | searchSources | useNativeSource | modelCheckTla
  | proveLeanTree | checkStaticGraph | encodeAndDocument | delegateRepair | fileAtOwner
  | amendAgentGuidance | amendOwningRepoGuidance | preserveAtResearchSource
  | amendRouterDecision | saveWork
  | applyGuidance | commitBody | projectTraps | maintainedDocs | owningArtifact
  | queryAuthority | memoryDatabase | integrateInWork | trackAtOwner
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
  | loadProjectSkill | loadSelectedSkill | reuseContext | useGuidanceOwner
  | causeEvent | diagnoseDelay | monitorEvent | useVerifiedResult | reviseAndRepeat
  | specifyCaseAndBound | assignLogsAndBuild | delegateWork
  deriving Lean.ToJson

def inactiveOutput (action : Action) : DecisionTree Fact Action :=
  .ask .liveOrUserOwned (.leaf .preserve)
    (.ask .warmCacheNeeded (.leaf .preserve) (.leaf action))

def tree : Rule → DecisionTree Fact Action
  | .scope => .ask .namedByRequest (.leaf .perform)
      (.ask .strictlyRequired (.leaf .perform)
        (.ask .requiredByRepo (.leaf .perform)
          (.ask .savesWork (.leaf .perform) (.leaf .exclude))))
  | .interpret => .ask .exampleMarker (.leaf .applyPrinciple)
      (.ask .continuationMarker (.leaf .enumeratePattern) (.leaf .readLiterally))
  | .authority => .ask .planConflictsWithHigherRule (.leaf .returnToPlanning)
      (.ask .ownerDecided (.leaf .followOwner)
        (.ask .policyDecided (.leaf .followPolicy)
          (.ask .specDecided (.leaf .followSpec)
            (.ask .planDecided (.leaf .implementPlan) (.leaf .applyReportDecision)))))
  | .package => .ask .repoDependency (.leaf .addManagedAndCommitLocks)
      (.ask .temporaryRunnerAvailable (.leaf .runTemporary)
        (.ask .systemPackageAvailable (.leaf .installSystem) (.leaf .buildFromSource)))
  | .privilege => .ask .privilegeRequired
      (.ask .passwordless (.leaf .useNoninteractiveSudo) (.leaf .giveExactCommand)) (.leaf .runUnprivileged)
  | .editing => .ask .jsonOrYaml (.leaf .editWithStructuredTool)
      (.ask .symbolicRefactor (.leaf .useSyntaxTreeOrLsp)
        (.ask .urlScreenshot (.leaf .useShotScraper) (.leaf .editNativeSource)))
  | .deletion => .ask .authorized
      (.ask .disposableVerified (inactiveOutput .removeDisposable)
        (.ask .trashInstalled (.leaf .useTrash) (.leaf .reportMissingTrash))) (.leaf .preserve)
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
        (.ask .canOffload (.leaf .pauseOwnBatchAndOffload) (.leaf .pauseOwnBatchAndDefer)) (.leaf .perform)) (.leaf .measureHostPressure)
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
        (.ask .pushVerified
          (.ask .disposableVerified (inactiveOutput .removeAndPrune) (.leaf .preserve))
          (.leaf .verifyPush)) (.leaf .preserve)) (.leaf .preserve)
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
  | .guidance => .ask .agentWork
      (.ask .routerDecides (.leaf .amendRouterDecision) (.leaf .amendAgentGuidance))
      (.leaf .amendOwningRepoGuidance)
  | .landing => .ask .workOnRemote (.leaf .perform) (.leaf .saveWork)
  | .record => .ask .researchInquiry (.leaf .preserveAtResearchSource)
      (.ask .ownerPreference (.leaf .applyGuidance)
        (.ask .pastChange (.leaf .commitBody)
          (.ask .externalTrap (.leaf .projectTraps)
            (.ask .durableInvariant (.leaf .maintainedDocs)
              (.ask .openObligation (.leaf .owningArtifact)
                (.ask .changingInventory (.leaf .queryAuthority)
                  (.ask .durableLesson (.leaf .memoryDatabase) (.leaf .applyReportDecision))))))))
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
      (.ask .cliAvailable (.leaf .loadSelectedSkill) (.leaf .loadProjectSkill))
  | .memory => .ask .memoryRequested (.leaf .memoryDatabase)
      (.ask .durableExpectation (.leaf .memoryDatabase) (.leaf .useGuidanceOwner))
  | .event => .ask .eventStarted
      (.ask .resultAvailable
        (.ask .eventSucceeded (.leaf .useVerifiedResult) (.leaf .reviseAndRepeat))
        (.ask .durationExceeded (.leaf .diagnoseDelay) (.leaf .monitorEvent)))
      (.leaf .causeEvent)
  | .delegation => .ask .selectorAndBoundSet
      (.ask .logsAndBuildOwnerSet (.leaf .delegateWork) (.leaf .assignLogsAndBuild))
      (.leaf .specifyCaseAndBound)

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
  deriving DecidableEq, Lean.FromJson, Lean.ToJson

def obligations : Occasion → List Rule
  | .request => [.interpret, .authority, .scope]
  | .repository => [.reading]
  | .skill => [.skills]
  | .install => [.package, .privilege]
  | .command => [.privilege]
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
  | .compute => [.environment]
  | .design => [.architecture]
  | .build => [.implementation]
  | .formalize => [.implementation, .model]
  | .brokenTool => [.tooling]
  | .preference => [.privacy, .guidance, .memory]
  | .inquiry => [.privacy, .record, .research]
  | .report => [.privacy, .evidence, .record, .findings, .tags, .landing]
  | .researchTransfer => [.privacy, .transfer, .handoff]
  | .handoff => [.privacy, .handoff]
  | .recording => [.audio]
  | .inbox => [.testimony]
  | .reply => [.privacy, .evidence, .tags, .landing]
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
  ([Rule.scope, Rule.privacy] ++ select (c.first :: c.rest.getD []) ++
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
  | .obtainDesignDecision | .presentAlternatives | .declareEnvironment | .saveWork => true
  | _ => false

theorem ready_requires_permission (c : Context) (seen : Fact → Option Bool)
    (xs : List (Rule × Action))
    (ready : DecisionTree.assess c.rules c.decision seen restricts = .ready xs)
    (r : Rule) (selected : r ∈ c.rules) :
    ∃ a, (c.decision r).resolve seen = .ok a ∧ restricts a = false :=
  (DecisionTree.ready_iff _ _ _ _).mp ⟨xs, ready⟩ r selected

theorem mandatory_constraints (c : Context) :
    Rule.scope ∈ c.rules ∧ Rule.privacy ∈ c.rules := by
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

/-- The scope rule leaves an operation out only after four observations: nobody
    requested it, the request does not need it, no repository rule requires it,
    and it does not save work that the checkout holds. A commit or a push of
    that work therefore needs no request. -/
theorem scope_excludes_iff (seen : Fact → Option Bool) :
    (tree .scope).resolve seen = .ok .exclude ↔
      seen .namedByRequest = some false ∧ seen .strictlyRequired = some false ∧
      seen .requiredByRepo = some false ∧ seen .savesWork = some false := by
  simp only [tree, DecisionTree.resolve]
  repeat' split
  all_goals simp_all

/-- For an operation that nobody requested and no rule requires, the answer
    about saved work alone decides. The router asks for it before it restricts. -/
theorem saved_work_decides_scope (seen : Fact → Option Bool)
    (unnamed : seen .namedByRequest = some false) (optional : seen .strictlyRequired = some false)
    (unruled : seen .requiredByRepo = some false) :
    ((tree .scope).resolve seen = .ok .perform ↔ seen .savesWork = some true) ∧
    ((tree .scope).resolve seen = .error .savesWork ↔ seen .savesWork = none) := by
  simp only [tree, DecisionTree.resolve, unnamed, optional, unruled]
  cases seen .savesWork with
  | none => simp
  | some b => cases b <;> simp

theorem disposable_cleanup (seen : Fact → Option Bool)
    (authorized : seen .authorized = some true) (verified : seen .disposableVerified = some true)
    (inactive : seen .liveOrUserOwned = some false) (cold : seen .warmCacheNeeded = some false) :
    (tree .deletion).resolve seen = .ok .removeDisposable := by
  simp [tree, inactiveOutput, DecisionTree.resolve, authorized, verified, inactive, cold]

/-- Saving work does not extend to discarding it. -/
theorem discard_needs_literal_request (seen : Fact → Option Bool)
    (discards : seen .destructiveGit = some true) :
    (tree .history).resolve seen = .ok .perform ↔ seen .explicitlyRequested = some true := by
  simp only [tree, DecisionTree.resolve, discards]
  cases seen .explicitlyRequested with
  | none => simp
  | some b => cases b <;> simp

/-- No reply or report is released while work of the assignment is only local. -/
theorem answer_requires_saved_work (c : Context) (seen : Fact → Option Bool)
    (xs : List (Rule × Action))
    (answers : Occasion.reply ∈ c.first :: c.rest.getD [] ∨
      Occasion.report ∈ c.first :: c.rest.getD [])
    (ready : DecisionTree.assess c.rules c.decision seen restricts = .ready xs) :
    seen .workOnRemote = some true := by
  have landing : Rule.landing ∈ select (c.first :: c.rest.getD []) := by
    rcases answers with h | h
    · exact (selected_iff _ _).mpr ⟨.reply, h, by decide⟩
    · exact (selected_iff _ _).mpr ⟨.report, h, by decide⟩
  obtain ⟨act, ha, safe⟩ := ready_requires_permission c seen xs ready .landing
    (by simp [Context.rules, landing])
  cases h : seen .workOnRemote with
  | none => simp [Context.decision, tree, DecisionTree.resolve, h] at ha
  | some b =>
    cases b
    · simp [Context.decision, tree, DecisionTree.resolve, h] at ha
      subst act
      contradiction
    · rfl

/-- A correction about an operation that the router decides changes the router. -/
theorem router_owns_its_decisions (seen : Fact → Option Bool)
    (agent : seen .agentWork = some true) (decided : seen .routerDecides = some true) :
    (tree .guidance).resolve seen = .ok .amendRouterDecision := by
  simp [tree, DecisionTree.resolve, agent, decided]

/-! Observed cases. Each gives the facts of one stop and the decision that the router owes. -/

/-- Commits that exist and a push that nobody requested and no rule requires: sessions 11616
    (message 983), 11686 (142 and 198), 20045 (559) and 20050 (512) of the memory database. -/
def unrequestedPush : Fact → Option Bool
  | .namedByRequest | .strictlyRequired | .requiredByRepo => some false
  | .savesWork => some true
  | _ => none

theorem unrequested_push_is_performed : (tree .scope).resolve unrequestedPush = .ok .perform :=
  (saved_work_decides_scope unrequestedPush rfl rfl rfl).1.mpr rfl

/-- Session 20050, message 512: the reply reported two commits that were only local. -/
theorem local_commits_hold_the_answer :
    (tree .landing).resolve (fun | .workOnRemote => some false | _ => none) = .ok .saveWork ∧
      restricts .saveWork = true := by
  simp [tree, DecisionTree.resolve, restricts]

/-- Session 20040, message 157: a timer was held for the owner as standing configuration.
    Every answer of the schedule rule is an action of the agent. -/
theorem schedule_is_the_agents (seen : Fact → Option Bool) (a : Action)
    (h : (tree .schedule).resolve seen = .ok a) :
    a = .enableSchedule ∨ a = .compareQuietAndScheduled ∨ a = .measureCombinedLoad := by
  simp only [tree, DecisionTree.resolve] at h
  repeat' split at h
  all_goals simp_all

/-- Session 19743, message 309: the downloads of an installation were held for the owner's yes.
    Every answer of the package rule is an action of the agent. -/
theorem installation_is_the_agents (seen : Fact → Option Bool) (a : Action)
    (h : (tree .package).resolve seen = .ok a) :
    a = .addManagedAndCommitLocks ∨ a = .runTemporary ∨ a = .installSystem ∨ a = .buildFromSource := by
  simp only [tree, DecisionTree.resolve] at h
  repeat' split at h
  all_goals simp_all

/-- Session 20052: issues written from public material were held for the owner's yes. -/
theorem public_issue_uses_public_material (seen : Fact → Option Bool)
    (open_ : seen .privateMessage = some false) :
    (tree .privacy).resolve seen = .ok .usePublicMaterial := by
  simp [tree, DecisionTree.resolve, open_]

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

abbrev Assessment := DecisionTree.Outcome Rule Fact Action

def Context.assess (c : Context) : Except String (Assessment × Option Lean.Json) := do
  let seen ← observations c.rules c.yes c.no
  if let some a := c.assignment then
    if let some docs := seen .allPathsDocumentation then
      if docs != a.documentsOnly then throw "Documentation status disagrees with assignment changes"
  let effective := if seen .inputsChanged == some true then
      { c with review := c.review.map fun r => { r with evidence := .stale } }
    else c
  let details ← effective.review.mapM ReviewRecord.result
  return (DecisionTree.assess effective.rules effective.decision seen restricts, details)

def Context.route (c : Context) : Except String Lean.Json := do
  let (assessment, details) ← c.assess
  let decision ← match assessment with
    | .restricted reasons => output "restricted" reasons
    | .pending missing => output "observe" missing
    | .ready actions => output "ready" actions
  match details with
  | none => return decision
  | some result => return decision.setObjVal! "review" result

end Procedure

namespace Guide

open Lean Procedure

abbrev Actions := List (Procedure.Rule × Action)
abbrev Questions := List (Procedure.Rule × Fact)

def factQuestion : Fact → String
  | .namedByRequest => "Did the owner ask for this action?"
  | .strictlyRequired => "Is this action necessary to deliver what the owner asked for?"
  | .requiredByRepo => "Does a governing repository rule require it?"
  | .savesWork => "Does this operation only commit or push work that the checkout already holds?"
  | .workOnRemote => "Is every change that this assignment made committed and on its remote branch? Answer yes when it made none."
  | .routerDecides => "Does the router return an instruction for the operation that this guidance is about?"
  | .exampleMarker => "Does the request use e.g. to give an example of a broader principle?"
  | .continuationMarker => "Does the request use etc. to extend a pattern?"
  | .planConflictsWithHigherRule => "Does the plan conflict with an instruction that takes precedence?"
  | .ownerDecided => "Has the owner settled this choice?"
  | .policyDecided => "Does the governing policy settle this choice?"
  | .specDecided => "Does the current specification settle this choice?"
  | .planDecided => "Does the approved plan settle this choice?"
  | .repoDependency => "Is this a dependency of the repository?"
  | .temporaryRunnerAvailable => "Can uvx or bunx run this tool once?"
  | .systemPackageAvailable => "Does the system package manager provide it?"
  | .privilegeRequired => "Does the command require elevated privileges?"
  | .passwordless => "Can sudo -n run this exact command?"
  | .jsonOrYaml => "Is the file JSON or YAML?"
  | .symbolicRefactor => "Does the edit change code by symbol or syntax?"
  | .urlScreenshot => "Does the task require a screenshot of a URL?"
  | .authorized => "Is this deletion within the authorized scope?"
  | .trashInstalled => "Is trash available on the target machine?"
  | .destructiveGit => "Could the Git operation discard work or rewrite history?"
  | .explicitlyRequested => "Did the owner literally request this destructive operation?"
  | .editBlocksUpdate => "Does a local edit prevent updating the checkout?"
  | .hookRewrote => "Did the hook rewrite a file?"
  | .concurrent => "Are other tasks editing this checkout?"
  | .interactingFiles => "Do the concurrent tasks edit files that interact?"
  | .cheaperThanSerial => "Will parallel work save time after merging and rechecking?"
  | .allPathsDocumentation => "Is every changed path documentation?"
  | .timedOut => "Did this check time out?"
  | .failed => "Did this check fail?"
  | .boundaryCheck => "Does the task or milestone workflow own this acceptance check?"
  | .evidenceCurrent => "Do existing results cover the same code, tests, data, configuration and environment?"
  | .broadCampaign => "Is this a broad suite or campaign?"
  | .selectorAvailable => "Can you select the specific case?"
  | .pressureMeasured => "Have you checked host I/O and memory pressure and competing jobs?"
  | .persistentFullStalls => "Do the full readings show sustained stalls across the machine?"
  | .canOffload => "Can the job run on rack or an authorized CI runner?"
  | .initialIndex => "Is this the first index?"
  | .explicitVerification => "Was a full verification requested?"
  | .trackingReliable => "Does change tracking cover every input since the last scan?"
  | .combinedLoadMeasured => "Have you measured the combined load of recurring jobs?"
  | .quietComparisonMade => "Have you compared that load with a quiet interval?"
  | .turnUnfinished => "Is the original turn unfinished?"
  | .visibleOriginalPrompt => "Can you see the original assignment?"
  | .liveOrUserOwned => "Is this live data or work that belongs to the owner?"
  | .warmCacheNeeded => "Does active work rely on this cache?"
  | .disposableVerified => "Have you established that this data is disposable?"
  | .ownTemporaryCheckout => "Did this task create the temporary checkout?"
  | .committed => "Is its work committed?"
  | .pushVerified => "Have you verified the published commit at its destination?"
  | .undeclaredHostRequirement => "Does this depend on undeclared software or data on the host?"
  | .researchComputation => "Is this a research computation?"
  | .needsFullSage => "Does the computation require full Sage?"
  | .smallImageExists => "Is there a suitable smaller image?"
  | .canShareVenv => "Can the project reuse a managed virtual environment?"
  | .significantDesign => "Is there a significant architecture choice?"
  | .alreadyPlanned => "Does the governing plan already settle it?"
  | .ownerChose => "Has the owner chosen a design?"
  | .surveyComplete => "Have you checked existing implementations, inventories and references?"
  | .existingSolution => "Does an existing solution meet the need?"
  | .fitsDirectly => "Can it be used directly?"
  | .referenceExists => "Is there a reference implementation for this operation?"
  | .ownerApproved => "Has the owner approved this custom design?"
  | .engineOwnsMachine => "Does the execution engine already own this state machine?"
  | .stateful => "Does the procedure maintain state across transitions?"
  | .decision => "Is this a choice from fixed observations?"
  | .thirdScriptUse => "Is this the third use of the same ad hoc script?"
  | .reachableByAgent => "Can an agent repair the tool at its owner?"
  | .agentWork => "Is the guidance about agent behavior?"
  | .researchInquiry => "Is this an inquiry, including a lookup or an inconclusive result?"
  | .ownerPreference => "Did the owner state a preference, requirement or correction?"
  | .pastChange => "Does this explain a past change?"
  | .externalTrap => "Is this a trap in an external dependency?"
  | .durableInvariant => "Is it a durable project invariant?"
  | .openObligation => "Is this unfinished work?"
  | .changingInventory => "Is this a changing inventory or status?"
  | .durableLesson => "Is this a durable lesson for later work?"
  | .actingNow => "Are you applying the finding to the current work?"
  | .deferred => "Is the finding deferred to later work?"
  | .documentRequested => "Did the owner ask for a document?"
  | .durableUse => "Will these findings have a durable use?"
  | .privateMaterial => "Does the inquiry contain private material?"
  | .mathematical => "Is the result mathematical?"
  | .sourcesPreserved => "Have you preserved sources and findings at their owner?"
  | .publishedAtOwner => "Is the result available at its authorized destination?"
  | .transferring => "Are you transferring work to another agent?"
  | .inputsDelivered => "Does the recipient have the actual inputs?"
  | .ambientTaskRecorded => "Does the handoff record the assignment and settled decisions?"
  | .completionCriteriaRecorded => "Are the acceptance criteria and permitted stubs recorded?"
  | .verifiedStatusRecorded => "Does the handoff give current verified status?"
  | .rankedWorkRecorded => "Is remaining work ordered by prerequisites?"
  | .privateMessage => "Would this disclose the owner's words or a close paraphrase outside the machine?"
  | .permissionToQuote => "Did the owner authorize that quotation for this destination?"
  | .nativeListeningSucceeded => "Did you hear the actual recording through native audio input?"
  | .shortClipTried => "Have you tried a short decoded clip through that input?"
  | .substantiveMath => "Does this reply address substantive mathematics?"
  | .completeLiteralAnswer => "Is the literal answer the entire reply?"
  | .editingBody => "Are you editing the issue body?"
  | .activelyMisleading => "Would keeping the incorrect passage actively mislead readers?"
  | .editingDirective => "Are you changing a hook directive?"
  | .agentCanAct => "Can another agent act on this input?"
  | .curatedInput => "Did the owner select this input?"
  | .inputsChanged => "Have any reviewed inputs changed?"
  | .evidenceComplete => "Is the required acceptance evidence complete?"
  | .evidenceValid => "Does the evidence meet the assigned acceptance criteria?"
  | .coversFinalContribution => "Does it cover the final contribution?"
  | .localReview => "Is this the local review?"
  | .toolReported => "Did a tool report this defect?"
  | .thirdPartySource => "Does a third party own the source?"
  | .forkFits => "Would an owner-controlled fork fit this change?"
  | .factObserved => "Did you directly observe the fact you will report?"
  | .supportedInference => "Does the evidence support that inference?"
  | .reportedBehaviorReproduced => "Have you reproduced the reported behavior on existing code?"
  | .realPathTestWritten => "Does a regression test assert the intended result through the affected path?"
  | .failureDemonstrated => "Did that test fail for the reported reason on the unfixed code?"
  | .redLanded => "Has the failing test landed separately?"
  | .fixApplied => "Did you correct the defect at its owner?"
  | .regressionRun => "Did you rerun the unchanged test against the current fix?"
  | .regressionPassed => "Did the regression test pass?"
  | .policyIdsMissing => "Are any contribution policy IDs missing?"
  | .nonobviousRule => "Does a non-obvious contribution rule govern the change?"
  | .layoutInspected => "Have you inspected the repository layout?"
  | .governingFilesRead => "Have you read the governing files and local instructions present here?"
  | .markdownScanned => "Have you scanned Markdown paths, including hidden directories, and read relevant guidance?"
  | .wikiCovered => "Have you consulted the wiki index and relevant pages or confirmed there is no wiki?"
  | .planningWork => "Does the assignment include planning?"
  | .discussionsRead => "Have you checked relevant issues and discussions?"
  | .codeWork => "Does the assignment include code changes?"
  | .designSourcesRead => "Have you read the relevant specification, plan, tasks, contracts and design sources?"
  | .cliAvailable => "Is skill-cli installed?"
  | .alreadyLoaded => "Have you already read this skill for the task?"
  | .memoryRequested => "Did the owner ask to store this in memory?"
  | .durableExpectation => "Did the owner state a durable expectation?"
  | .eventStarted => "Have you caused the required event?"
  | .durationExceeded => "Has the event exceeded its known duration?"
  | .resultAvailable => "Can you inspect the result now?"
  | .eventSucceeded => "Did the result meet the actual requirement?"
  | .selectorAndBoundSet => "Are the exact case and its bound set?"
  | .logsAndBuildOwnerSet => "Are the log location and the agent responsible for the build known?"

def instruction : Action → String
  | .perform => "Stay within the authorized scope."
  | .exclude => "Leave this operation out. Proceed with the independent work that remains authorized and covered."
  | .applyPrinciple => "Apply the principle behind the example to the full assignment."
  | .enumeratePattern => "Identify and cover the rest of the indicated pattern."
  | .readLiterally => "Use the literal request."
  | .returnToPlanning => "Resolve the conflict with the higher instruction in planning before acting."
  | .followOwner => "Follow the owner's decision."
  | .followPolicy => "Apply the governing policy."
  | .followSpec => "Use the governing specification."
  | .implementPlan => "Follow the settled plan."
  | .applyReportDecision => "Use report to check whether the choice requires the owner."
  | .addManagedAndCommitLocks => "Add the dependency with uv or bun and commit the manifest and lockfile."
  | .runTemporary => "Run the one-off tool with uvx or bunx."
  | .installSystem => "Use the system package manager."
  | .buildFromSource => "Build the required tool from source."
  | .useNoninteractiveSudo => "Run the authorized command with sudo -n."
  | .giveExactCommand => "Give the owner the exact command to run in a separate terminal."
  | .runUnprivileged => "Run without elevation."
  | .editWithStructuredTool => "Edit JSON or YAML with jq, yq or a script."
  | .useSyntaxTreeOrLsp => "Use ast-grep or the language server for this symbolic change."
  | .useShotScraper => "Capture the URL with shot-scraper."
  | .editNativeSource => "Edit the authored source and preserve unrelated changes."
  | .useTrash => "Use trash on the authorized paths."
  | .reportMissingTrash => "Stop this deletion and tell the owner that trash is unavailable."
  | .preserve => "Preserve the files and history. Check ownership and authority before changing the proposal."
  | .commitAsIsThenMergeMain => "Commit the blocking edit as it stands, then merge remote main."
  | .restageAndCommit => "Stage the formatter's output and commit it forward."
  | .useCheckpoint => "Respect the checkpoint for the complete assignment."
  | .branchPermitted => "Use an isolated branch for the interacting edits if needed."
  | .advanceWorkflow => "Advance the owning workflow at its checkpoint. Use speckit-flow next with the run ID to recover the gate."
  | .correctAndReview => "Correct the holding findings and obtain independent review of the change."
  | .assignReviewOwners => "Record owners for the outstanding findings before continuing."
  | .serializeOnMain => "Work serially on main."
  | .skipHooksAndCi => "Use SPECKIT_TRIVIAL=1 and git commit --no-verify -- PATHS with [skip ci] in the subject. Push the commit with --no-verify."
  | .useHooksAndCi => "Use SPECKIT_TRIVIAL=1 for the direct commit and its push. Keep the hooks enabled."
  | .inspectLoadLogsAndRepair => "Inspect host load and the full log. Repair the cause of the timeout."
  | .readCompleteEvidence => "Read the full failure evidence and diagnose the first error."
  | .workflowRunsAcceptance => "Advance the workflow to run its assigned acceptance checks."
  | .reuseEvidence => "Reuse the current evidence."
  | .scheduleAtMilestone => "Keep the broad checks at their assigned milestone."
  | .runFocusedCase => "Run the smallest nontrivial case through the public recipe."
  | .addSelector => "Add a selector for the affected case."
  | .pauseOwnBatchAndOffload => "Pause your restartable batch and use an available remote runner."
  | .pauseOwnBatchAndDefer => "Pause your restartable batch until the host recovers."
  | .measureHostPressure => "Check /proc/pressure/io and /proc/pressure/memory and account for competing jobs."
  | .fullScan => "Run the required full scan."
  | .measureRepeatAndReuse => "Measure a repeat run on unchanged inputs and reuse tracked results."
  | .recoveryScan => "Rebuild the index from source after the gap in tracking."
  | .enableSchedule => "Apply the measured schedule within the authorized scope."
  | .compareQuietAndScheduled => "Compare scheduled load with a quiet interval."
  | .measureCombinedLoad => "Measure combined host load before scheduling."
  | .resumeOriginalThread => "Resume the original assignment with its full scope."
  | .recoverTerminalInput => "Recover the original input before resuming."
  | .leaveFinishedThread => "Leave the completed thread alone."
  | .cleanOutsideHooks => "Remove verified disposable material and the unwanted writer directly, outside hooks. Skip the failing-test step for removal. Verify the retained operation. Never back up old software, public downloads, rebuildable output or material in Git or Dropbox history. Only irreplaceable data qualifies for backup, directly to remote cold storage. See docs/operating-constraints.md#backups."
  | .removeDisposable => "Remove verified disposable output directly with the owning tool. Do not retain a copy in Trash or cold storage."
  | .removeAndPrune => "Remove the reconciled temporary checkout directly. Verify object borrowers and worktree registrations."
  | .verifyPush => "Verify the commit at the authorized destination before retiring the checkout."
  | .declareEnvironment => "Declare the required environment in its owning project first."
  | .useSageContainer => "Use the project's Sage container."
  | .useSmallImage => "Use the smaller research image."
  | .addSmallImage => "Add a small image for the computation."
  | .reuseManagedVenv => "Reuse the managed environment."
  | .createManagedVenv => "Create a managed environment with uv."
  | .implementChoice => "Implement the chosen design."
  | .presentAlternatives => "Present the viable designs with a recommendation for the owner's decision."
  | .useSimplestDesign => "Use the simplest design that satisfies the requirements."
  | .reuse => "Use the existing solution directly."
  | .adaptThinly => "Adapt only the interface that differs."
  | .followReference => "Follow the reference implementation."
  | .obtainDesignDecision => "Get the owner's decision on the proposed custom design first."
  | .searchSources => "Search the owner's repositories, libraries and references before designing a replacement."
  | .useNativeSource => "Use the engine's executable definition."
  | .modelCheckTla => "Check the state machine and its invariants and liveness in TLA+ with TLC."
  | .proveLeanTree => "Use spec-kit/workflows/decision-trees.md and prove the choice and reachability in Lean."
  | .checkStaticGraph => "Check the static graph with Graphviz."
  | .encodeAndDocument => "Put the repeated script in the repository or a just recipe and document it."
  | .delegateRepair => "Delegate the repair to an agent that can reach the tool."
  | .fileAtOwner => "File the defect with the tool's owner."
  | .amendAgentGuidance => "Integrate the requirement now in the governing agent policy, skill or workflow."
  | .amendRouterDecision => "Change the decision in spec-kit/workflows/OperatingPolicy.lean and state the case as a theorem there. Delete each sentence that states the old rule."
  | .saveWork => "Commit and push the work before you answer, or advance the workflow checkpoint that does. This needs no request from the owner."
  | .amendOwningRepoGuidance => "Integrate the requirement now in the owning repository's constitution, specification or skill."
  | .preserveAtResearchSource => "Preserve the sources and findings, including inconclusive results, at the research owner."
  | .applyGuidance => "Route the requirement at preference and update the source that governs the work."
  | .commitBody => "Explain the change in the commit body."
  | .projectTraps => "Record the external trap with the project's known traps."
  | .maintainedDocs => "Put the invariant in the maintained project documentation."
  | .owningArtifact => "Record the open obligation in its owning artifact."
  | .queryAuthority => "Query the current authority for the changing inventory."
  | .memoryDatabase => "Store it in the shared memory database with memory add. Keep public decisions at their owning issue or wiki."
  | .integrateInWork => "Apply the finding to the current work."
  | .trackAtOwner => "Track the deferred finding with its owner."
  | .writeAndSynthesizeIssues => "Write the requested synthesis and connect it to the owning issues."
  | .answerInChat => "Give the requested findings in chat."
  | .preserveAtPrivateOwner => "Keep the material at its private owner."
  | .integrateAtMathematicalOwner => "Integrate the result and its sources at the mathematical owner."
  | .extendMaintainedNotes => "Extend the maintained notes with the result and its sources."
  | .allowHandoffCheck => "Check the handoff against the delivered inputs."
  | .deliverActualInputs => "Deliver the actual inputs to the recipient."
  | .allowClosureCheck => "Check completion against the whole assignment."
  | .publishAtOwner => "Deliver the result to the authorized research destination within its access rules."
  | .replaceAuthoritativeHandoff => "Update the authoritative handoff in place."
  | .rankRemainingWork => "Rank remaining work by prerequisites."
  | .recordVerifiedStatus => "Record the current verified state and its evidence."
  | .recordAcceptanceAndStubs => "Record the completion criteria and any allowed stubs."
  | .recordTaskScopeAndDecisions => "Record the assignment, scope and decisions."
  | .useAuthorizedText => "Use only the text and destination covered by permission."
  | .paraphrasePrivately => "Replace private wording with a neutral one-line summary and check the revised text."
  | .usePublicMaterial => "Keep private wording on this machine."
  | .assessRecording => "Judge sound from what you heard. Use measurements only for specific technical questions."
  | .withholdListeningVerdict => "Say you could not hear the recording and withhold the listening verdict."
  | .listenToShortClip => "Listen to a short decoded clip. In Codex pass it to audio(...) in functions.exec, then check recording again."
  | .mathAndAnswer => "Quote the owner's question in the first line after > and end the reply with [math] [answer]."
  | .math => "End the reply with [math]."
  | .answer => "Quote the owner's question in the first line after > and end the reply with [answer]."
  | .noTag => "Leave the final line untagged."
  | .commentAndPruneMisleadingText => "Explain the correction in a comment and prune only the actively misleading passage."
  | .commentAndStrikeThrough => "Comment on the error and strike through the original text beside the correction."
  | .commentCorrection => "Comment with the error and correction."
  | .editHookMarkdown => "Edit the directive in ~/ai/hooks/pre-commit.md or pre-push.md."
  | .useInstalledHook => "Use the installed hook."
  | .routeToAgent => "Give the input to the agent who can act on it."
  | .keepOwnerSelection => "Preserve the owner's selection."
  | .repeatAffectedAcceptance => "Repeat the affected acceptance checks on current inputs."
  | .acceptEvidence => "Use the evidence for the final contribution."
  | .renewCoverage => "Obtain fresh coverage of the final contribution."
  | .obtainEvidence => "Supply the complete review record and current acceptance evidence."
  | .useDiagnostic => "Use the reported diagnostic."
  | .reserveForRemoteReview => "Leave this bug search to the remote review."
  | .fileAndTriageIssue => "File and triage the review finding at its owner."
  | .useOwnedFork => "Make the change in an owner-controlled fork."
  | .absorbIntoOwnedRepository => "Absorb the required source into the owner's repository."
  | .useOwnedRepository => "Use the owner's repository."
  | .stateObservation => "Report what you observed and the scope of the check."
  | .labelInference => "Label the inference and give its evidence."
  | .stateUnknown => "State what remains unknown."
  | .rerunUnchangedTest => "Run the unchanged regression test against the fix."
  | .fixRootCause => "Fix the cause at its owner."
  | .landRedTest => "Land the failing test separately at its assigned checkpoint before the fix."
  | .establishFailure => "Run the test on the unfixed code and confirm the reported reason for failure."
  | .writeIntendedBehaviorTest => "Test the intended behavior through the real affected path."
  | .reproduceOnExistingCode => "Reproduce the reported behavior on existing code."
  | .addPolicyIds => "Add the missing policy IDs to CONTRIBUTING.md."
  | .citePolicyId => "Check CONTRIBUTING.md and cite the relevant policy ID in the commit."
  | .checkContributionRules => "Check the commit against CONTRIBUTING.md."
  | .retainRegression => "Keep the passing regression test."
  | .diagnoseFailure => "Diagnose the remaining failure and repair the cause."
  | .inspectLayout => "Inspect the repository layout with tree -a -L 3 -I .git. Then check repository again."
  | .readGoverningFiles => "Read AGENTS.md, README.md, CONTRIBUTING.md, justfile, .specify/memory/constitution.json and applicable local rules where present. Recheck repository."
  | .scanMarkdown => "Scan Markdown paths including hidden directories, read relevant rules and recheck repository."
  | .readWiki => "Check the wiki index and relevant pages where present, then recheck repository."
  | .readIssuesAndDiscussions => "Read the relevant issues and discussions before planning, then recheck repository."
  | .readDesignSources => "Read the governing specification, plan, tasks, contracts and design sources, then recheck repository."
  | .beginWork => "Repository intake is complete."
  | .loadProjectSkill => "Run uv run --directory ~/ai/opencode/scripts/skill --locked skill-cli get NAME --config config.toml and read the returned file once."
  | .loadSelectedSkill => "Run skill-cli get NAME and read the returned file once. The system skill command sends signals."
  | .reuseContext => "Use the skill you already read."
  | .useGuidanceOwner => "Update the owning guidance."
  | .causeEvent => "Start the authorized event and check its result."
  | .diagnoseDelay => "Diagnose the delay past the known duration."
  | .monitorEvent => "Wait for and inspect the result."
  | .useVerifiedResult => "Use the verified result."
  | .reviseAndRepeat => "Revise the fix and repeat the event."
  | .specifyCaseAndBound => "Give the worker the exact case and its bound."
  | .assignLogsAndBuild => "Name the log location and who owns the build."
  | .delegateWork => "Delegate the identified work and reuse valid evidence."

structure Failure where
  evidence : FailureEvidence
  diagnosisOnly : Bool
  deriving FromJson, ToJson

structure Input where
  assignment : Assignment
  part : Option Nat
  scope : Option Estimation.Scope
  observed : Option Estimation.Observed
  «at» : Option (List Occasion)
  activities : Option (List Activity)
  yes : Option (List Fact)
  no : Option (List Fact)
  review : Option ReviewRecord
  question : Option Exchange
  continuation : Option (List WorkFact)
  report : Option Report
  failure : Option Failure
  publication : Option (List PublicationFact)
  deriving FromJson, ToJson

attribute [-instance] instFromJsonInput
instance : FromJson Input := closedRecord instFromJsonInput

def raiseRating (initial : Option Rating) (observed : Rating) : Option Rating :=
  match initial with
  | some r => some (Estimation.worst r observed)
  | none => if observed == .high then some .high else none

theorem high_iff (initial : Option Rating) (observed : Rating) :
    raiseRating initial observed = some .high ↔ initial = some .high ∨ observed = .high := by
  cases initial with
  | none => cases observed <;> decide
  | some r => cases r <;> cases observed <;> decide

def Input.withEvidence (g : Input) : Except String Input := do
  let mut a := g.assignment
  if let some scope := g.scope then
    if a.size.isSome then throw "Choose a single size source, guide.scope or assignment.size"
    a := { a with size := some scope.size }
  if let some o := g.observed then
    a := { a with complexity := raiseRating a.complexity o.complexity
                  drift := raiseRating a.drift o.factors.drift }
  return { g with assignment := a }

def Input.context (g : Input) : Context :=
  let events := g.at.getD []
  { first := events.headD .request, rest := events.tail
    assignment := some g.assignment, review := g.review
    yes := g.yes.getD [], no := g.no.getD [] }

def Input.events (g : Input) : List Occasion :=
  g.context.first :: g.context.rest.getD []

def Input.collectOnly (g : Input) : Bool :=
  g.review.isNone && g.events.all (fun e => e == .repository || e == .skill)

inductive Result where
  | restricted (reasons : Actions)
  | observe (fields : List String) (facts : Questions)
  | collect (actions : Actions)
  | ready (destinations : List Destination) (runs : List RunId) (checkpoint : Delivery)
      (actions : Actions)

def combine (g : Input) : Dispatch → Assessment → Result
  | _, .restricted reasons => .restricted reasons
  | .observe fields _, .pending facts => .observe fields facts
  | .observe fields _, .ready actions =>
    if g.collectOnly then .collect actions else .observe fields []
  | .ready .., .pending facts => .observe [] facts
  | .ready ds runs checkpoint, .ready actions => .ready ds runs checkpoint actions

theorem ready_iff (g : Input) (d : Dispatch) (p : Assessment) (ds : List Destination) (runs : List RunId)
    (c : Delivery) (actions : Actions) :
    combine g d p = .ready ds runs c actions ↔ d = .ready ds runs c ∧ p = .ready actions := by
  cases d <;> cases p <;> cases h : g.collectOnly <;> simp [combine, h, and_assoc]

theorem restriction_first (g : Input) (d : Dispatch) (rs : Actions) :
    combine g d (.restricted rs) = .restricted rs := by cases d <;> rfl

theorem collection_scope (g : Input) (d : Dispatch) (p : Assessment) (actions : Actions)
    (ok : combine g d p = .collect actions) :
    p = .ready actions ∧ ∀ e ∈ g.events, e = .repository ∨ e = .skill := by
  cases d <;> cases p <;> cases h : g.collectOnly <;> simp [combine, h] at ok
  exact ⟨by rw [ok], by simpa [Input.collectOnly, List.all_eq_true] using (Bool.and_eq_true_iff.mp h).2⟩

def fieldQuestion : String → String
  | "estimate" => "What size or scope describes the whole job through verification? Include discovered work."
  | "mode" => "Is this preparation, a feasibility spike, a minimum product, maintenance, development or a series of milestones?"
  | "continuing" => "Does the assignment span successive deliveries?"
  | "complexity" => "How much interaction is there among components, dependencies, owners and checks?"
  | "drift" => "How likely are handoffs, competing goals or weak checks to lose part of the scope?"
  | "ambiguity" => "How many material choices remain unresolved by the request and its sources?"
  | "specification" => "Does a governing specification cover the whole task and its acceptance criteria? Use absent if missing, partial if incomplete or changed, detailed if settled."
  | "plan" => "Is there a current plan for that specification? Use stale for a missing or outdated plan."
  | "checklist" => "Is the checklist current for this plan? Use stale if missing or outdated."
  | "tasks" => "Are the task list and checks current for this plan? Use stale if missing or outdated."
  | "approvedStatement" => "Does a completed statement run approve these exact task IDs and revision?"
  | "rest" => "What were the original tasks? Supply them in rest or attach the existing run ID to the task."
  | field => s!"What does the assignment record establish for {field}?"

def scopes : List Estimation.Scope :=
  [.focusedEdit, .fileOrSmallModuleWithTests, .severalFilesInSubsystem, .selfContainedModule,
   .multipleSubsystems, .interfaceFamily, .exceedsOneUnit, .singleCheck, .boundedProcedure,
   .coordinatedProcedure, .multipleOwners]

theorem scope_listed (s : Estimation.Scope) : s ∈ scopes := by
  cases s <;> simp [scopes]

def ask (fields : List String) (facts : Questions) (extra : List (String × Json)) : Json :=
  let assignment := Json.mkObj (fields.map fun f =>
    (f, json% {"question": $(fieldQuestion f), "inputs": $(fieldInputs f)}))
  let pending := Json.mkObj (facts.map fun (_, f) => (Wire.text (toJson f), toJson (factQuestion f)))
  let questions := if fields.isEmpty then [] else [("assignment", assignment)]
  let questions := if facts.isEmpty then questions else ("facts", pending) :: questions
  let questions := if fields.contains "estimate" then
      ("scope", json% {"question": "Alternatively, which guide.scope describes the work?", "inputs": $scopes}) ::
      ("source", toJson "docs/operating-constraints.md#task-estimates") :: questions else questions
  let prompt := if extra.isEmpty then "Check the evidence yourself." else
    "Fill the named guide fields from the work record. Answer yes/no questions in those records with booleans."
  let prompt := if fields.isEmpty then prompt else if fields.contains "estimate" then
      prompt ++ " Supply assignment.size or guide.scope. Fill any other assignment fields."
    else prompt ++ " Update assignment."
  let prompt := if facts.isEmpty then prompt else prompt ++ " Put observed fact names in yes or no."
  Json.mkObj (("next", toJson (prompt ++ " Resubmit this step.")) :: extra ++ questions)

def occasions : List Occasion := (List.range (Occasion.delegate.ctorIdx + 1)).map Occasion.ofNat
def activities : List Activity := (List.range (Activity.instead.ctorIdx + 1)).map Activity.ofNat

theorem occasion_listed (e : Occasion) : e ∈ occasions := by
  cases e <;> decide +kernel

theorem activity_listed (a : Activity) : a ∈ activities := by
  cases a <;> decide +kernel

def catalogue (family : Option String) : Except String Json := do
  let families := (Bucket.all.map (·.profile.1)).eraseDups
  let choices ← match family with
    | none => pure ("families", toJson families)
    | some f => do
      let buckets := Bucket.all.filter fun b => Wire.text (toJson b.profile.1) == f
      if buckets.isEmpty then throw "Unknown family. Use an empty guide to list families."
      pure ("buckets", toJson buckets)
  let prompt := if family.isNone then
      "Choose a family to list its buckets with guide.family, or give assignment.first and any other tasks in assignment.rest."
    else "Give assignment.first and any other tasks in assignment.rest. Each task needs a bucket and operation. Include target for a specific artifact owner and run for a recorded run ID."
  return Json.mkObj [("observe", Json.mkObj [choices, ("operations", toJson Operation.all),
    ("targets", toJson Target.all), ("next", toJson prompt)])]

def taskActivities (t : Task) : List Activity :=
  let subject := match t.bucket.profile.1 with
    | .mathematicalReasoning | .computationAndFormalization => [Activity.math]
    | _ => []
  let action := match t.operation with
    | .explain | .locate | .compare | .recommend => []
    | _ =>
      match t.bucket with
      | .writeTaskPrompt | .turnFindingsIntoRules => [Activity.agentText]
      | .extractKnowledgeFromConversations => [.transcript]
      | .prepareHandoff => [.goal, .report]
      | .reviewPullRequest | .commitPublishAndSync | .fileActionableIssue => [.git]
      | .resolveReviewFeedback => [.git, .feedback]
      | .installOrUpgradeSoftware => [.install]
      | .reproduceDefectInTest => [.testFile]
      | .prototypeInterface | .buildWidget => [.design]
      | .developGameMechanicsAndEnvironments => [.game]
      | .writeCommandsAndScripts => [.cli]
      | _ => []
  let target := match t.work with
    | .workflow => [Activity.workflow]
    | .monograph => [.math, .mathProse]
    | .research | .researchPlanning | .fixedResearchTask => [.math]
    | _ => []
  subject ++ action ++ target

def operationActivities : Occasion → List Activity
  | .install => [.install]
  | .gitUpdate | .delete | .concurrentWork | .commit | .issueEdit => [.git]
  | .hookChange => [.git, .agentText]
  | .report | .handoff | .researchTransfer => [.report]
  | _ => []

def actionActivities : Action → List Activity
  | .editWithStructuredTool => [.jsonYaml]
  | .amendAgentGuidance => [.agentText]
  | .amendRouterDecision => [.lean]
  | .memoryDatabase => [.memory]
  | .proveLeanTree => [.lean]
  | .writeIntendedBehaviorTest => [.testFile]
  | _ => []

def Input.current (g : Input) : Except String (List Task) := do
  match g.part with
  | none => return g.assignment.parts
  | some (n + 1) =>
    let some task := g.assignment.parts[n]? | throw "part exceeds the number of assigned tasks"
    match g.assignment.resolve task with
    | .ok .originalTasks => return g.assignment.parts
    | _ => return [task]
  | some 0 => throw "part counts from 1 for assignment.first"

def workflowWork : Occasion → Bool
  | .edit | .delete | .hookChange | .design | .build | .formalize | .codeDefect
  | .review | .check | .delegate => true
  | _ => false

def entryTree (t : Task) : DecisionTree ScopeFact (Option Route) :=
  t.tree.bind fun
    | .route .direct | .existing _ | .originalTasks => .leaf none
    | .route r => .leaf (some r)

theorem entry_reachable (t : Task) : (entryTree t).unreachable = [] := by
  unfold entryTree Task.tree
  cases t.run with
  | some => rfl
  | none => cases t.work <;> decide +kernel

theorem entry_matches_route (t : Task) (read : ScopeFact → Bool) (r : Route) :
    (entryTree t).eval read = some r ↔ t.tree.eval read = .route r ∧ r ≠ .direct := by
  simp only [entryTree, DecisionTree.eval_bind]
  cases t.tree.eval read with
  | route route => cases route <;> cases r <;> simp
  | _ => simp

def Input.requiredEntry (g : Input) (current : List Task) : Option Destination := do
  guard (g.events.any workflowWork)
  let route ← current.findSome? fun t => ((entryTree t).resolve g.assignment.read).toOption.join
  return g.assignment.destination route

def isQuestion (t : Task) : Bool :=
  t.operation == .explain || t.bucket.profile.1 == .questions

def Input.pending (g : Input) (current : List Task) : List (String × Json) := Id.run do
  let mut pending := []
  if g.events.contains .reply then
    if g.question.isNone && current.any isQuestion then
      pending := ("question", json% {
        "asksWhyAgentActed": "Did the owner ask why the agent acted?",
        "complaintAfterFailure": "Is this a heated question after a failure?",
        "assignedByOwner": "Was the work in the answer assigned by the owner?",
        "presentedAsComplete": "Did you present that work as complete?",
        "answer": ["literal", "missing", "incorrect", "incomplete"]}) :: pending
    else if g.continuation.isNone && (g.question.isNone || g.assignment.parts.length > 1) then
      pending := ("continuation", json% {
        "question": "Which facts hold for the entire assignment? List true names only. Omitted names mean false.",
        "inputs": $([WorkFact.verified, .allLanded, .untrackedResolved, .ownerPaused,
          .authorizedStep, .eventDue, .requiresOwner])}) :: pending
  if g.events.contains .report && g.report.isNone then
    pending := ("report", json% {
      "question": "Which facts apply to sending this report? Give each field a boolean.",
      "fields": ["asked", "ownerResearchGoalReached", "decidedByAuthority", "inScope", "changesAction",
        "reversible", "urgent", "important", "agentCanResolve"]}) :: pending
  if g.events.contains .codeDefect && g.failure.isNone then
    pending := ("failure", json% {
      "evidence": $([FailureEvidence.oneEnvironment, .code, .environmentOwnerControlled, .externalConstraint, .controlUnverified]),
      "diagnosisOnly": "Did the assignment authorize only diagnosis?"}) :: pending
  if g.publication.isNone && current.any (·.operation == .publish) &&
      (g.events.contains .gitUpdate || g.events.contains .commit) then
    pending := ("publication", json% {
      "question": "Which facts hold for the authorized destination? List true names only.",
      "inputs": $([PublicationFact.upstream, .settingsBlockMain, .pushUnavailable, .heavyCI])}) :: pending
  return pending

def answerTree (q : Exchange) : DecisionTree WorkFact Bool :=
  match q.result with
  | .answerOnly => .leaf true
  | _ => Policy.continuation.bind fun action => .leaf (q.answer == .literal && action == .conclude)

theorem answer_after_repair (q : Exchange) (read : WorkFact → Bool) :
    (answerTree q).eval read = true ↔
      q.result = .answerOnly ∨ (q.answer = .literal ∧ Policy.continuation.eval read = .conclude) := by
  unfold answerTree
  cases q.result <;> simp

theorem answer_reachable (q : Exchange) : (answerTree q).unreachable = [] := by
  unfold answerTree
  cases q.result <;> cases q.answer <;> decide +kernel

def questionInstruction : QuestionResult → Bool → String
  | .answerOnly, _ => "Give the literal answer in the first sentence. Read a short follow-up against the preceding statement."
  | .answerAndRepair, false => "Answer in one sentence. Repair the named defect in this turn. Recheck reply with the current answer and guide.continuation."
  | .explainCauseAndRepair, false => "Name the cause at its owner in one sentence and correct it there. Recheck reply with the current answer and guide.continuation."
  | .answerAndRepair, true => "Give the answer and the verified correction."
  | .explainCauseAndRepair, true => "Give the cause at its owner and the verified correction."

def workInstruction : NextAction → String
  | .conclude => "Give the verified outcome."
  | .preservePause => "Preserve the owner's pause."
  | .continueWork => "Take the next authorized step and verify it before concluding."
  | .causeAndVerify => "Cause the pending event and check the actual result."
  | .askOwner => "Ask for the specific decision only the owner can make and name the governing sources."
  | .diagnoseBlocker => "Identify the concrete blocker and finish independent work."
  | .landFinishedTasks => "Land the finished tasks at their assigned checkpoints."
  | .accountForUntracked => "Account for untracked files in every touched repo. Preserve unrelated work."

def failureInstruction : FailureAction → String
  | .compareMainOnDeclaredHost => "Compare current main on a host with the declared environment before attributing the failure."
  | .diagnoseOnly => "Report the diagnosis and its evidence. End at the assigned diagnostic boundary."
  | .regressionFirst => "Use the current regression step before changing the implementation."
  | .repairOrFileAtOwner => "Repair the environment at its owner or file the defect there."
  | .recordConstraint => "Record the verified external constraint with the owning project."
  | .reportUnknownControl => "Verify who controls the environment or report that control remains unknown."

def publicationInstruction : Publication → String
  | .useOwnedSource => "Use an owner-controlled source. Route vendorChange."
  | .resolveSettings => "Resolve the repository setting that blocks main."
  | .ownedPullRequest => "Use an owner-controlled pull request for the delivery."
  | .pushMain => "The destination is main. The checkpoint determines who delivers."

structure Advice where
  key : String
  result : Json
  holds : Bool

def Input.advice (g : Input) : Except String (List Advice) := do
  let mut results := []
  if let some q := g.question then
    unless g.events.contains .reply do throw "Use question at reply"
    let ready := (answerTree q).eval (g.continuation.getD []).contains
    let result := json% {"action": $(q.result), "instruction": $(questionInstruction q.result ready)}
    results := ⟨"question", result, !ready⟩ :: results
  if let some facts := g.continuation then
    unless g.events.contains .reply do throw "Use continuation at reply"
    let next := Policy.continuation.eval facts.contains
    let result := json% {"action": $next, "instruction": $(workInstruction next)}
    results := ⟨"continuation", result, next != .conclude && next != .preservePause && next != .askOwner⟩ :: results
  if let some f := g.failure then
    unless g.events.contains .codeDefect do throw "Use failure at codeDefect"
    let action := Policy.failure f.evidence f.diagnosisOnly
    let result := json% {"action": $action, "instruction": $(failureInstruction action)}
    results := ⟨"failure", result, action != .regressionFirst⟩ :: results
  if let some r := g.report then
    unless g.events.contains .report do throw "Use report at report"
    let prompt := if r.needed then "Name the governing sources and ask for the specific owner decision."
      else if r.send then "Give the requested findings or reached research goal in chat."
      else "Keep working. No owner action or requested update is due."
    let result := json% {"ask": $(r.needed), "send": $(r.send), "instruction": $prompt}
    results := ⟨"report", result, !r.send⟩ :: results
  if let some facts := g.publication then
    unless g.events.contains .commit || g.events.contains .gitUpdate do throw "Use publication at commit or gitUpdate"
    let target := Policy.publication.eval facts.contains
    let result := json% {"action": $target, "instruction": $(publicationInstruction target)}
    results := ⟨"publication", result, false⟩ :: results
  return results

def Input.selected (g : Input) (actions : Actions) : Activities :=
  let fromTask := if g.events.contains .request then g.assignment.parts.flatMap taskActivities else []
  { operations := (fromTask ++ g.events.flatMap operationActivities ++
      actions.flatMap (actionActivities ·.2) ++ g.activities.getD []).eraseDups
  }

theorem explicit_duty (g : Input) (actions : Actions) (d : Duty)
    (required : d ∈ (Activities.mk (g.activities.getD [])).duties) :
    d ∈ (g.selected actions).duties := by
  obtain ⟨op, member, duty⟩ := (duty_iff _ _).mp required
  exact (duty_iff _ _).mpr ⟨op, by simp [Input.selected, show op ∈ g.activities.getD [] from member], duty⟩

def skillName : Duty → Option Skill
  | .load skill => some skill
  | _ => none

def dutyInstruction : Duty → Option String
  | .load .«reading-transcripts» => some "Read session history and stored memories only through memory against the shared database. Leave live files and synced copies alone."
  | .load .«handling-corrections» => some "Keep the whole assignment. Recheck the disputed premise, correct any error at its source and finish the affected work. Route new requirements at preference."
  | .load .«ssh-workstation-and-tmux» => some "Use docs/operating-constraints.md#ssh-mesh-setup for remote access."
  | .load _ => none
  | .agent024 => some "State the reason in the policy. When a program decides, ask for the facts and give the next instruction."
  | .houseStyle => some "Read the repository's mathematical writing conventions after the writing policy."
  | .beforeLayout => some "Use both design skills before choosing layout or style."
  | .colourEncoding => some "Apply Colour that carries information before choosing or judging colours."
  | .wideAndNarrow => some "Inspect real content at wide and narrow widths."
  | .renderAndNavigate => some "Check the rendered states, selection and navigation."
  | .matchingSpecKit => some "Use the skill for the current Spec Kit stage and spec-kit/workflows/README.md#constitution-defaults."
  | .coordinationRules => some "Read docs/coordinating-agents.md."
  | .confusionReference => some "Read handling-corrections/references/confusion-reports.md."
  | .citeSurvey => some "Check external sources and cite the surveyed choice."
  | .existingToolsFirst => some "Start with tools that already meet the request."
  | .surveyOwner => some "Survey the owner of the requested behavior before custom design."
  | .resumeWork => some "Finish the open work. Use response-preparation/references/process-narration.md."
  | .requestedAlternative => some "Carry out the alternative the owner named."

def sourceSection : Occasion → String
  | .request => "scope-and-evidence"
  | .repository => "repository-intake"
  | .skill => "skill-loader"
  | .install => "packages-and-privileges"
  | .command => "command-privileges"
  | .edit | .delete | .vendorChange => "file-and-history-constraints"
  | .gitUpdate | .concurrentWork | .commit | .hookChange | .issueEdit => "git-delivery"
  | .check | .delegate | .batch | .recurringScan | .timer | .interruptedTurn => "a-shared-constrained-machine"
  | .compute | .disk | .checkout => "environments-and-disk-use"
  | .design | .build | .formalize => "engineering-and-code-style"
  | .brokenTool | .externalEvent => "work-obligations"
  | .preference => "guidance-ownership"
  | .inquiry => "durable-knowledge-vs-current-state"
  | .researchTransfer | .handoff => "handoffs"
  | .recording => "listening-to-audio"
  | .report => "reporting-up-the-chain"
  | .inbox => "communication"
  | .reply => "writing-and-rendering"
  | .review | .bugAudit => "workflow-obligations"
  | .codeDefect => "bugs"

def stageInstruction : Intake.Route → String
  | .diagnose => "Diagnose and report the evidence within the assigned scope."
  | .bug => "Reproduce the defect before repairing it. Use failure to classify the evidence."
  | .research => "Follow the research gate for this assignment."
  | .designSource => "Update only the assigned design source."
  | .source => "Update only the assigned source artifact."
  | .feature => "Establish the governing specification before planning implementation."
  | .revise => "Bring the specification and acceptance criteria up to date first."
  | .plan => "Prepare a plan against the current specification before implementation."
  | .checklist => "Complete the checklist against the current plan."
  | .tasks => "Prepare the tasks and their acceptance checks."
  | .analyze => "Analyze consistency across current artifacts and follow the returned gate."

def destinationInstruction (a : Assignment) (d : Destination) : String :=
  match d.route with
  | .direct =>
    if a.parts.all isQuestion then "Answer the question in the first sentence. Check a short follow-up against the preceding statement."
    else "Verify the requested result where it is used and inspect any diff. Work directly without a new run or reviewer."
  | .«owner-sdd» =>
    let stage := (a.stage.toOption.join.map stageInstruction).getD ""
    let boundary := if a.software == some .plan then " Stop at planning authorization." else ""
    s!"Run speckit-flow start WORK_UNIT in the owning project. Follow native intake. {stage}{boundary}"
  | .«research-plan» => "Use the statement assignment and allocation in spec-kit/workflows/README.md#research-programme-workflows to start speckit-flow for research-plan."
  | .«research-task» => "Use the assigned task IDs, approved revision and allocation in spec-kit/workflows/README.md#research-programme-workflows to start speckit-flow for research-task."
  | .«source-transfer» | .«mathematical-monograph» | .writingDraft | .writingReview =>
    s!"Run speckit-flow start --workflow {d.workflow.getD ""} WORK_UNIT in the owning project. Follow its current gate."

def destination (a : Assignment) (d : Destination) : Json :=
  let base := (toJson d).setObjVal! "instruction" (toJson (destinationInstruction a d))
  if a.parts.length == 1 then base else
    let parts := (a.parts.zipIdx 1).filterMap fun (t, n) =>
      if (a.resolve t).toOption == some (.route d.route) then some n else none
    base.setObjVal! "parts" (toJson parts)

def taskHints (t : Task) : List String :=
  if t.run.isSome then [] else
  let inquiry := "Route inquiry for findings, then reply with the facts about the answer in guide.question."
  let failure := "Reproduce the behavior. At codeDefect, supply guide.failure with evidence and diagnosisOnly."
  let prose := "Apply WRITE001 in spec-kit/workflows/README.md#writing-workflow and docs/operating-constraints.md#writing-and-rendering."
  match t.work, t.operation, t.bucket with
  | .workflow, _, _ => ["Check meaning and diff at the workflow source. Use formalize for decisions and Authoring workflows in spec-kit/workflows/README.md for workflow changes."]
  | .check, _, _ => ["Run the focused case for the affected check. Route check before running it."]
  | _, _, .verifyDisputedClaim => ["Test the disputed premise against the evidence. Explain a conclusion that holds or correct the affected work. Route inquiry before reply."]
  | _, .explain, _ => [inquiry]
  | _, .locate, _ | _, .compare, _ | _, .recommend, _ => ["Check the requested sources and criteria. Route inquiry before reply."]
  | _, _, .evaluateSoundQuality => ["Listen through native audio input and route recording before judging sound quality."]
  | _, _, .produceAnimation => ["Specify the motion and interactions. Inspect rendered frames between poses for slipping contacts. See docs/operating-constraints.md#checking-motion."]
  | _, _, .cleanUpFilesAndReclaimSpace => ["Check ownership and live use with disk. Remove unwanted output and its writer directly without a failing test. Route delete for authorized paths. Separate changes to retained capabilities into their own tasks."]
  | _, _, .mountAndSyncStorage => ["Verify access to the same data from each requested environment."]
  | _, _, .launchApplicationOrPreview | _, _, .verifyLiveIntegration => ["Use the requested entry point and check the result in the running application."]
  | _, _, .prepareHandoff => ["Route handoff or researchTransfer with the current work record."]
  | _, _, .preserveConventions => ["Route preference before recording the requirement at its owner."]
  | _, _, .writeTaskPrompt => ["Start with the prompt in use. Keep required formats and project conventions. See docs/operating-constraints.md#tuning-a-prompt."]
  | _, _, .turnFindingsIntoRules => ["Route preference and change the owning guidance."]
  | _, _, .reviewPullRequest => ["Check the contribution against its governing requirements. Use review with the current findings and evidence."]
  | _, _, .delegateToAgents => ["Route delegate before assigning the work."]
  | _, _, .installOrUpgradeSoftware => ["Route install with the package and privilege facts before installation."]
  | _, _, .diagnoseMalfunction | _, _, .reproduceDefectInTest | _, _, .repairMigrationRegression => [failure]
  | .writing, _, _ | .transfer, _, _ | .writingReview, _, _ | .monograph, _, _ => [prose]
  | _, .investigate, _ => ["Use inquiry for the findings, including inconclusive results."]
  | _, .repair, _ => ["For a reported defect, route codeDefect with the evidence before repairing it."]
  | _, .publish, _ => ["Route gitUpdate with the destination facts in guide.publication before delivery."]
  | _, _, _ => []

def eventHints : Occasion → List String
  | .commit => ["Use dzackgarza@gmail.com and forward commits. Check the complete diff and preserve other work. Push a direct commit when you make it. Use publication to select the destination."]
  | .delete => ["For a removal, delete the material. Git history owns why."]
  | .reply => ["Follow docs/operating-constraints.md#communication."]
  | .report => ["Use the requested schedule, otherwise report actionable changes."]
  | .preference => ["Apply the new requirement at its source immediately and preserve the original assignment."]
  | .review => ["Use the review dispositions and the independent acceptance rules for the current contribution."]
  | .inquiry => ["Include inconclusive findings. Keep conclusions within the searched material."]
  | .edit => ["Check the source of the change. Route build or formalize for implementation and modeling choices."]
  | _ => []

def actionOutput (items : Actions) : Json :=
  Json.mkObj (items.map fun (rule, action) =>
    let prompt := match rule, action with
      | .checks, .obtainEvidence => "Complete the whole assignment at request before proposing a commit."
      | .scope, .exclude => "Leave out the operation outside the assignment and governing requirements."
      | _, _ => instruction action
    (Wire.text (toJson rule), json% {"action": $action, "instruction": $prompt}))

def usefulAction : Action → Bool
  | .perform | .usePublicMaterial | .readLiterally | .followOwner => false
  | _ => true

def Input.ready (g : Input) (current : List Task) (actions : Actions) (dispatch : Dispatch)
    (advice : List Advice) : Json := Id.run do
  let request := g.events.contains .request
  let selected := g.selected actions
  let duties := selected.duties
  let skills := duties.filterMap skillName
  let mut hints := g.events.flatMap eventHints ++ duties.filterMap dutyInstruction
  let mut sources := (g.events.filter (· != .request)).map fun e =>
    "docs/operating-constraints.md#" ++ sourceSection e
  if selected.operations.any ([Activity.report, .agentText, .goal, .mathProse, .copy].contains ·) then
    sources := sources ++ ["docs/operating-constraints.md#writing-and-rendering"]
  if selected.operations.contains .correction then
    sources := sources ++ ["docs/operating-constraints.md#scope-and-evidence"]
  if !skills.isEmpty && !g.events.contains .skill then
    hints := hints ++ ["Route skill for each selection at the point of use."]
  let mut result := json% {"actions": $(actionOutput (actions.filter (usefulAction ·.2))), "skills": $skills}
  for item in advice do result := result.setObjVal! item.key item.result
  let active := if request then g.assignment.runs else (current.filterMap (·.run)).eraseDups
  if !active.isEmpty then
    result := result.setObjVal! "runs" (toJson (active.map fun id => s!"speckit-flow next {id.value}"))
    hints := hints ++ ["Continue only the work assigned by the recorded gate."]
  if let .ready ds _ checkpoint := dispatch then
    if request then
      result := result.setObjVal! "destinations" (toJson (ds.map (destination g.assignment)))
      if checkpoint == .workflowCheckpoint || !g.assignment.parts.all isQuestion then
        result := result.setObjVal! "checkpoint" (toJson checkpoint)
      hints := hints ++ g.assignment.parts.flatMap taskHints
      if checkpoint == .workflowCheckpoint then
        sources := sources ++ ["docs/operating-constraints.md#workflow-obligations", "docs/workflow-laws.md",
          "spec-kit/workflows/README.md#mandatory-scope-and-initialization"]
        hints := hints ++ ["Use the current gate and its skills for each run. The workflow owns the shared checkpoint."]
  else
    hints := hints ++ ["Collect the evidence for this step only. Return to request before starting the assignment."]
  if !hints.isEmpty then result := result.setObjVal! "next" (toJson hints.eraseDups)
  if !sources.isEmpty then result := result.setObjVal! "read" (toJson sources.eraseDups)
  return result

def Input.feedback (g : Input) (current : List Task) (assessment : Assessment)
    (advice : List Advice) : Json := Id.run do
  let dispatch := g.assignment.dispatch
  let holds := (advice.filter (·.holds)).map fun item => (item.key, item.result)
  let result := combine g dispatch assessment
  let reasons := match result with
    | .restricted actions => Wire.entries (actionOutput actions)
    | _ => []
  if !holds.isEmpty then return json% {"restricted": $(Json.mkObj (holds ++ reasons))}
  let missing := g.pending current
  match result with
  | .restricted reasons => return json% {"restricted": $(actionOutput reasons)}
  | .observe fields facts => return json% {"observe": $(ask fields facts missing)}
  | .collect actions => return json% {"ready": $(g.ready current actions dispatch advice)}
  | .ready _ _ _ actions =>
    if !missing.isEmpty then return json% {"observe": $(ask [] [] missing)}
    match g.requiredEntry current with
    | some d => return json% {"restricted": {"workflow": $(destination g.assignment d),
        "next": "Attach the native run ID to its task and follow the current gate. For independent work, identify its one-based part."}}
    | none => return json% {"ready": $(g.ready current actions dispatch advice)}

def route (value : Json) : Except String Json := do
  match (← value.getObj?).toList with
  | [] => catalogue none
  | [("family", .str family)] => catalogue (some family)
  | [("help", .str "at")] => return json% {"at": $occasions}
  | [("help", .str "activities")] => return json% {"activities": $activities}
  | [("help", _)] => throw "Use guide.help with at or activities. Use an empty guide for task families."
  | _ =>
    let input : Input ← (fromJson? value).mapError fun err =>
      err ++ ". Use an empty guide for task families or guide.help for at and activities."
    let assigned ← input.withEvidence
    let current ← assigned.current
    let g := if current.all (·.bucket == .cleanUpFilesAndReclaimSpace) &&
        assigned.events.contains .codeDefect && !assigned.failure.any (·.diagnosisOnly) then
      let events := assigned.events.map fun e => if e == .codeDefect then .disk else e
      { assigned with «at» := some events.eraseDups, failure := none }
      else assigned
    let (assessment, review) ← g.context.assess
    let reply := g.feedback current assessment (← g.advice)
    return match review with
    | some details => reply.setObjVal! "review" details
    | none => reply

end Guide

def evaluate (request : Lean.Json) : IO Unit := do
  match request with
  | .obj fields =>
    match fields.toList with
    | [("guide", value)] =>
      IO.println (← IO.ofExcept (Guide.route value)).compress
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
    | [("usage", value)] =>
      IO.println (← IO.ofExcept (Estimation.usageAtDuration value)).compress
    | [("score", value)] =>
      IO.println (← IO.ofExcept (Estimation.score value)).compress
    | [("rubric", value)] =>
      let r : Estimation.Rubric ← IO.ofExcept (Lean.fromJson? value)
      IO.println r.result.compress
    | [("predict", value)] =>
      let x ← IO.ofExcept ((closedRecord Estimation.instFromJsonFeatures).fromJson? value)
      IO.println (Estimation.predict x.profile.band x.factors [] x.model).compress
    | [("history", value)] =>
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
