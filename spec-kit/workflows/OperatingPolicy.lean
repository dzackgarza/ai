import DecisionTree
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

inductive Operation where
  | workflowDefinition | recipeHookOrCheck | software | transformSuppliedText
  | developMathMonograph | newProse | findingsOnly | researchPlanning | fixedResearchTask
  deriving Repr, DecidableEq

structure Scope where
  smallDiff : Bool := false
  unchangedContentAndBehavior : Bool := false
  boundedOwnerDirectiveNeedsNoSpec : Bool := false
  disproportionateWorkflowCost : Bool := false
  deriving Inhabited

inductive ScopeFact where
  | small | unchanged | bounded | disproportionate
  deriving Repr, DecidableEq

def Scope.read (s : Scope) : ScopeFact → Bool
  | .small => s.smallDiff
  | .unchanged => s.unchangedContentAndBehavior
  | .bounded => s.boundedOwnerDirectiveNeedsNoSpec
  | .disproportionate => s.disproportionateWorkflowCost

def trivialTree : DecisionTree ScopeFact Bool :=
  .ask .small (.leaf true)
    (.ask .unchanged (.leaf true)
      (.ask .bounded (.leaf true)
        (.ask .disproportionate (.leaf true) (.leaf false))))

inductive Route where
  | direct | «owner-sdd» | «source-transfer» | «mathematical-monograph»
  | writingDraft | writingReview | «research-plan» | «research-task»
  deriving Repr, DecidableEq

def nativeRoute : Operation → Route
  | .workflowDefinition | .recipeHookOrCheck => .direct
  | .software => .«owner-sdd»
  | .transformSuppliedText => .«source-transfer»
  | .developMathMonograph => .«mathematical-monograph»
  | .newProse => .writingDraft
  | .findingsOnly => .writingReview
  | .researchPlanning => .«research-plan»
  | .fixedResearchTask => .«research-task»

def assignmentTree (op : Operation) : DecisionTree ScopeFact Route :=
  trivialTree.bind fun exempt => .leaf (if exempt then .direct else nativeRoute op)

def assignment (op : Operation) (s : Scope := {}) : Route :=
  (assignmentTree op).eval s.read

theorem direct_iff (op : Operation) (s : Scope) :
    assignment op s = .direct ↔ op = .workflowDefinition ∨ op = .recipeHookOrCheck ∨
      s.smallDiff ∨ s.unchangedContentAndBehavior ∨ s.boundedOwnerDirectiveNeedsNoSpec ∨
      s.disproportionateWorkflowCost := by
  rcases s with ⟨a,b,c,d⟩
  cases a <;> cases b <;> cases c <;> cases d <;> cases op <;> decide

theorem fixed_task_never_replans (s : Scope) :
    assignment .fixedResearchTask s ≠ .«research-plan» := by
  simp only [assignment, assignmentTree, DecisionTree.eval_bind, DecisionTree.eval_leaf]
  split <;> decide

def mixed (first : Operation) (rest : List Operation) (scope : Scope) : List Route :=
  (first :: rest).map fun op => assignment op scope

theorem retains_each_operation (first op : Operation) (rest : List Operation) (s : Scope)
    (h : op ∈ first :: rest) : assignment op s ∈ mixed first rest s :=
  List.mem_map.mpr ⟨op, h, rfl⟩

inductive Delivery where
  | workflowCheckpoint | directDocsSkipCI | directWithHooks
  deriving Repr, DecidableEq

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
  | obtainEvidence | correctAndReview | recordDebtAndContinue | assignOwnerAndContinue | proceed
  deriving Repr, DecidableEq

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
      (.ask .other (.leaf .recordDebtAndContinue) (.leaf .proceed)))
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
  deriving Repr, DecidableEq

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

def bound (r : Route) : Bool :=
  match source r with
  | none => r == .direct
  | some w =>
    r != .direct && Table.workflows.contains w.id &&
    (Generate.catalog.countP (fun entry => entry.2.id == w.id) == 1) &&
    match intake r with
    | none => true
    | some choice => w.steps.any fun
      | .gate "intake" g => (g.first :: g.alternatives).contains choice
      | _ => false

set_option maxRecDepth 16384 in
theorem bound_for_every_route (r : Route) : bound r = true := by
  cases r <;> decide +kernel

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

inductive Task where
  | editWorkflow | editCheck | implement | diagnose | repair
  | translate | rewrite | migrateText | synthesize | write | developMonograph | inspectText
  | defineProposition | settleProposition
  deriving Repr, DecidableEq, Lean.FromJson

def classify : Task → Operation
  | .editWorkflow => .workflowDefinition
  | .editCheck => .recipeHookOrCheck
  | .implement | .diagnose | .repair => .software
  | .translate | .rewrite | .migrateText | .synthesize => .transformSuppliedText
  | .write => .newProse
  | .developMonograph => .developMathMonograph
  | .inspectText => .findingsOnly
  | .defineProposition => .researchPlanning
  | .settleProposition => .fixedResearchTask

inductive Change where
  | documentation | implementation | test | recipe | hook | formatting | relocation
  deriving Repr, DecidableEq, Lean.FromJson

structure Edit where
  kind : Change
  additions : Nat
  deletions : Nat
  deriving Lean.FromJson

structure Assignment where
  first : Task
  rest : Option (List Task)
  changes : Option (List Edit)
  boundedOwnerDirectiveNeedsNoSpec : Option Bool
  disproportionateWorkflowCost : Option Bool
  deriving Lean.FromJson

def Assignment.scope (a : Assignment) : Scope :=
  let changes := a.changes.getD []
  { smallDiff := !changes.isEmpty && changes.foldl (fun n e => n + e.additions + e.deletions) 0 < 50
    unchangedContentAndBehavior := !changes.isEmpty &&
      changes.all fun e => e.kind == .formatting || e.kind == .relocation
    boundedOwnerDirectiveNeedsNoSpec := a.boundedOwnerDirectiveNeedsNoSpec.getD false
    disproportionateWorkflowCost := a.disproportionateWorkflowCost.getD false }

def Assignment.routes (a : Assignment) : List Route :=
  mixed (classify a.first) ((a.rest.getD []).map classify) a.scope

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

def Assignment.documentsOnly (a : Assignment) : Bool :=
  let changes := a.changes.getD []
  !changes.isEmpty && changes.all (·.kind == .documentation)

theorem every_task_bound (a : Assignment) (t : Task) (h : t ∈ a.first :: a.rest.getD []) :
    ∃ r ∈ a.routes, r = assignment (classify t) a.scope ∧ bound r = true := by
  refine ⟨_, ?_, rfl, bound_for_every_route _⟩
  apply retains_each_operation
  exact List.mem_map.mpr ⟨t, h, rfl⟩

theorem no_assumed_exemption (a : Assignment) (missing : a.changes = none)
    (scope : a.boundedOwnerDirectiveNeedsNoSpec = none)
    (cost : a.disproportionateWorkflowCost = none) :
    trivialTree.eval a.scope.read = false ∧ a.documentsOnly = false := by
  simp [trivialTree, Scope.read, Assignment.scope, Assignment.documentsOnly, missing, scope, cost]

def Assignment.checkpoint (a : Assignment) : Delivery :=
  if a.routes.all (· == .direct) then delivery .direct a.documentsOnly else .workflowCheckpoint

theorem mixed_checkpoint (a : Assignment) (r : Route) (mem : r ∈ a.routes) (h : r ≠ .direct) :
    a.checkpoint = .workflowCheckpoint := by
  unfold Assignment.checkpoint
  split
  · next all => exact False.elim (h (eq_of_beq (List.all_eq_true.mp all r mem)))
  · rfl

def Assignment.dispatch (a : Assignment) : List (String × Option String × List String × Delivery) :=
  a.routes.eraseDups.map fun r =>
    let checkpoint := a.checkpoint
    match source r with
    | none => ("direct", none, [], checkpoint)
    | some w => (w.id, intake r, w.inputs.filterMap (fun
        | .required k _ | .choice k _ => some k
        | .optional .. => none), checkpoint)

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

structure ReviewRecord where
  kind : Review
  evidence : Evidence
  rounds : Nat
  holding : Bool
  other : Bool
  rackAvailable : Bool
  deriving Lean.FromJson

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
  | wideAndNarrow | renderAndNavigate | matchingSpecKit | chatRecipes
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
  | .transcript => .leaf [.load .«reading-transcripts»]
  | .chatOnSteroids => .leaf [.chatRecipes]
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

def evaluate (request : Lean.Json) : IO Unit := do
  match request with
  | .obj fields =>
    match fields.toList with
    | [("continuation", value)] =>
      let facts : List WorkFact ← IO.ofExcept (Lean.fromJson? value)
      IO.println (Lean.toJson (continuation.eval facts.contains)).compress
    | [("publication", value)] =>
      let facts : List PublicationFact ← IO.ofExcept (Lean.fromJson? value)
      IO.println (Lean.toJson (publication.eval facts.contains)).compress
    | [("activities", value)] =>
      let a : Activities ← IO.ofExcept (Lean.fromJson? value)
      IO.println (Lean.toJson a.duties).compress
    | [("assignment", value)] =>
      let a : Assignment ← IO.ofExcept (Lean.fromJson? value)
      IO.println (repr a.dispatch)
    | [("question", value)] =>
      let x : Exchange ← IO.ofExcept (Lean.fromJson? value)
      IO.println (repr x.result)
    | [("intake", value)] =>
      let assigned : Bool ← IO.ofExcept (Lean.fromJson? (Wire.get value "assigned"))
      let seen ← IO.ofExcept (Contract.check Intake.observation (Wire.get value "observation"))
      IO.println (Intake.route (Intake.facts assigned seen)).name
    | [("review", value)] =>
      let r : ReviewRecord ← IO.ofExcept (Lean.fromJson? value)
      IO.println (repr (review r.kind r.evidence r.rounds r.holding r.other,
        reviewer r.kind r.rackAvailable))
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
