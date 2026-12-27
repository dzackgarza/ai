import Contract
import DecisionTree
import Intake

namespace Policy

@[instance_reducible]
def closedRecord {α : Type} [Lean.ToJson α] (decoder : Lean.FromJson α) :
    Lean.FromJson α where
  fromJson? j := do
    let value ← decoder.fromJson? j
    let fields ← (Lean.toJson value).getObj?
    for key in (← j.getObj?).keys do
      unless fields.contains key do throw s!"Unexpected field {key}"
    return value

inductive Family where
  | questions | sources | mathematicalReasoning | computationAndFormalization
  | writingAndPublication | teachingAndLearning | dataAndRetrieval | software | debuggingAndTesting
  | repositoryAndDelivery | projectManagement | systems | agentsAndAutomation | continuity
  | visualAndInteractive | musicAndAudio | personal
  deriving Repr, DecidableEq, Lean.ToJson

inductive Bucket where
  | lookUpCurrentFact | explainMechanism | verifyDisputedClaim | findExistingSolution
  | filterSolutionsByConstraints | compareAlternatives | recommendSolution
  | estimateFeasibilityAndResources
  | searchLiterature | establishAttributionAndPriority | surveyStateOfTheArt | digestFullSources
  | checkClaimsAgainstPrimarySources | locateMissingSources | repairBibliographicMetadata
  | organizeReferenceLibrary | compileAnnotatedBibliography
  | defineMathematicalObjects | explainMathematicalPhenomenon | constructExamples
  | testConjecturesAndCounterexamples | classifyMathematicalObjects | formulateResearchQuestion
  | critiqueProofStrategy | repairOrReplaceProofStrategy | stateAndProveResult
  | performCalculation | verifyCalculation | recognizeNumericalPatterns | deriveGrowthBounds
  | implementMathematicalAlgorithm | reproduceComputationalResults | developNotebook
  | identifyFormalizationPrerequisites | formalizeArgument
  | outlineWork | synthesizeDocument | proofreadProse | translateTechnicalMaterial
  | summarizeSources | transcribeManuscriptOrScan | convertDocumentFormat
  | normalizeNotationAndTerminology | repairCitationsAndReferences | diagnoseCompilationAndRendering
  | editLiveDocument | publishWork
  | createStudyGuide | generateExamsAndSolutions | prepareGradingMaterials | administerCoursework
  | generateFlashcards | organizeLearningMaterials
  | extractStructuredData | designSchema | queryAndFilterData | generateCataloguesAndIndexes
  | exposeKnowledgeThroughApi | evaluateRetrieval
  | specifyFeature | designDomainApi | designProgrammingLanguage | writeCommandsAndScripts
  | implementPluginOrExtension | integrateComponents | maintainTypeDeclarations
  | refactorOrRedesignSoftware | repairMigrationRegression | maintainRepositoryDocumentation
  | diagnoseMalfunction | reproduceDefectInTest | constructPositiveAndNegativeInputs
  | assessTestCoverage | verifyLiveIntegration | attributeResourceUsage
  | benchmarkHardwareOrSoftware | controlResourceUsage
  | createOrForkRepository | investigateChangeHistory | recoverLostWork | reconcileRepositoryState
  | commitPublishAndSync | reviewPullRequest | resolveReviewFeedback
  | configureContinuousIntegration | maintainRepositoryHygiene
  | inventoryOpenWork | consolidateObligations | fileActionableIssue | planRemediation
  | decomposeAssignment | prioritizeByPrerequisites | maintainRoadmapsAndMilestones | executePlan
  | assessProgress
  | installOrUpgradeSoftware | manageDependenciesAndEnvironments | packageRuntime
  | cleanUpFilesAndReclaimSpace | investigateProcessesAndServices | configureDesktopAndShell
  | mountAndSyncStorage | operateRemoteMachine | connectExternalDevices | launchApplicationOrPreview
  | configureAgentRolesAndProviders | writeTaskPrompt | turnFindingsIntoRules | evaluateModelAnswer
  | analyzeRecurringAgentFailures | diagnoseAgentHooksAndSafeguards | delegateToAgents
  | superviseAgents | establishRecurringWorkflow | retireAutomation
  | identifyAbandonedAssignments | reconstructInterruptedWork | resumeAndFinishWork | prepareHandoff
  | extractKnowledgeFromConversations | preserveConventions
  | reconstructTechnicalDiagram | plotObjectsAndData | createIllustrationsAndAssets
  | prototypeInterface | buildWidget | constructInteractiveDemo | produceAnimation
  | developGameMechanicsAndEnvironments
  | analyzeMusic | prepareMusicalNotation | editRecording | evaluateSoundQuality
  | searchCorrespondence | inspectSchedule | manageCalendarEvents | setReminder | planTransportation
  | findAccommodation | interpretAdministrativeForms | createPersonalTracker
  | researchHealthQuestion
  deriving Repr, DecidableEq, Lean.ToJson, Lean.FromJson

inductive Operation where
  | explain | investigate | locate | compare | recommend | design | plan | implement | operate
  | review | repair | verify | publish | monitor | recover | consolidate | preserve | delegate
  deriving Repr, DecidableEq, Lean.ToJson, Lean.FromJson

inductive Outcome where
  | understandableAccount | supportedFindings | requestedResource | differencesByCriterion
  | justifiedChoice | proposedConstruction | executableSequence | workingArtifact | liveSystemChange
  | judgmentAgainstRequirements | correctedDefect | directEvidence | deliveryAtDestination
  | observationAndIntervention | restoredWork | integratedMaterial | durableKnowledgeAtOwner
  | assignedAndSupervisedWork
  deriving Repr, DecidableEq, Lean.ToJson

def Operation.outcome : Operation → Outcome
  | .explain => .understandableAccount
  | .investigate => .supportedFindings
  | .locate => .requestedResource
  | .compare => .differencesByCriterion
  | .recommend => .justifiedChoice
  | .design => .proposedConstruction
  | .plan => .executableSequence
  | .implement => .workingArtifact
  | .operate => .liveSystemChange
  | .review => .judgmentAgainstRequirements
  | .repair => .correctedDefect
  | .verify => .directEvidence
  | .publish => .deliveryAtDestination
  | .monitor => .observationAndIntervention
  | .recover => .restoredWork
  | .consolidate => .integratedMaterial
  | .preserve => .durableKnowledgeAtOwner
  | .delegate => .assignedAndSupervisedWork

inductive Work where
  | routine | continuation | workflow | check | feature | software | transfer
  | writing | writingReview | monograph | research | researchPlanning | fixedResearchTask
  deriving Repr, DecidableEq, Lean.ToJson

def Bucket.profile : Bucket → Family × Work
  | .lookUpCurrentFact | .explainMechanism | .verifyDisputedClaim | .findExistingSolution
  | .filterSolutionsByConstraints | .compareAlternatives | .recommendSolution
  | .estimateFeasibilityAndResources => (.questions, .routine)
  | .searchLiterature | .establishAttributionAndPriority | .digestFullSources
  | .checkClaimsAgainstPrimarySources | .locateMissingSources | .repairBibliographicMetadata
  | .organizeReferenceLibrary => (.sources, .routine)
  | .surveyStateOfTheArt | .compileAnnotatedBibliography => (.sources, .writing)
  | .defineMathematicalObjects | .explainMathematicalPhenomenon | .constructExamples
  | .testConjecturesAndCounterexamples | .classifyMathematicalObjects | .critiqueProofStrategy =>
      (.mathematicalReasoning, .routine)
  | .formulateResearchQuestion => (.mathematicalReasoning, .researchPlanning)
  | .repairOrReplaceProofStrategy | .stateAndProveResult => (.mathematicalReasoning, .research)
  | .performCalculation | .verifyCalculation | .recognizeNumericalPatterns | .deriveGrowthBounds
  | .identifyFormalizationPrerequisites => (.computationAndFormalization, .routine)
  | .implementMathematicalAlgorithm | .reproduceComputationalResults | .developNotebook =>
      (.computationAndFormalization, .software)
  | .formalizeArgument => (.computationAndFormalization, .research)
  | .outlineWork => (.writingAndPublication, .writing)
  | .synthesizeDocument | .translateTechnicalMaterial | .summarizeSources
  | .transcribeManuscriptOrScan | .convertDocumentFormat | .normalizeNotationAndTerminology
  | .repairCitationsAndReferences | .editLiveDocument => (.writingAndPublication, .transfer)
  | .proofreadProse => (.writingAndPublication, .writingReview)
  | .diagnoseCompilationAndRendering => (.writingAndPublication, .software)
  | .publishWork => (.writingAndPublication, .routine)
  | .createStudyGuide | .generateExamsAndSolutions | .prepareGradingMaterials =>
      (.teachingAndLearning, .writing)
  | .administerCoursework | .generateFlashcards | .organizeLearningMaterials =>
      (.teachingAndLearning, .routine)
  | .extractStructuredData | .queryAndFilterData | .evaluateRetrieval =>
      (.dataAndRetrieval, .routine)
  | .designSchema | .generateCataloguesAndIndexes | .exposeKnowledgeThroughApi =>
      (.dataAndRetrieval, .software)
  | .specifyFeature => (.software, .feature)
  | .designDomainApi | .designProgrammingLanguage | .writeCommandsAndScripts
  | .implementPluginOrExtension | .integrateComponents
  | .maintainTypeDeclarations | .refactorOrRedesignSoftware | .repairMigrationRegression =>
      (.software, .software)
  | .maintainRepositoryDocumentation => (.software, .writing)
  | .diagnoseMalfunction | .reproduceDefectInTest | .constructPositiveAndNegativeInputs
  | .assessTestCoverage => (.debuggingAndTesting, .software)
  | .verifyLiveIntegration | .attributeResourceUsage | .benchmarkHardwareOrSoftware
  | .controlResourceUsage => (.debuggingAndTesting, .routine)
  | .createOrForkRepository | .investigateChangeHistory | .recoverLostWork
  | .reconcileRepositoryState | .commitPublishAndSync | .reviewPullRequest
  | .maintainRepositoryHygiene => (.repositoryAndDelivery, .routine)
  | .resolveReviewFeedback => (.repositoryAndDelivery, .software)
  | .configureContinuousIntegration => (.repositoryAndDelivery, .check)
  | .inventoryOpenWork | .consolidateObligations | .fileActionableIssue | .decomposeAssignment
  | .prioritizeByPrerequisites | .assessProgress => (.projectManagement, .routine)
  | .executePlan => (.projectManagement, .continuation)
  | .planRemediation | .maintainRoadmapsAndMilestones => (.projectManagement, .software)
  | .installOrUpgradeSoftware | .manageDependenciesAndEnvironments | .cleanUpFilesAndReclaimSpace
  | .investigateProcessesAndServices | .configureDesktopAndShell | .mountAndSyncStorage
  | .operateRemoteMachine | .connectExternalDevices | .launchApplicationOrPreview =>
      (.systems, .routine)
  | .packageRuntime => (.systems, .software)
  | .configureAgentRolesAndProviders | .evaluateModelAnswer | .analyzeRecurringAgentFailures
  | .delegateToAgents | .superviseAgents | .retireAutomation => (.agentsAndAutomation, .routine)
  | .writeTaskPrompt | .turnFindingsIntoRules => (.agentsAndAutomation, .writing)
  | .diagnoseAgentHooksAndSafeguards => (.agentsAndAutomation, .check)
  | .establishRecurringWorkflow => (.agentsAndAutomation, .software)
  | .resumeAndFinishWork => (.continuity, .continuation)
  | .identifyAbandonedAssignments | .reconstructInterruptedWork
  | .prepareHandoff | .extractKnowledgeFromConversations | .preserveConventions =>
      (.continuity, .routine)
  | .reconstructTechnicalDiagram | .plotObjectsAndData | .createIllustrationsAndAssets =>
      (.visualAndInteractive, .routine)
  | .prototypeInterface | .buildWidget | .constructInteractiveDemo | .produceAnimation
  | .developGameMechanicsAndEnvironments => (.visualAndInteractive, .software)
  | .analyzeMusic | .prepareMusicalNotation | .editRecording | .evaluateSoundQuality =>
      (.musicAndAudio, .routine)
  | .searchCorrespondence | .inspectSchedule | .manageCalendarEvents | .setReminder
  | .planTransportation | .findAccommodation | .interpretAdministrativeForms
  | .createPersonalTracker | .researchHealthQuestion => (.personal, .routine)

inductive Target where
  | editWorkflow | editCheck | developMonograph | defineProposition | settleProposition
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

def Target.work : Target → Work
  | .editWorkflow => .workflow
  | .editCheck => .check
  | .developMonograph => .monograph
  | .defineProposition => .researchPlanning
  | .settleProposition => .fixedResearchTask

structure RunId where
  value : String
  deriving Repr, DecidableEq

instance : Lean.FromJson RunId where
  fromJson? j := do
    return ⟨← (← OpenMath.Contract.check OpenMath.Contract.runId j).getStr?⟩

instance : Lean.ToJson RunId where
  toJson r := .str r.value

structure Task where
  bucket : Bucket
  operation : Operation
  target : Option Target := none
  run : Option RunId := none
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

attribute [-instance] instFromJsonTask
instance Task.decoder : Lean.FromJson Task := closedRecord instFromJsonTask

def Task.work (t : Task) : Work :=
  match t.target with
  | some target => target.work
  | none =>
    let work := match t.bucket with
      | .mountAndSyncStorage | .manageDependenciesAndEnvironments | .createOrForkRepository
      | .configureDesktopAndShell | .configureAgentRolesAndProviders =>
        match t.operation with
        | .plan | .design | .implement => Work.software
        | _ => .routine
      | _ => t.bucket.profile.2
    match t.operation, work with
    | .explain, _ | .locate, _ | .compare, _ | .recommend, _ => .routine
    | .plan, .software => .feature
    | .review, .writing | .review, .transfer => .writingReview
    | .repair, .writingReview | .implement, .writingReview => .transfer
    | _, work => work

def Bucket.all : List Bucket := (List.range 142).map Bucket.ofNat

def Operation.all : List Operation := (List.range 18).map Operation.ofNat

def Target.all : List Target := (List.range 5).map Target.ofNat

theorem Bucket.listed (b : Bucket) : b ∈ Bucket.all := by
  have h : b.ctorIdx < 142 := by cases b <;> decide
  exact List.mem_map.mpr ⟨b.ctorIdx, List.mem_range.mpr h, Bucket.ofNat_ctorIdx b⟩

theorem Operation.listed (op : Operation) : op ∈ Operation.all := by
  have h : op.ctorIdx < 18 := by cases op <;> decide
  exact List.mem_map.mpr ⟨op.ctorIdx, List.mem_range.mpr h, Operation.ofNat_ctorIdx op⟩

theorem Target.listed (t : Target) : t ∈ Target.all := by
  have h : t.ctorIdx < 5 := by cases t <;> decide
  exact List.mem_map.mpr ⟨t.ctorIdx, List.mem_range.mpr h, Target.ofNat_ctorIdx t⟩

theorem catalogue_numbering :
    Bucket.all.map Bucket.ctorIdx = List.range 142 ∧
    Operation.all.map Operation.ctorIdx = List.range 18 ∧
    Target.all.map Target.ctorIdx = List.range 5 := by
  decide +kernel

theorem every_family_represented (f : Family) :
    f ∈ Bucket.all.map (fun b => b.profile.1) := by
  cases f <;> decide +kernel

inductive Route where
  | direct | «owner-sdd» | «source-transfer» | «mathematical-monograph»
  | writingDraft | writingReview | «research-plan» | «research-task»
  deriving Repr, DecidableEq, Lean.ToJson

inductive Change where
  | documentation | implementation | test | recipe | hook | formatting | relocation
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

structure Edit where
  kind : Change
  additions : Nat
  deletions : Nat
  deriving Lean.FromJson, Lean.ToJson

attribute [-instance] instFromJsonEdit
instance Edit.decoder : Lean.FromJson Edit := closedRecord instFromJsonEdit

inductive Mode where
  | preparation | spike | mvp | maintenance | development | longTail
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

inductive Rating where
  | low | moderate | high
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

inductive Specification where
  | absent | «partial» | detailed
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

inductive Currency where
  | stale | current
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

inductive Estimation.Size where
  | xs | s | m | l | xl
  deriving Repr, DecidableEq, Lean.FromJson, Lean.ToJson

def Estimation.Size.multipleUnits : Estimation.Size → Bool
  | .l | .xl => true
  | .xs | .s | .m => false

structure Estimate where
  taskTokens : Nat
  contextTokens : Nat
  deriving Repr, Lean.FromJson, Lean.ToJson

attribute [-instance] instFromJsonEstimate
instance Estimate.decoder : Lean.FromJson Estimate where
  fromJson? j := do
    let e ← (closedRecord instFromJsonEstimate).fromJson? j
    if e.taskTokens == 0 || e.contextTokens == 0 then throw "Token estimates must be positive"
    return e

structure Assignment where
  first : Task
  rest : Option (List Task) := none
  changes : Option (List Edit) := none
  boundedOwnerDirectiveNeedsNoSpec : Option Bool := none
  disproportionateWorkflowCost : Option Bool := none
  mode : Option Mode := none
  continuing : Option Bool := none
  complexity : Option Rating := none
  drift : Option Rating := none
  ambiguity : Option Rating := none
  specification : Option Specification := none
  plan : Option Currency := none
  checklist : Option Currency := none
  tasks : Option Currency := none
  size : Option Estimation.Size := none
  estimate : Option Estimate := none
  approvedStatement : Option Bool := none
  deriving Lean.FromJson, Lean.ToJson

attribute [-instance] instFromJsonAssignment
instance Assignment.decoder : Lean.FromJson Assignment := closedRecord instFromJsonAssignment

def Assignment.parts (a : Assignment) : List Task :=
  a.first :: a.rest.getD []

inductive ScopeFact where
  | multipleUnits | spansContexts | sustained | reportedRisk
  | focused | small | unchanged | bounded | disproportionate | preparation
  | spike | mvp | maintenance | continuing
  | highComplexity | lowComplexity | highDrift | highAmbiguity | lowAmbiguity
  | hasSpecification | detailedSpecification | approvedStatement
  deriving Repr, DecidableEq, Lean.ToJson

def Assignment.read (a : Assignment) : ScopeFact → Option Bool
  | .multipleUnits => some (a.size.any Estimation.Size.multipleUnits)
  | .spansContexts => some (a.estimate.any fun e => e.taskTokens > e.contextTokens)
  | .sustained => some (a.mode == some .longTail || a.continuing == some true)
  | .reportedRisk => some ([a.complexity, a.drift, a.ambiguity].contains (some .high))
  | .focused =>
    if a.estimate.isNone && a.size.isNone then none
    else some (a.size == some .xs && a.changes.isNone)
  | .small => some <| a.changes.any fun edits =>
      !edits.isEmpty && edits.foldl (fun n e => n + e.additions + e.deletions) 0 < 50
  | .unchanged => some <| a.changes.any fun edits =>
      !edits.isEmpty && edits.all fun e => e.kind == .formatting || e.kind == .relocation
  | .bounded => some (a.boundedOwnerDirectiveNeedsNoSpec.getD false)
  | .disproportionate => some (a.disproportionateWorkflowCost.getD false)
  | .preparation => some (a.mode == some .preparation)
  | .spike => a.mode.map (· == .spike)
  | .mvp => a.mode.map (· == .mvp)
  | .maintenance => a.mode.map (· == .maintenance)
  | .continuing => a.continuing
  | .highComplexity => a.complexity.map (· == .high)
  | .lowComplexity => a.complexity.map (· == .low)
  | .highDrift => a.drift.map (· == .high)
  | .highAmbiguity => a.ambiguity.map (· == .high)
  | .lowAmbiguity => a.ambiguity.map (· == .low)
  | .hasSpecification => a.specification.map (· != .absent)
  | .detailedSpecification => a.specification.map (· == .detailed)
  | .approvedStatement => a.approvedStatement

def ScopeFact.field : ScopeFact → String
  | .multipleUnits => "size"
  | .focused | .spansContexts => "estimate"
  | .sustained | .continuing => "continuing"
  | .reportedRisk | .highDrift => "drift"
  | .small | .unchanged => "changes"
  | .bounded => "boundedOwnerDirectiveNeedsNoSpec"
  | .disproportionate => "disproportionateWorkflowCost"
  | .preparation | .spike | .mvp | .maintenance => "mode"
  | .highComplexity | .lowComplexity => "complexity"
  | .highAmbiguity | .lowAmbiguity => "ambiguity"
  | .hasSpecification | .detailedSpecification => "specification"
  | .approvedStatement => "approvedStatement"

def substantialTree : DecisionTree ScopeFact Bool :=
  .ask .multipleUnits (.leaf true)
    (.ask .spansContexts (.leaf true)
      (.ask .sustained (.leaf true)
        (.ask .reportedRisk (.leaf true) (.leaf false))))

def trivialTree : DecisionTree ScopeFact Bool :=
  .ask .preparation (.leaf true)
    (.ask .unchanged (.leaf true)
      (.ask .focused (.leaf true)
        (.ask .small (.leaf true)
          (.ask .bounded (.leaf true)
            (.ask .disproportionate (.leaf true) (.leaf false))))))

def specificationTree : DecisionTree ScopeFact Bool :=
  .ask .detailedSpecification (.leaf false)
    (.ask .hasSpecification
      (.ask .maintenance (.leaf false) (.ask .mvp (.leaf false) (.leaf true)))
      (.leaf true))

def assessmentTree : DecisionTree ScopeFact Bool :=
  let bounded := DecisionTree.ask .lowComplexity
    (.ask .lowAmbiguity (.leaf false) specificationTree) specificationTree
  let product := DecisionTree.ask .highComplexity (.leaf true)
    (.ask .highAmbiguity (.leaf true) bounded)
  .ask .continuing (.leaf true)
    (.ask .highDrift (.leaf true)
      (.ask .spike (.leaf false) product))

inductive Selection where
  | route (destination : Route)
  | existing (run : RunId)
  | originalTasks
  deriving Repr, DecidableEq

def scopeTree (required : Route) : DecisionTree ScopeFact Selection :=
  substantialTree.bind fun substantial =>
    if substantial then .leaf (.route required)
    else trivialTree.bind fun trivial =>
      if trivial then .leaf (.route .direct)
      else assessmentTree.bind fun needed => .leaf (.route (if needed then required else .direct))

def Work.tree : Work → DecisionTree ScopeFact Selection
  | .routine | .workflow | .check => .leaf (.route .direct)
  | .continuation => .leaf .originalTasks
  | .feature => .leaf (.route .«owner-sdd»)
  | .monograph => .leaf (.route .«mathematical-monograph»)
  | .research => .ask .approvedStatement (.leaf (.route .«research-task»))
      (.leaf (.route .«research-plan»))
  | .researchPlanning => .leaf (.route .«research-plan»)
  | .fixedResearchTask => .leaf (.route .«research-task»)
  | .software => scopeTree .«owner-sdd»
  | .transfer => scopeTree .«source-transfer»
  | .writing => scopeTree .writingDraft
  | .writingReview => scopeTree .writingReview

def Task.tree (t : Task) : DecisionTree ScopeFact Selection :=
  match t.run with
  | some id => .leaf (.existing id)
  | none => t.work.tree

def Assignment.resolve (a : Assignment) (t : Task) : Except ScopeFact Selection :=
  t.tree.resolve a.read

def Assignment.selections (a : Assignment) : List Selection :=
  a.parts.filterMap fun t => (a.resolve t).toOption

def Selection.route? : Selection → Option Route
  | .route r => some r
  | _ => none

def Work.possibleRoutes (w : Work) : List Route :=
  (w.tree.reachable.filterMap fun p => p.result.route?).eraseDups

def Assignment.routes (a : Assignment) : List Route :=
  a.selections.filterMap Selection.route?

def Assignment.runs (a : Assignment) : List RunId :=
  (a.selections.filterMap fun
    | .existing id => some id
    | _ => none).eraseDups

def Assignment.missing (a : Assignment) : List ScopeFact :=
  (a.parts.filterMap fun t =>
    match a.resolve t with
    | .ok _ => none
    | .error q => some q).eraseDups

open OpenMath.Intake in
def Assignment.artifact (a : Assignment) : ArtifactFact → Option Bool
  | .unspecified => a.specification.map (· == .absent)
  | .changed => a.specification.map (· == .partial)
  | .planned => a.plan.map (· == .current)
  | .checked => a.checklist.map (· == .current)
  | .tasked => a.tasks.map (· == .current)

def Operation.intent : Operation → OpenMath.Intake.Intent
  | .plan => .plan
  | .design => .design
  | .repair => .repair
  | .implement | .operate | .consolidate | .recover => .implement
  | _ => .diagnose

open OpenMath.Intake in
def softwareTree : DecisionTree Intent Intent :=
  .ask .implement (.leaf .implement)
    (.ask .plan (.leaf .plan)
      (.ask .repair (.leaf .repair)
        (.ask .design (.leaf .design) (.leaf .diagnose))))

theorem software_paths_reachable : softwareTree.unreachable = [] := by decide +kernel

def Assignment.software (a : Assignment) : Option OpenMath.Intake.Intent :=
  let intents := a.parts.filterMap fun t =>
    if (a.resolve t).toOption == some (.route .«owner-sdd») then some t.operation.intent else none
  if intents.isEmpty then none else some (softwareTree.eval intents.contains)

def Assignment.stage (a : Assignment) : Except OpenMath.Intake.ArtifactFact (Option OpenMath.Intake.Route) :=
  match a.software with
  | none => .ok none
  | some intent => (intent.tree.resolve a.artifact).map some

theorem Assignment.native_stage (a : Assignment) (f : OpenMath.Intake.Facts)
    (same : a.software = some f.intent)
    (agrees : ∀ q b, a.artifact q = some b → f.artifact q = b)
    {s : OpenMath.Intake.Route} (ok : a.stage = .ok (some s)) :
    OpenMath.Intake.route f = s := by
  cases h : f.intent.tree.resolve a.artifact with
  | error q => simp [stage, same, h, Except.map] at ok
  | ok r =>
    have selected := DecisionTree.resolve_sound _ _ _ agrees r h
    have eq : r = s := by simpa [stage, same, h, Except.map] using ok
    exact selected.trans eq

def Assignment.pendingStage (a : Assignment) : Option String :=
  match a.stage with
  | .ok _ => none
  | .error .unspecified | .error .changed => some "specification"
  | .error .planned => some "plan"
  | .error .checked => some "checklist"
  | .error .tasked => some "tasks"

def Assignment.observations (a : Assignment) : List String :=
  match a.missing with
  | [] => if a.routes.isEmpty && a.runs.isEmpty then ["rest"] else a.pendingStage.toList
  | qs => (qs.map ScopeFact.field).eraseDups

def Assignment.documentsOnly (a : Assignment) : Bool :=
  a.changes.any fun edits => !edits.isEmpty && edits.all (·.kind == .documentation)

theorem all_task_paths_reachable (t : Task) : t.tree.unreachable = [] := by
  unfold Task.tree
  cases t.run with
  | some => rfl
  | none => cases t.work <;> decide +kernel

theorem scope_decision (r : Route) (read : ScopeFact → Bool) :
    (scopeTree r).eval read =
      .route (if !substantialTree.eval read && (trivialTree.eval read || !assessmentTree.eval read)
        then .direct else r) := by
  cases hs : substantialTree.eval read <;> cases ht : trivialTree.eval read <;>
    cases ha : assessmentTree.eval read <;> simp [scopeTree, hs, ht, ha]

theorem substantial_work (r : Route) (read : ScopeFact → Bool)
    (h : read .multipleUnits ∨ read .spansContexts ∨ read .sustained ∨ read .reportedRisk) :
    (scopeTree r).eval read = .route r := by
  simp only [scope_decision, substantialTree, DecisionTree.eval_ask, DecisionTree.eval_leaf]
  grind

theorem Assignment.large_scope (a : Assignment) (r : Route)
    (large : a.size = some .l ∨ a.size = some .xl ∨
      ∃ e, a.estimate = some e ∧ e.taskTokens > e.contextTokens) :
    (scopeTree r).resolve a.read = .ok (.route r) := by
  cases measured : a.size.any Estimation.Size.multipleUnits with
  | true => simp [scopeTree, substantialTree, DecisionTree.bind, DecisionTree.resolve, read, measured]
  | false =>
    rcases large with h | h | ⟨e, h, over⟩
    · simp [h, Estimation.Size.multipleUnits] at measured
    · simp [h, Estimation.Size.multipleUnits] at measured
    · simp [scopeTree, substantialTree, DecisionTree.bind, DecisionTree.resolve, read, measured, h, over]

theorem direct_iff (w : Work) (read : ScopeFact → Bool) :
    w.tree.eval read = .route .direct ↔
      w ∈ [Work.routine, .workflow, .check] ∨
        (w ∈ [Work.software, .transfer, .writing, .writingReview] ∧ substantialTree.eval read = false ∧
          (trivialTree.eval read = true ∨ assessmentTree.eval read = false)) := by
  cases w <;> simp [Work.tree, scope_decision]
  all_goals grind

theorem assessment_direct_iff (read : ScopeFact → Bool) :
    assessmentTree.eval read = false ↔
      (read .continuing = false ∧ read .highDrift = false ∧ (read .spike = true ∨
         (read .highComplexity = false ∧ read .highAmbiguity = false ∧
           ((read .lowComplexity = true ∧ read .lowAmbiguity = true) ∨
             read .detailedSpecification = true ∨
             (read .hasSpecification = true ∧
               (read .maintenance = true ∨ read .mvp = true)))))) := by
  simp only [assessmentTree, specificationTree, DecisionTree.eval_ask, DecisionTree.eval_leaf]
  grind

theorem fixed_task_never_replans (b : Bucket) (op : Operation) (seen : ScopeFact → Option Bool) :
    (Task.mk b op (some .settleProposition) none).tree.resolve seen =
      .ok (.route .«research-task») := rfl

theorem prose_selection (read : ScopeFact → Bool) (nontrivial : trivialTree.eval read = false)
    (required : assessmentTree.eval read = true) :
    (Task.mk .translateTechnicalMaterial .implement none none).tree.eval read =
      .route .«source-transfer» ∧
    (Task.mk .synthesizeDocument .consolidate none none).tree.eval read =
      .route .«source-transfer» ∧
    (Task.mk .proofreadProse .repair none none).tree.eval read = .route .«source-transfer» ∧
    (Task.mk .proofreadProse .review none none).tree.eval read = .route .writingReview ∧
    (Task.mk .outlineWork .design none none).tree.eval read = .route .writingDraft ∧
    (Task.mk .synthesizeDocument .implement (some .developMonograph) none).tree.eval read =
      .route .«mathematical-monograph» := by
  simp [Task.tree, Task.work, Bucket.profile, Target.work, Work.tree, scope_decision,
    nontrivial, required]

theorem cleanup_direct (op : Operation) (seen : ScopeFact → Option Bool) :
    (Task.mk .cleanUpFilesAndReclaimSpace op none none).tree.resolve seen =
      .ok (.route .direct) := by
  cases op <;> rfl

theorem mandatory_work (seen : ScopeFact → Option Bool) :
    Work.feature.tree.resolve seen = .ok (.route .«owner-sdd») ∧
    Work.monograph.tree.resolve seen = .ok (.route .«mathematical-monograph») ∧
    Work.researchPlanning.tree.resolve seen = .ok (.route .«research-plan») ∧
    Work.fixedResearchTask.tree.resolve seen = .ok (.route .«research-task») := by
  exact ⟨rfl, rfl, rfl, rfl⟩

theorem Assignment.missing_iff (a : Assignment) (q : ScopeFact) :
    q ∈ a.missing ↔ ∃ t ∈ a.parts, a.resolve t = .error q := by
  rw [missing, List.mem_eraseDups, List.mem_filterMap]
  apply exists_congr
  intro t
  cases a.resolve t <;> simp

theorem Assignment.asks_unknown (a : Assignment) {q : ScopeFact} (h : q ∈ a.missing) :
    a.read q = none := by
  obtain ⟨t, _, e⟩ := (a.missing_iff q).mp h
  exact DecisionTree.asks_unknown _ _ _ e

theorem Assignment.resolved (a : Assignment) (ready : a.missing = []) {t : Task}
    (member : t ∈ a.parts) : ∃ r, a.resolve t = .ok r := by
  cases h : a.resolve t with
  | ok r => exact ⟨_, rfl⟩
  | error q =>
    have mem := (a.missing_iff q).mpr ⟨t, member, h⟩
    simp [ready] at mem

theorem Assignment.retains_all (a : Assignment) (ready : a.missing = [])
    (read : ScopeFact → Bool) (agrees : ∀ q b, a.read q = some b → read q = b) :
    a.selections = a.parts.map fun t => t.tree.eval read := by
  have all := fun (t : Task) (h : t ∈ a.parts) => a.resolved ready h
  unfold selections
  generalize a.parts = tasks at all ⊢
  induction tasks with
  | nil => rfl
  | cons t ts ih =>
    obtain ⟨r, ok⟩ := all t (by simp)
    have selected := DecisionTree.resolve_sound t.tree a.read read agrees r ok
    rw [List.filterMap_cons, ih (fun u h => all u (by simp [h]))]
    simp [ok, selected, Except.toOption]

theorem Assignment.observations_iff (a : Assignment) :
    a.observations = [] ↔ a.missing = [] ∧ (a.routes ≠ [] ∨ a.runs ≠ []) ∧ a.pendingStage = none := by
  cases h : a.missing with
  | nil =>
    simp [observations, h, List.isEmpty_iff]
    by_cases routes : a.routes = [] <;> by_cases runs : a.runs = [] <;>
      simp [routes, runs]
  | cons q qs =>
    have mem : q.field ∈ a.observations := by
      simp [observations, h]
    exact iff_of_false (by intro empty; simp [empty] at mem) (by simp)

theorem Assignment.selection_mem (a : Assignment) {t : Task} (member : t ∈ a.parts)
    {s : Selection} (chosen : a.resolve t = .ok s) : s ∈ a.selections :=
  List.mem_filterMap.mpr ⟨t, member, by simp [chosen, Except.toOption]⟩

theorem Assignment.existing_run (a : Assignment) (t : Task) (member : t ∈ a.parts) (id : RunId)
    (recorded : t.run = some id) : id ∈ a.runs := by
  have chosen : a.resolve t = .ok (.existing id) := by
    simp [resolve, Task.tree, recorded, DecisionTree.resolve]
  exact List.mem_eraseDups.mpr (List.mem_filterMap.mpr ⟨_, a.selection_mem member chosen, rfl⟩)

theorem Work.possible_iff (w : Work) (r : Route) :
    r ∈ w.possibleRoutes ↔ ∃ read, w.tree.eval read = .route r := by
  rw [possibleRoutes, List.mem_eraseDups, List.mem_filterMap]
  constructor
  · rintro ⟨p, mem, hit⟩
    obtain ⟨read, rfl⟩ := (DecisionTree.reachable_iff _ _).mp mem
    refine ⟨read, ?_⟩
    unfold DecisionTree.eval
    cases h : (w.tree.run read).result <;> simp_all [Selection.route?]
  · rintro ⟨read, he⟩
    exact ⟨_, (DecisionTree.reachable_iff _ _).mpr ⟨read, rfl⟩,
      by rw [← DecisionTree.eval, he]; rfl⟩

#guard
  let cleanup : Task := { bucket := .cleanUpFilesAndReclaimSpace, operation := .operate }
  let feature : Task := { bucket := .specifyFeature, operation := .design }
  let routes := fun key =>
    let input := Lean.Json.mkObj [("first", Lean.toJson cleanup), (key, Lean.toJson [feature])]
    (Lean.fromJson? (α := Assignment) input).toOption.map Assignment.routes
  routes "rest" == some [.direct, .«owner-sdd»] && (routes "rests").isNone

#guard
  let build : Task := { bucket := .mountAndSyncStorage, operation := .implement }
  let work : Assignment := { first := build, size := some .xs }
  let edit := fun n tokens => { work with
    changes := some [⟨.implementation, n, 0⟩]
    estimate := some ⟨tokens, 32000⟩ }
  work.routes == [.direct] && (edit 49 32000).routes == [.direct] &&
    (edit 50 32000).observations == ["continuing"] &&
    (edit 1 32001).observations == ["specification"] &&
    { work with size := some .xl, first := { build with operation := .operate } }.routes == [.direct]

#guard
  let plugin : Task := { bucket := .implementPluginOrExtension, operation := .implement }
  let repair : Task := { bucket := .repairMigrationRegression, operation := .repair }
  let work : Assignment := { first := repair, size := some .l }
  let mixed := { work with rest := some [plugin] }
  work.stage.toOption.join == some .bug && mixed.observations == ["specification"] &&
    { mixed with specification := some .partial }.stage.toOption.join == some .revise &&
    { mixed with first := plugin, rest := some [repair] }.observations == mixed.observations

end Policy
