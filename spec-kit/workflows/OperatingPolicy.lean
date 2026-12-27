namespace Policy

inductive QuestionResult where
  | answerOnly | answerAndRepair | explainCauseAndRepair
  deriving Repr, DecidableEq

def question (asksWhyAgentActed complaintAfterFailure answerExposesUnfinishedAssignment : Bool) :
    QuestionResult :=
  if asksWhyAgentActed then .explainCauseAndRepair
  else if complaintAfterFailure || answerExposesUnfinishedAssignment then .answerAndRepair
  else .answerOnly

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

def trivial (s : Scope) : Bool :=
  s.smallDiff || s.unchangedContentAndBehavior || s.boundedOwnerDirectiveNeedsNoSpec ||
    s.disproportionateWorkflowCost

inductive Route where
  | direct | «owner-sdd» | «source-transfer» | «mathematical-monograph»
  | writingDraft | writingReview | «research-plan» | «research-task»
  deriving Repr, DecidableEq

def assignment (op : Operation) (s : Scope := {}) : Route :=
  if trivial s then .direct else
  match op with
  | .workflowDefinition | .recipeHookOrCheck => .direct
  | .software => .«owner-sdd»
  | .transformSuppliedText => .«source-transfer»
  | .developMathMonograph => .«mathematical-monograph»
  | .newProse => .writingDraft
  | .findingsOnly => .writingReview
  | .researchPlanning => .«research-plan»
  | .fixedResearchTask => .«research-task»

theorem direct_iff (op : Operation) (s : Scope) :
    assignment op s = .direct ↔ op = .workflowDefinition ∨ op = .recipeHookOrCheck ∨
      s.smallDiff ∨ s.unchangedContentAndBehavior ∨ s.boundedOwnerDirectiveNeedsNoSpec ∨
      s.disproportionateWorkflowCost := by
  rcases s with ⟨a,b,c,d⟩
  cases a <;> cases b <;> cases c <;> cases d <;> cases op <;> decide

theorem fixed_task_never_replans (s : Scope) :
    assignment .fixedResearchTask s ≠ .«research-plan» := by
  unfold assignment
  split <;> decide

def mixed (first : Operation) (rest : List Operation) (scope : Scope) : List Route :=
  (first :: rest).map fun op => assignment op scope

theorem retains_each_operation (first op : Operation) (rest : List Operation) (s : Scope)
    (h : op ∈ first :: rest) : assignment op s ∈ mixed first rest s :=
  List.mem_map.mpr ⟨op, h, rfl⟩

inductive Delivery where
  | workflowCheckpoint | directDocsSkipCI | directWithHooks
  deriving Repr, DecidableEq

def delivery (r : Route) (docsOnly : Bool) : Delivery :=
  if r != .direct then .workflowCheckpoint
  else if docsOnly then .directDocsSkipCI else .directWithHooks

theorem skip_iff (r : Route) (docs : Bool) :
    delivery r docs = .directDocsSkipCI ↔ r = .direct ∧ docs = true := by
  cases r <;> cases docs <;> decide

inductive Evidence where
  | absent | stale | incomplete | invalid | current
  deriving Repr, DecidableEq

inductive ReviewAction where
  | obtainEvidence | correctAndReview | recordDebtAndContinue | assignOwnerAndContinue | proceed
  deriving Repr, DecidableEq

inductive Review where
  | design | specification | plan | contribution | research
  deriving Repr, DecidableEq

def review (kind : Review) (evidence : Evidence) (rounds : Nat)
    (holding otherFindings : Bool) : ReviewAction :=
  if evidence != .current then .obtainEvidence
  else if holding then
    match kind with
    | .design | .specification | .plan =>
      if rounds ≥ 3 then .assignOwnerAndContinue else .correctAndReview
    | .contribution | .research => .correctAndReview
  else if otherFindings then .recordDebtAndContinue else .proceed

theorem evidence_required (k : Review) (e : Evidence) (n : Nat) (h d : Bool) :
    review k e n h d = .obtainEvidence ↔ e ≠ .current := by
  by_cases limit : n ≥ 3 <;> cases e <;> cases k <;> cases h <;> cases d <;>
    simp [review, limit]

theorem acceptance_uncapped (k : Review) (n : Nat) (d : Bool)
    (h : k = .contribution ∨ k = .research) :
    review k .current n true d = .correctAndReview := by
  rcases h with rfl | rfl <;> rfl

def askOwner (decidedByAuthority inScope changesAction reversible urgent important
    agentCanResolve : Bool) : Bool :=
  !decidedByAuthority && inScope && changesAction && !reversible && urgent && important &&
    !agentCanResolve

def notifyOwner (asked goalReached needsOwner : Bool) : Bool :=
  asked || goalReached || needsOwner

theorem escalation_requires_owner (a b c d e f g : Bool)
    (h : askOwner a b c d e f g) : a = false ∧ g = false := by
  simp [askOwner] at h
  exact ⟨h.1.1.1.1.1.1, h.2⟩

theorem unsolicited_iff (goal needsOwner : Bool) :
    notifyOwner false goal needsOwner ↔ goal ∨ needsOwner := by
  simp [notifyOwner]

inductive FailureEvidence where
  | oneEnvironment | code | environmentOwnerControlled | externalConstraint | controlUnverified
  deriving Repr, DecidableEq

inductive FailureAction where
  | compareMainOnDeclaredHost | diagnoseOnly | regressionFirst | repairOrFileAtOwner
  | recordConstraint | reportUnknownControl
  deriving Repr, DecidableEq

def failure (e : FailureEvidence) (diagnosisOnly : Bool) : FailureAction :=
  match e with
  | .oneEnvironment => .compareMainOnDeclaredHost
  | .code => if diagnosisOnly then .diagnoseOnly else .regressionFirst
  | .environmentOwnerControlled => if diagnosisOnly then .diagnoseOnly else .repairOrFileAtOwner
  | .externalConstraint => .recordConstraint
  | .controlUnverified => .reportUnknownControl

theorem repair_requires_attribution (e : FailureEvidence) (d : Bool) :
    (failure e d = .regressionFirst ∨ failure e d = .repairOrFileAtOwner) ↔
      (e = .code ∨ e = .environmentOwnerControlled) ∧ d = false := by
  cases e <;> cases d <;> decide

inductive ReviewOwner where
  | clerk | rack | independentSubagent
  deriving Repr, DecidableEq

def reviewer (k : Review) (rackAvailable : Bool) : ReviewOwner :=
  match k with
  | .contribution | .research => .clerk
  | .design | .specification | .plan => if rackAvailable then .rack else .independentSubagent

theorem registered_verdict_iff (k : Review) (available : Bool) :
    reviewer k available = .clerk ↔ k = .contribution ∨ k = .research := by
  cases k <;> cases available <;> decide

theorem cap_iff (k : Review) (n : Nat) (d : Bool) :
    review k .current n true d = .assignOwnerAndContinue ↔
      (k = .design ∨ k = .specification ∨ k = .plan) ∧ 3 ≤ n := by
  by_cases limit : 3 ≤ n <;> cases k <;> simp [review, limit]

end Policy
