import TaskRouting
import Std.Data.TreeMap.Raw.Lemmas
import Std.Data.TreeMap.Raw.WF

namespace Policy.Estimation

open Lean

inductive Band where
  | trivial | small | moderate | high | critical
  deriving DecidableEq, ToJson

def band (s : Fin 101) : Band :=
  if s.val ≤ 20 then .trivial else if s.val ≤ 40 then .small
  else if s.val ≤ 60 then .moderate else if s.val ≤ 80 then .high else .critical

def exampleRoute (s : Fin 101) : String × String :=
  if s.val ≤ 20 then ("gpt-5.4-mini", "medium")
  else if s.val ≤ 45 then ("gpt-5.4", "medium")
  else if s.val ≤ 65 then ("gpt-5.4", "high")
  else if s.val ≤ 80 then ("gpt-5.5", "medium")
  else if s.val ≤ 90 then ("gpt-5.5", "high")
  else ("gpt-5.5", "xhigh")

namespace Legacy
-- Historical work proxies. These observations have no verified task endpoint.
def projected (s : Fin 101) (low middle high : Nat) : Nat :=
  if s.val ≤ 50 then low + ((middle - low) * (s.val - 20) + 15) / 30
  else middle + ((high - middle) * (s.val - 50) + 10) / 20

def outputTokens (s : Fin 101) : Nat := projected s 797 3214 6343

def elapsedSeconds (s : Fin 101) : Nat := projected s 38 168 358

theorem costs_mono {a b : Fin 101} (h : a ≤ b) :
    outputTokens a ≤ outputTokens b ∧ elapsedSeconds a ≤ elapsedSeconds b := by
  change a.val ≤ b.val at h
  unfold outputTokens elapsedSeconds projected
  split <;> split <;> omega

theorem proxy_ceiling (s : Fin 101) : elapsedSeconds s ≤ 643 := by
  have h : s ≤ (100 : Fin 101) := by omega
  exact (costs_mono h).2

/-- Even the largest score cannot cover the recorded duration once it
exceeds the proxy ceiling. The actual endpoint may still be unknown. -/
def minimumMissMs (spent : Nat) : Nat := spent - elapsedSeconds 100 * 1000

theorem minimum_miss (s : Fin 101) {spent actual : Nat} (h : spent ≤ actual) :
    minimumMissMs spent ≤ actual - elapsedSeconds s * 1000 := by
  have hm := (costs_mono (a := s) (b := 100) (by omega)).2
  exact Nat.le_trans (Nat.sub_le_sub_right h _) (Nat.sub_le_sub_left (Nat.mul_le_mul_right _ hm) _)

theorem minimum_miss_attained (spent : Nat) :
    ∃ s : Fin 101, minimumMissMs spent = spent - elapsedSeconds s * 1000 :=
  ⟨100, rfl⟩

end Legacy

-- Offline sample medians by reconstructed band, rounded to whole units.
-- The Lean calibration command checks these against the receipt ledger.
-- A bound on the sample median is not a bound on the next task.
private def reviewedSample (b : Band) : Json :=
  let stats (tasks : Nat) (seconds tokens lower : Option Nat) :=
    Json.mkObj [("tasks", toJson tasks), ("scoreSource", toJson "retrospective"),
      ("medianElapsedSeconds", toJson seconds), ("medianOutputTokens", toJson tokens),
      ("censoredMedianLowerSeconds", toJson lower)]
  match b with
  | .trivial => stats 2 (some 15) none none
  | .small => stats 3 (some 168) (some 3214) none
  | .moderate => stats 2 (some 60) (some 1480) none
  | .high => stats 1 none none (some 2986)
  | .critical => stats 0 none none none

-- Parameters are learned offline. No evidence files are read during prediction.
structure WorkflowModel where
  elapsedMs : Option Nat
  visibleOutput : Option Nat
  generated : Option Nat
  tasks : Nat
  landed : Nat
  lower : Option Nat
  upper : Option Nat

-- BEGIN fitted workflow parameters
def workflowModel : Band → WorkflowModel
  | .moderate => ⟨some 4045770, some 34299, none, 2, 2, some 4045, some 4046⟩
  | .high => ⟨some 12150563, some 82288, none, 4, 2, some 10939, none⟩
  | _ => ⟨none, none, none, 0, 0, none, none⟩
-- END fitted workflow parameters

/-- Compare only identified predictions. Missing estimates have no numeric rank. -/
def knownLE : Option Nat → Option Nat → Prop
  | some x, some y => x ≤ y
  | _, _ => True

theorem fitted_costs_mono {a b : Fin 101} (h : a ≤ b) :
    let x := workflowModel (band a)
    let y := workflowModel (band b)
    knownLE x.elapsedMs y.elapsedMs ∧ knownLE x.visibleOutput y.visibleOutput := by
  change a.val ≤ b.val at h
  simp only [band]
  repeat' split
  all_goals first | omega | simp [workflowModel, knownLE]

def WorkflowModel.summary (m : WorkflowModel) : Json :=
  Json.mkObj [("tasks", toJson m.tasks), ("landedTasks", toJson m.landed),
    ("medianLowerSeconds", toJson m.lower), ("medianUpperSeconds", toJson m.upper),
    ("scoreSource", toJson "retrospective"), ("metric", toJson "specKitStartToPush")]

/-- Cumulative model usage and the corresponding observed wall time.
The ratio includes tool waits. It does not measure decoder throughput. -/
structure OutputRate where
  model : String
  tokens : Nat
  ms : Nat
  sessions : Nat
  turns : Nat
  longestMs : Nat
  uncached : Nat
  cached : Nat

-- BEGIN fitted model rates
def modelRates : List OutputRate := [
  ⟨"gpt-5.3-codex-spark", 14080, 648351, 1, 4, 358504, 127075, 2416640⟩,
  ⟨"gpt-5.5", 15387, 1558417, 1, 2, 1459314, 250674, 8319872⟩,
  ⟨"gpt-5.6-sol", 9719, 287231, 1, 2, 233901, 125847, 2204032⟩,
  ⟨"gpt-6-astra", 60015, 3764074, 2, 8, 1969807, 589187, 20573952⟩,
  ⟨"gpt-6-sol", 18750, 571694, 4, 8, 158126, 241169, 4432811⟩,
  ⟨"gpt-6.1-sol", 3214, 168101, 1, 2, 107706, 80742, 1556480⟩,
  ⟨"gpt-6.3-astra", 2465086, 108032256, 53, 218, 6038626, 11932370, 1265916895⟩]
-- END fitted model rates

def OutputRate.project (r : OutputRate) (elapsedMs : Nat) : Nat :=
  (r.tokens * elapsedMs + r.ms / 2) / r.ms

theorem OutputRate.project_mono (r : OutputRate) {a b : Nat} (h : a ≤ b) :
    r.project a ≤ r.project b :=
  Nat.div_le_div_right (Nat.add_le_add_right (Nat.mul_le_mul_left _ h) _)

theorem OutputRate.project_self (r : OutputRate) (h : 0 < r.ms) :
    r.project r.ms = r.tokens := by
  unfold project
  rw [Nat.add_comm, Nat.add_mul_div_right _ _ h, Nat.div_eq_of_lt (by omega), Nat.zero_add]

structure UsageProjection where
  output : Nat
  input : Nat
  cached : Nat

def UsageProjection.total (u : UsageProjection) : Nat := u.input + u.output

def UsageProjection.uncached (u : UsageProjection) : Nat := u.input - u.cached

theorem UsageProjection.accounting (u : UsageProjection) :
    u.total = u.input + u.output := rfl

def OutputRate.input (r : OutputRate) := r.uncached + r.cached

def OutputRate.total (r : OutputRate) := r.input + r.tokens

def OutputRate.usage (r : OutputRate) (ms : Nat) : UsageProjection :=
  ⟨r.project ms, {r with tokens := r.input}.project ms,
    {r with tokens := r.cached}.project ms⟩

theorem OutputRate.usage_self (r : OutputRate) (h : 0 < r.ms) :
    (r.usage r.ms).total = r.total := by
  have hi : {r with tokens := r.input}.project r.ms = r.input :=
    project_self {r with tokens := r.input} h
  simp only [usage, UsageProjection.total, hi, project_self r h, total]

/-- A change in cache hit rate alone cannot change the raw token forecast. -/
theorem OutputRate.cache_invariant (r : OutputRate) (ms hits misses : Nat)
    (h : misses + hits = r.input) :
    ({r with cached := hits, uncached := misses}.usage ms).total = (r.usage ms).total := by
  simp only [usage, UsageProjection.total, project, input] at *
  rw [h]

def OutputRate.perSecond (r : OutputRate) (n : Nat) : Json :=
  .num ⟨(n * 1000000 + r.ms / 2) / r.ms, 3⟩

def OutputRate.estimate (r : OutputRate) (ms : Option Nat) : Json :=
  let u := ms.map r.usage
  Json.mkObj [
    ("model", toJson r.model),
    ("tokensPerSecond", r.perSecond r.total),
    ("inputTokensPerSecond", r.perSecond r.input),
    ("totalTokensPerSecond", r.perSecond r.total),
    ("outputTokensPerSecond", r.perSecond r.tokens),
    ("projectedTotalTokens", toJson (u.map UsageProjection.total)),
    ("projectedInputTokens", toJson (u.map UsageProjection.input)),
    ("projectedOutputTokens", toJson (u.map UsageProjection.output)),
    ("projectedUncachedInputTokens", toJson (u.map UsageProjection.uncached)),
    ("projectedCacheReadTokens", toJson (u.map UsageProjection.cached)),
    ("sessions", toJson r.sessions), ("turns", toJson r.turns),
    ("longestTurnMs", toJson r.longestMs),
    ("extrapolated", toJson (ms.map fun n => decide (r.longestMs < n)))]

/-- Pool by measured duration when only the score is known. -/
def rateForForecast : Option String → Option OutputRate
  | some name => modelRates.find? (·.model == name)
  | none => modelRates.foldl (fun a b => some (match a with
      | none => b
      | some r => ⟨"pooled", r.tokens + b.tokens, r.ms + b.ms, r.sessions + b.sessions,
          r.turns + b.turns, max r.longestMs b.longestMs, r.uncached + b.uncached,
          r.cached + b.cached⟩)) none

structure UsageRequest where
  model : String
  seconds : Nat
  deriving FromJson, ToJson

def usageAtDuration (j : Json) : Except String Json := do
  let req ← (closedRecord instFromJsonUsageRequest).fromJson? j
  let some r := modelRates.find? (·.model == req.model)
    | throw "No measured rate for this model"
  return (r.estimate (some (req.seconds * 1000))).setObjVal! "seconds" (toJson req.seconds)

private def provisionalEstimate (fields : List (String × Json)) : Json :=
  (Json.mkObj fields).setObjVal! "usableAsBudget" (.bool false)

private theorem provisional_not_budget (fields : List (String × Json)) :
    (provisionalEstimate fields).getObjVal? "usableAsBudget" = .ok (.bool false) := by
  simp only [provisionalEstimate, Json.mkObj, Json.setObjVal!, Json.getObjVal?,
    Std.TreeMap.Raw.get?_eq_getElem?, Std.TreeMap.Raw.getElem?_insert_self Std.TreeMap.Raw.WF.ofList]
  rfl

/-- Minimum allowances for simultaneous limits on duration and both token
directions. Different runs can set the two maxima. -/
structure Allowance where
  score : Nat
  tasks : Nat
  ms : Nat
  input : Nat
  output : Nat
  largestTotal : Nat

def Allowance.total (a : Allowance) : Nat := a.input + a.output

/-- Least nondecreasing majorant of the recorded expenditure, per resource. -/
def cover (cost : Allowance → Nat) (s : Nat) : List Allowance → Nat
  | [] => 0
  | a :: rest => max (if a.score ≤ s then cost a else 0) (cover cost s rest)

theorem cover_le_iff (cost : Allowance → Nat) (s limit : Nat) (xs : List Allowance) :
    cover cost s xs ≤ limit ↔ ∀ a ∈ xs, a.score ≤ s → cost a ≤ limit := by
  induction xs with
  | nil => simp [cover]
  | cons a rest ih =>
    by_cases h : a.score ≤ s <;> simp [cover, h, Nat.max_le, ih]

theorem cover_mono (cost : Allowance → Nat) (xs : List Allowance) {s t : Nat} (h : s ≤ t) :
    cover cost s xs ≤ cover cost t xs := by
  apply (cover_le_iff ..).mpr
  intro a ha hs
  exact (cover_le_iff ..).mp (Nat.le_refl (cover cost t xs)) a ha (Nat.le_trans hs h)

def allowanceAt (xs : List Allowance) (s : Nat) : Allowance :=
  ⟨s, cover Allowance.tasks s xs, cover Allowance.ms s xs, cover Allowance.input s xs,
    cover Allowance.output s xs, cover Allowance.largestTotal s xs⟩

theorem allowance_total_mono (xs : List Allowance) {s t : Nat} (h : s ≤ t) :
    (allowanceAt xs s).total ≤ (allowanceAt xs t).total :=
  Nat.add_le_add (cover_mono _ _ h) (cover_mono _ _ h)

-- BEGIN fitted critical allowances
def criticalAllowances : List Allowance := [
  ⟨92, 1, 21167340, 424113610, 914007, 425027617⟩,
  ⟨94, 2, 21167340, 424113610, 914007, 425027617⟩,
  ⟨96, 4, 114397234, 1103239512, 4013341, 1107252853⟩,
  ⟨98, 5, 114397234, 1103239512, 4013341, 1107252853⟩,
  ⟨100, 7, 165508657, 1103239512, 5040582, 1107252853⟩,
]
-- END fitted critical allowances

def Allowance.summary (a : Allowance) : Json :=
  Json.mkObj [("tasks", toJson a.tasks), ("elapsedMs", toJson a.ms),
    ("elapsedSeconds", toJson ((a.ms + 999) / 1000)), ("inputTokens", toJson a.input),
    ("outputTokens", toJson a.output), ("totalTokens", toJson a.total),
    ("largestObservedTotalTokens", toJson a.largestTotal),
    ("scoreSource", toJson "reconstructedScope"), ("completionCostsKnown", toJson false),
    ("metric", toJson "leadTurnDurationAndLinkedRawUsage"),
    ("method", toJson "minimumMonotoneObservedCoverage")]

def workflowEstimate (s : Fin 101) (model : Option String := none) : Json :=
  let m := workflowModel (band s)
  let rates := modelRates.filter fun r => model.isNone || model == some r.model
  let projection := do
    let r ← rateForForecast model
    return r.usage (← m.elapsedMs)
  let generated := m.generated.orElse (fun _ => projection.map UsageProjection.output)
  let input := projection.map UsageProjection.input
  let total := do return (← input) + (← generated)
  let basis := if m.generated.isSome then "workflowCounters"
    else if projection.isSome then "modelRateTimesWallTime" else "unidentified"
  let seconds := m.elapsedMs.map fun ms => (ms + 500) / 1000
  let status := if seconds.isSome then "provisional" else "unidentified"
  let allowance := allowanceAt criticalAllowances s.val
  provisionalEstimate [
    ("observedBudget", if allowance.tasks == 0 then Json.null else allowance.summary),
    ("totalTokens", toJson total), ("inputTokens", toJson input),
    ("elapsedSeconds", toJson seconds), ("outputTokens", toJson generated),
    ("outputTokensBasis", toJson basis), ("model", toJson model),
    ("rateBasis", toJson (if model.isSome then "modelRawTokensPerWallSecond"
      else "pooledRawTokensPerWallSecond")),
    ("modelEstimates", toJson (rates.map (·.estimate m.elapsedMs))),
    ("visibleOutputTokens", toJson m.visibleOutput),
    ("visibleOutputBasis", toJson "filteredRunTaggedText"),
    ("status", toJson status), ("target", toJson "specKitStartToPush"),
    ("reviewedWorkflows", m.summary), ("reviewedSample", reviewedSample (band s)),
    ("completion", Json.mkObj [("status", toJson status),
      ("totalTokens", toJson total), ("inputTokens", toJson input),
      ("outputTokens", toJson generated), ("elapsedSeconds", toJson seconds)]),
    ("basis", toJson "docs/task-complexity.md#score-to-cost"),
    ("method", toJson "censoredAbsoluteLossByBand")]

def scored (s : Fin 101) (fields : List (String × Json) := [])
    (selected : Option String := none) : Json :=
  let (model, effort) := exampleRoute s
  Json.mkObj <| fields ++ [("points", toJson s.val), ("band", toJson (band s)),
    ("exampleRoute", Json.mkObj [("model", toJson model), ("effort", toJson effort)]),
    ("estimate", workflowEstimate s selected)]

structure ScoreInput where
  points : Nat
  rationale : Option String := none
  model : Option String := none
  deriving FromJson, ToJson

def score (j : Json) : Except String Json := do
  let (n, model) ← match j with
    | .num _ => do pure (← j.getNat?, none)
    | _ => do
      let x ← (closedRecord instFromJsonScoreInput).fromJson? j
      if (x.rationale.getD "").trimAscii.isEmpty && x.model.isNone then throw "Explain the score"
      pure (x.points, x.model)
  if h : n < 101 then
    return scored ⟨n, h⟩ [("score", j)] model
  else throw "Score must be in 0 through 100"

inductive Scope where
  | focusedEdit | fileOrSmallModuleWithTests | severalFilesInSubsystem
  | selfContainedModule | multipleSubsystems | interfaceFamily | exceedsOneUnit
  | singleCheck | boundedProcedure | coordinatedProcedure | multipleOwners
  deriving FromJson, ToJson

def Scope.size : Scope → Size
  | .focusedEdit | .singleCheck => .xs
  | .fileOrSmallModuleWithTests | .boundedProcedure => .s
  | .severalFilesInSubsystem | .selfContainedModule | .coordinatedProcedure => .m
  | .multipleSubsystems | .interfaceFamily | .multipleOwners => .l
  | .exceedsOneUnit => .xl

def Size.dispatch : Size → String
  | .xs | .s => "batchIfIndependent"
  | .m => "singleUnit"
  | .l => "preferSplit"
  | .xl => "splitBeforeDispatch"

inductive Exposure where
  | checkableReuseFailsFast | judgmentWithPartialChecks | silentFailureWithDownstreamImpact
  deriving FromJson, ToJson

def Exposure.drift : Exposure → Rating
  | .checkableReuseFailsFast => .low
  | .judgmentWithPartialChecks => .moderate
  | .silentFailureWithDownstreamImpact => .high

def worst (x y : Rating) : Rating :=
  match x, y with
  | .high, _ | _, .high => .high
  | .moderate, _ | _, .moderate => .moderate
  | _, _ => .low

theorem high_iff (xs : List Rating) (r : Rating) :
    xs.foldl worst r = .high ↔ r = .high ∨ Rating.high ∈ xs := by
  induction xs generalizing r with
  | nil => simp
  | cons x xs ih =>
    rw [List.foldl_cons, ih, List.mem_cons]
    cases x <;> cases r <;> simp [worst]

def review : Rating → Json
  | .low => toJson ["standardAgent", "automatedChecks"]
  | .moderate => toJson ["capableAgent", "reviewWeakSurface"]
  | .high => toJson ["highestCapability", "semanticReview", "auditExistingConstructions",
      "serializeSharedDefinitions"]

inductive Profile where
  | boundedEasyCheck | localCheapMistakes | multiStepCoordination
  | crossModuleAmbiguousCostlyCheck | criticalBroadOrExpensiveFailure
  deriving FromJson, ToJson

def Profile.band : Profile → Band
  | .boundedEasyCheck => .trivial
  | .localCheapMistakes => .small
  | .multiStepCoordination => .moderate
  | .crossModuleAmbiguousCostlyCheck => .high
  | .criticalBroadOrExpensiveFailure => .critical

structure Factors where
  coupling : Rating
  difficulty : Rating
  ambiguity : Rating
  drift : Rating
  verificationBurden : Rating
  deriving FromJson, ToJson

attribute [-instance] instFromJsonFactors
instance : FromJson Factors := closedRecord instFromJsonFactors

def level : Rating → Nat
  | .low => 0
  | .moderate => 1
  | .high => 2

def Factors.total (f : Factors) : Nat :=
  level f.coupling + level f.difficulty + level f.ambiguity + level f.drift +
    level f.verificationBurden

theorem total_le_ten (f : Factors) : f.total ≤ 10 := by
  have limit (r : Rating) : level r ≤ 2 := by cases r <;> decide
  unfold Factors.total
  have := limit f.coupling
  have := limit f.difficulty
  have := limit f.ambiguity
  have := limit f.drift
  have := limit f.verificationBurden
  omega

def Band.lower : Band → Nat
  | .trivial => 0
  | .small => 21
  | .moderate => 41
  | .high => 61
  | .critical => 81

def Band.width (b : Band) : Nat := if b == .trivial then 20 else 19

def interpolate (b : Band) (t : Nat) : Nat :=
  b.lower + (b.width * t + 5) / 10

theorem interpolate_mono (b : Band) {x y : Nat} (h : x ≤ y) :
    interpolate b x ≤ interpolate b y := by
  cases b <;> simp [interpolate, Band.width] <;> omega

def points (b : Band) (f : Factors) : Fin 101 :=
  ⟨interpolate b f.total, by
    have := total_le_ten f
    cases b <;> simp [interpolate, Band.width, Band.lower] <;> omega⟩

theorem points_band (b : Band) (f : Factors) : band (points b f) = b := by
  have := total_le_ten f
  cases b <;> simp [band, points, interpolate, Band.width, Band.lower] <;>
    repeat' first | rfl | omega | split

theorem points_mono (b : Band) (x y : Factors) (h : x.total ≤ y.total) :
    (points b x).val ≤ (points b y).val := interpolate_mono b h

structure Features where
  profile : Profile
  factors : Factors
  model : Option String := none
  deriving FromJson, ToJson

def predict (b : Band) (f : Factors) (fields : List (String × Json) := [])
    (model : Option String := none) : Json :=
  scored (points b f) (("factorTotal", toJson f.total) :: fields) model

inductive Discovery where
  | none | extraStep | interaction | expensiveFailure
  deriving DecidableEq, FromJson, ToJson

inductive Measure where
  | inputTokens | outputTokens | totalTokens
  | generatedTokens | uncachedTokens | elapsedSeconds | feedbackSeconds
  deriving DecidableEq, FromJson, ToJson

structure Comparison where
  measure : Measure
  reference : String
  upper : Nat
  samples : List Nat
  deriving FromJson, ToJson

attribute [-instance] instFromJsonComparison
instance : FromJson Comparison where
  fromJson? j := do
    let c ← (closedRecord instFromJsonComparison).fromJson? j
    if c.reference.trimAscii.isEmpty || c.upper == 0 || c.samples.isEmpty then
      throw "Name the comparison and supply a positive upper bound and observed samples"
    return c

def Comparison.actual (c : Comparison) : Nat := c.samples.sum

def Comparison.burden (c : Comparison) : Rating :=
  if c.actual ≥ 2 * c.upper then .high else if c.actual > c.upper then .moderate else .low

def Comparison.result (c : Comparison) : Json :=
  Json.mkObj [("measure", toJson c.measure), ("count", toJson c.samples.length),
    ("actual", toJson c.actual), ("largest", toJson c.samples.max?),
    ("burden", toJson c.burden)]

theorem Comparison.repeated (c : Comparison) (count duration : Nat)
    (equal : c.samples = List.replicate count duration) : c.actual = count * duration := by
  simp [Comparison.actual, equal]

theorem Comparison.overrun (c : Comparison) (positive : 0 < c.upper) :
    c.burden ≠ .low ↔ c.upper < c.actual := by
  unfold Comparison.burden
  split <;> simp_all <;> omega

structure Observed where
  source : String
  finding : String
  discovery : Discovery := .none
  redirects : Nat := 0
  failedValidations : Nat := 0
  loop : Bool := false
  comparisons : List Comparison := []
  deriving FromJson, ToJson

attribute [-instance] instFromJsonObserved
instance : FromJson Observed where
  fromJson? j := do
    let defaults : Observed := { source := "", finding := "" }
    let o ← (closedRecord instFromJsonObserved).fromJson? ((toJson defaults).mergeObj j)
    if o.source.trimAscii.isEmpty || o.finding.trimAscii.isEmpty then
      throw "Identify the evidence and explain what happened on this task"
    let units := o.comparisons.map (·.measure)
    if units.eraseDups.length != units.length then throw "Use one comparison per measure"
    return o

def repetitions : Nat → Rating
  | 0 => .low
  | 1 => .moderate
  | _ => .high

def Observed.effort (o : Observed) : Rating :=
  (o.comparisons.filter (·.measure != .feedbackSeconds)).map Comparison.burden |>.foldl worst .low

def Observed.feedback (o : Observed) : Rating :=
  (o.comparisons.find? (·.measure == .feedbackSeconds)).map Comparison.burden |>.getD .low

def Observed.factors (o : Observed) : Factors :=
  let interaction := o.discovery == .interaction || o.discovery == .expensiveFailure
  let extra := if o.discovery == .none then Rating.low else Rating.moderate
  { coupling := if interaction then .high else .low
    difficulty := worst extra o.effort
    ambiguity := .low
    drift := if o.loop then .high else repetitions o.redirects
    verificationBurden := worst (repetitions o.failedValidations) o.feedback }

inductive EvidenceFact where
  | expensiveFailure | highBurden | delayedRework | extraWork
  deriving DecidableEq, ToJson

def Observed.read (o : Observed) : EvidenceFact → Bool
  | .expensiveFailure => o.discovery == .expensiveFailure
  | .highBurden => let f := o.factors
    [f.coupling, f.difficulty, f.drift, f.verificationBurden].contains .high
  | .delayedRework => o.feedback != .low && (o.failedValidations > 0 || o.redirects > 0)
  | .extraWork => o.factors.total > 0

def evidenceTree : DecisionTree EvidenceFact Band :=
  .ask .expensiveFailure (.leaf .critical)
    (.ask .highBurden (.leaf .high)
      (.ask .delayedRework (.leaf .high)
        (.ask .extraWork (.leaf .moderate) (.leaf .trivial))))

def Observed.floor (o : Observed) : Band := evidenceTree.eval o.read

def Observed.complexity (o : Observed) : Rating :=
  match o.floor with
  | .high | .critical => .high
  | .moderate => .moderate
  | .small | .trivial => .low

#guard
  let valid := Json.mkObj [("source", "review"), ("finding", "missing dependency"),
    ("discovery", "extraStep")]
  let parse (j : Json) := (fromJson? (α := Observed) j).toOption.map Observed.floor
  parse valid == some .moderate &&
    (parse (valid.setObjVal! "source" " ")).isNone &&
    (parse (valid.setObjVal! "loops" (toJson true))).isNone

theorem hidden_work (o : Observed) (new : o.discovery ≠ .none) :
    Band.moderate.lower ≤ o.floor.lower := by
  have extra : o.read .extraWork = true := by
    have h : 0 < level o.factors.difficulty := by
      change 0 < level (worst (if o.discovery == .none then .low else .moderate) o.effort)
      simp only [beq_iff_eq, new, ↓reduceIte]
      cases o.effort <;> decide
    change decide (o.factors.total > 0) = true
    apply decide_eq_true
    unfold Factors.total
    omega
  simp [Observed.floor, evidenceTree, extra]
  repeat' first | decide | split

theorem loop_high (o : Observed) (stuck : o.loop = true) :
    o.floor = .high ∨ o.floor = .critical := by
  have high : o.read .highBurden = true := by
    simp [Observed.read, Observed.factors, stuck]
  simp [Observed.floor, evidenceTree, high]

#guard
  let ordinary : Observed := { source := "check", finding := "one pass" }
  let cost := fun unit n => Comparison.mk unit "comparable upper bound" 100 [n]
  let measured := fun n => { ordinary with comparisons := [cost .generatedTokens n] }
  let delayed := { ordinary with
    comparisons := [⟨.feedbackSeconds, "comparable upper bound", 100, [40, 61]⟩] }
  (measured 100).floor == .trivial && (measured 101).floor == .moderate &&
    (measured 199).floor == .moderate && (measured 200).floor == .high &&
    delayed.floor == .moderate && { delayed with failedValidations := 1 }.floor == .high &&
    { ordinary with redirects := 1 }.floor == .moderate &&
    { ordinary with redirects := 2 }.floor == .high &&
    { ordinary with failedValidations := 2 }.floor == .high &&
    { ordinary with discovery := .interaction }.floor == .high &&
    { ordinary with discovery := .expensiveFailure }.floor == .critical

def Factors.raise (f e : Factors) : Factors :=
  ⟨worst f.coupling e.coupling, worst f.difficulty e.difficulty, worst f.ambiguity e.ambiguity,
    worst f.drift e.drift, worst f.verificationBurden e.verificationBurden⟩

theorem raise_mono (f e : Factors) : f.total ≤ (f.raise e).total := by
  have up (r s : Rating) : level r ≤ level (worst r s) := by cases r <;> cases s <;> decide
  unfold Factors.total Factors.raise
  exact Nat.add_le_add (Nat.add_le_add (Nat.add_le_add (Nat.add_le_add
    (up _ _) (up _ _)) (up _ _)) (up _ _)) (up _ _)

def Band.raise (b floor : Band) : Band := if b.lower < floor.lower then floor else b

theorem no_double_charge (b floor : Band) (f e : Factors) :
    (b.raise floor).raise floor = b.raise floor ∧ (f.raise e).raise e = f.raise e := by
  have once (r s : Rating) : worst (worst r s) s = worst r s := by
    cases r <;> cases s <;> rfl
  constructor
  · cases b <;> cases floor <;> decide
  · simp [Factors.raise, once]

theorem raise_points (b floor : Band) (f e : Factors) :
    (points b f).val ≤ (points (b.raise floor) (f.raise e)).val := by
  refine Nat.le_trans (points_mono b f _ (raise_mono f e)) ?_
  have := total_le_ten (f.raise e)
  cases b <;> cases floor <;>
    simp [Band.raise, points, interpolate, Band.width, Band.lower] <;> omega

theorem hidden_reclassifies_small (b : Band) (small : b = .trivial ∨ b = .small)
    (o : Observed) (extra : o.discovery ≠ .none) (f : Factors) :
    (points b f).val < (points (b.raise o.floor) (f.raise o.factors)).val := by
  have h := hidden_work o extra
  have before := total_le_ten f
  have after := total_le_ten (f.raise o.factors)
  generalize o.floor = floor at *
  rcases small with rfl | rfl <;> cases floor <;>
    simp [Band.raise, points, interpolate, Band.width, Band.lower] at * <;> omega

structure Rubric where
  profile : Profile
  rationale : String
  scope : Scope
  exposure : Exposure
  childDrift : List Rating
  factors : Option Factors := none
  observed : Option Observed := none
  model : Option String := none
  deriving FromJson, ToJson

attribute [-instance] instFromJsonRubric
instance : FromJson Rubric where
  fromJson? j := do
    let x ← (closedRecord instFromJsonRubric).fromJson? j
    if x.rationale.trimAscii.isEmpty then throw "Explain the rubric choices"
    return x

def Rubric.band (x : Rubric) : Band :=
  x.profile.band.raise (x.observed.map Observed.floor |>.getD .trivial)

def Rubric.ratings (x : Rubric) : Option Factors :=
  x.factors.map fun f => (x.observed.map (fun o => f.raise o.factors)).getD f

def Rubric.result (x : Rubric) : Json :=
  let b := x.band
  let scores := (List.finRange 101).filter fun s => Estimation.band s == b
  let drift := x.childDrift.foldl worst x.exposure.drift
  let fields := [("basis", toJson x),
    ("lower", toJson b.lower), ("upper", toJson (b.lower + b.width)),
    ("size", toJson x.scope.size), ("batching", toJson x.scope.size.dispatch),
    ("issueDrift", toJson drift), ("review", review drift)]
  let base := match x.ratings with
    | none => Json.mkObj <| fields ++ [("band", toJson b),
        ("exampleRoutes", toJson (scores.map exampleRoute).eraseDups)]
    | some f => predict b f fields x.model
  match x.observed with
    | none => base
    | some o => base.setObjVal! "revision" (Json.mkObj [
        ("intakeBand", toJson x.profile.band),
        ("intakePoints", toJson (x.factors.map fun f => (points x.profile.band f).val)),
        ("observedFloor", toJson o.floor), ("observedFactors", toJson o.factors),
        ("ratings", toJson x.ratings), ("measurements", toJson (o.comparisons.map Comparison.result))])

set_option maxRecDepth 4000 in
theorem fit_not_budget (s : Fin 101) (model : Option String) :
    ((scored s [] model).getObjVal? "estimate" >>= (·.getObjVal? "usableAsBudget")) =
      Except.ok (.bool false) := by
  have key : (scored s [] model).getObjVal? "estimate" = .ok (workflowEstimate s model) := by
    unfold scored
    generalize exampleRoute _ = route
    cases route
    rfl
  have bind (j : Json) :
      ((Except.ok j : Except String Json) >>= (·.getObjVal? "usableAsBudget")) =
        j.getObjVal? "usableAsBudget" := rfl
  rw [key, bind]
  unfold workflowEstimate
  exact provisional_not_budget _

theorem factors_preserve_band (b : Band) (f g : Factors) :
    band (points b f) = band (points b g) := by rw [points_band, points_band]

theorem feature_fit (b : Band) (f : Factors) :
    workflowModel (band (points b f)) = workflowModel b := by rw [points_band]

theorem direct_score (s : Fin 101) :
    score (toJson s.val) = .ok (scored s [("score", toJson s.val)]) := by
  obtain ⟨n, hn⟩ := s
  change (if h : n < 101 then Except.ok (scored ⟨n,h⟩ [("score", toJson n)])
    else Except.error "Score must be in 0 through 100") = _
  simp [hn]

set_option maxRecDepth 4000 in
theorem prediction_estimate (b : Band) (f : Factors) (model : Option String) :
    (predict b f [] model).getObjVal? "estimate" =
      (scored (points b f) [("score", toJson (points b f).val)] model).getObjVal? "estimate" := by
  unfold predict scored
  generalize exampleRoute _ = route
  cases route
  rfl

set_option maxRecDepth 4000 in
theorem intake_estimate (x : Rubric) (f : Factors) (hf : x.factors = some f)
    (ho : x.observed = none) :
    x.result.getObjVal? "estimate" = (predict x.profile.band f [] x.model).getObjVal? "estimate" := by
  have hb : x.band = x.profile.band := by
    simp [Rubric.band, ho, Band.raise, Band.lower]
  have hr : x.ratings = some f := by simp [Rubric.ratings, hf, ho]
  unfold Rubric.result
  simp only [hb, hr, ho]
  unfold predict scored
  generalize exampleRoute _ = route
  cases route
  rfl

structure Reference where
  source : String
  unit : String
  count : Nat
  lower : Nat
  upper : Nat
  deriving FromJson, ToJson

attribute [-instance] instFromJsonReference
instance : FromJson Reference := closedRecord instFromJsonReference

structure Range where
  lower : Nat
  upper : Nat
  deriving ToJson

def Reference.total (r : Reference) : Range :=
  ⟨r.count * r.lower, r.count * r.upper⟩

theorem total_bounds (r : Reference) (x : Nat) (lo : r.lower ≤ x) (hi : x ≤ r.upper) :
    r.total.lower ≤ r.count * x ∧ r.count * x ≤ r.total.upper :=
  ⟨Nat.mul_le_mul_left _ lo, Nat.mul_le_mul_left _ hi⟩

structure Delegation where
  supervision : Reference
  evidence : String
  accepted : Nat
  attempts : Nat
  deriving FromJson, ToJson

attribute [-instance] instFromJsonDelegation
instance : FromJson Delegation := closedRecord instFromJsonDelegation

def expected (a n d s : Nat) := n * s + (n - a) * d

theorem saves_iff (a n d s : Nat) (h : a ≤ n) :
    expected a n d s < n * d ↔ n * s < a * d := by
  have eq := congrArg (· * d) (Nat.sub_add_cancel h)
  rw [Nat.add_mul] at eq
  unfold expected
  omega

theorem expected_mono (a n d₁ d₂ s₁ s₂ : Nat) (hd : d₁ ≤ d₂) (hs : s₁ ≤ s₂) :
    expected a n d₁ s₁ ≤ expected a n d₂ s₂ :=
  Nat.add_le_add (Nat.mul_le_mul_left _ hs) (Nat.mul_le_mul_left _ hd)

theorem saves_throughout (a n d s : Nat) (h : a ≤ n) (direct driver : Range)
    (hd : direct.lower ≤ d) (hs : s ≤ driver.upper)
    (safe : n * driver.upper < a * direct.lower) : expected a n d s < n * d :=
  (saves_iff a n d s h).mpr <| Nat.lt_of_le_of_lt (Nat.mul_le_mul_left n hs)
    (Nat.lt_of_lt_of_le safe (Nat.mul_le_mul_left a hd))

theorem target_threshold (a n d s : Nat) (h : a ≤ n) (hs : 0 < s) (target : 10 * s = d) :
    expected a n d s < n * d ↔ n < 10 * a := by
  rw [saves_iff a n d s h, ← target, ← Nat.mul_assoc, Nat.mul_comm a 10]
  exact Nat.mul_lt_mul_right hs

theorem budget_iff (d s : Nat) : s ≤ d / 10 ↔ 10 * s ≤ d := by omega

def compareCosts (a n : Nat) (d s : Range) : Json :=
  Json.mkObj [
    ("supervision", toJson s),
    ("expectedNumerators", toJson (Range.mk (expected a n d.lower s.lower)
      (expected a n d.upper s.upper))),
    ("denominator", toJson n),
    ("savesThroughout", toJson (decide (n * s.upper < a * d.lower))),
    ("savesSomewhere", toJson (decide (n * s.lower < a * d.upper))),
    ("withinTenthThroughout", toJson (decide (10 * s.upper ≤ d.lower))),
    ("withinTenthSomewhere", toJson (decide (10 * s.lower ≤ d.upper)))]

structure Cohort where
  model : String
  harness : String
  family : String
  deriving DecidableEq, FromJson, ToJson

attribute [-instance] instFromJsonCohort
instance : FromJson Cohort := closedRecord instFromJsonCohort

def Rubric.key (r : Rubric) :=
  (r.scope.size, r.childDrift.foldl worst r.exposure.drift, r.profile.band,
    r.factors.map (fun f => (points r.profile.band f).val))

theorem observation_preserves_key (r : Rubric) (o : Observed) :
    { r with observed := some o }.key = r.key := rfl

structure Attempt where
  id : String
  task : String
  cohort : Cohort
  tokens : Nat
  accepted : Option Bool := none
  rubric : Option Rubric := none
  seconds : Option Nat := none
  deriving FromJson, ToJson

attribute [-instance] instFromJsonAttempt
instance : FromJson Attempt := closedRecord instFromJsonAttempt

structure History where
  source : String
  target : String
  cohort : Cohort
  attempts : List Attempt
  rubric : Option Rubric := none
  deriving FromJson, ToJson

attribute [-instance] instFromJsonHistory
instance : FromJson History := closedRecord instFromJsonHistory

def History.training (h : History) : List Attempt :=
  h.attempts.filter fun a => a.cohort == h.cohort && a.task != h.target &&
    a.rubric.map Rubric.key == h.rubric.map Rubric.key

theorem eligible_iff (h : History) (a : Attempt) :
    a ∈ h.training ↔ a ∈ h.attempts ∧ a.cohort = h.cohort ∧ a.task ≠ h.target ∧
      a.rubric.map Rubric.key = h.rubric.map Rubric.key := by
  simp [History.training, and_assoc]

def Attempt.realized (a : Attempt) : Option Band := do
  let r ← a.rubric
  guard r.observed.isSome
  return r.band

def median (xs : List Nat) : Option Nat := do
  let sorted := xs.mergeSort
  let left ← sorted[(xs.length - 1) / 2]?
  let right ← sorted[xs.length / 2]?
  return (left + right) / 2

structure OutcomeGroup where
  band : Band
  attempts : Nat
  medianTokens : Nat
  timed : Nat
  medianSeconds : Option Nat
  deriving ToJson

def outcomeGroups (rows : List Attempt) : List OutcomeGroup :=
  [Band.trivial, .small, .moderate, .high, .critical].filterMap fun b => do
    let group := rows.filter (·.realized == some b)
    let midpoint ← median (group.map (·.tokens))
    let times := group.filterMap (·.seconds)
    return ⟨b, group.length, midpoint, times.length, median times⟩

structure BandInterval where
  lower : Band
  upper : Band
  deriving DecidableEq, ToJson

def medianBands (intake : Band) (records : List (Option Band)) : Option BandInterval := do
  guard (records.any Option.isSome)
  let ordered := fun fill => (records.map (·.getD fill)).mergeSort (fun x y => x.lower ≤ y.lower)
  let lower ← (ordered intake)[(records.length - 1) / 2]?
  let upper ← (ordered .critical)[records.length / 2]?
  return ⟨lower, upper⟩

structure Prediction where
  reference : Reference
  medianTokens : Nat
  totalTokens : Nat
  accepted : Nat
  judged : Nat
  attempts : Nat
  tasks : Nat
  timed : Nat
  medianSeconds : Option Nat
  assessed : Nat
  raised : Nat
  medianBand : Option BandInterval
  outcomes : List OutcomeGroup
  deriving ToJson

def History.predict (h : History) : Except String Prediction := do
  let c := h.cohort
  if [h.source, h.target, c.model, c.harness, c.family].any (·.trimAscii.isEmpty) then
    throw "Name the source, target, model, harness and task family"
  if h.attempts.any (fun a => a.tokens == 0 || a.id.trimAscii.isEmpty || a.task.trimAscii.isEmpty) then
    throw "Expected named attempts with positive measured token counts"
  let ids := h.attempts.map (·.id)
  if ids.eraseDups.length != ids.length then throw "Duplicate attempt ID"
  let rows := h.training
  let costs : List Nat := rows.map (·.tokens)
  let some lo := costs.min? | throw "No comparable attempts outside the target task"
  let times := rows.filterMap (·.seconds)
  let outcomes := rows.filterMap (·.accepted)
  let bands := rows.map Attempt.realized
  let realized := bands.filterMap id
  let initial := h.rubric.map (·.profile.band) |>.getD .trivial
  return {
    reference := ⟨h.source, "attempt", 1, lo, costs.max?.getD lo⟩
    medianTokens := (median costs).getD lo
    totalTokens := costs.sum
    accepted := outcomes.count true
    judged := outcomes.length
    attempts := rows.length
    tasks := (rows.map (·.task)).eraseDups.length
    timed := times.length
    medianSeconds := median times
    assessed := realized.length
    raised := realized.countP (·.lower > initial.lower)
    medianBand := medianBands initial bands
    outcomes := outcomeGroups rows }

private def calibrationCheck : Bool :=
  let c : Cohort := ⟨"model", "harness", "family"⟩
  let f : Factors := ⟨.moderate, .moderate, .moderate, .moderate, .moderate⟩
  let r : Rubric := ⟨.multiStepCoordination, "fixture", .severalFilesInSubsystem,
    .checkableReuseFailsFast, [], some f, none, none⟩
  let a : Attempt := ⟨"1", "first", c, 100, some true, some r, none⟩
  let rows := [a, { a with id := "2", task := "second", tokens := 300, accepted := false },
    { a with id := "3", task := "target", tokens := 999 },
    { a with id := "4", cohort := { c with model := "other" } },
    { a with id := "5", cohort := { c with harness := "other" } },
    { a with id := "6", rubric := some { r with factors := some { f with drift := .high } } }]
  let h : History := ⟨"fixture", "target", c, rows, some r⟩
  match h.predict with
  | .error _ => false
  | .ok p => p.attempts == 2 && p.accepted == 1 && p.medianTokens == 200 &&
    p.reference.lower == 100 && p.reference.upper == 300 &&
    { h with attempts := a :: rows }.predict.toOption.isNone &&
    { h with attempts := [] }.predict.toOption.isNone

#guard calibrationCheck

def probabilityError (positive total : Nat) (test : List Bool) : Json × Json :=
  if total == 0 || test.isEmpty then (.null, .null)
  else
    let losses := test.map fun yes => (if yes then total - positive else positive) ^ 2
    (toJson losses.sum, toJson (test.length * total ^ 2))

def History.backtest (h : History) : Except String Json := do
  let p ← h.predict
  let test := h.attempts.filter fun a => a.task == h.target && a.cohort == h.cohort &&
    a.rubric.map Rubric.key == h.rubric.map Rubric.key
  if test.isEmpty then throw "No held-out observations for this target"
  let errors := test.map fun a => (a.tokens - p.medianTokens) + (p.medianTokens - a.tokens)
  let (num, den) := probabilityError p.accepted p.judged (test.filterMap (·.accepted))
  let initial := h.rubric.map (·.profile.band) |>.getD .trivial
  let bands := test.filterMap Attempt.realized
  let (raisedNum, raisedDen) := probabilityError p.raised p.assessed
    (bands.map (fun b => decide (b.lower > initial.lower)))
  let timeErrors := p.medianSeconds.map fun m =>
    (test.filterMap (·.seconds)).map fun s => (s - m) + (m - s)
  let covered := test.countP fun a => p.reference.lower ≤ a.tokens && a.tokens ≤ p.reference.upper
  return Json.mkObj [("unit", toJson "attempt"), ("target", toJson h.target), ("prediction", toJson p),
    ("tested", toJson test.length), ("covered", toJson covered),
    ("absoluteTokenErrors", toJson errors), ("absoluteTimeErrors", toJson timeErrors),
    ("brierNumerator", num), ("brierDenominator", den),
    ("observedBands", toJson bands), ("raisedBrierNumerator", raisedNum),
    ("raisedBrierDenominator", raisedDen)]

private def outcomesCheck : Bool :=
  let c : Cohort := ⟨"model", "harness", "family"⟩
  let r : Rubric := ⟨.localCheapMistakes, "one check", .singleCheck,
    .checkableReuseFailsFast, [], none, none, none⟩
  let reviewed := { r with observed := some { source := "test", finding := "first try" } }
  let loop := { r with observed := some { source := "test", finding := "stalled", loop := true } }
  let first : Attempt := ⟨"1", "a", c, 100, some true, some reviewed, some 10⟩
  let attempts := [first,
    { first with
      id := "2", task := "b", tokens := 500, seconds := some 80,
      accepted := none, rubric := some loop },
    { first with
      id := "3", task := "c", tokens := 300, seconds := none,
      accepted := some false, rubric := some r },
    { first with id := "4", task := "target", tokens := 10000, rubric := some loop }]
  let h : History := ⟨"test", "target", c, attempts, some r⟩
  match h.predict, { h with rubric := some loop }.predict, h.backtest with
  | .ok p, .ok q, .ok test =>
    p.attempts == 3 && p.assessed == 2 && p.raised == 1 && p.judged == 2 && p.accepted == 1 &&
    p.timed == 2 && p.medianSeconds == some 45 && p.medianTokens == 300 &&
    p.medianBand == some ⟨.small, .high⟩ && p.outcomes.map (·.medianTokens) == [100, 500] &&
    toJson p == toJson q && (test.getObjVal? "raisedBrierNumerator").toOption == some (toJson 1) &&
    (test.getObjVal? "raisedBrierDenominator").toOption == some (toJson 4)
  | _, _, _ => false

#guard outcomesCheck

structure Input where
  size : Option Size := none
  rubric : Option Rubric := none
  complexity : Option Rating := none
  drift : Option Rating := none
  ambiguity : Option Rating := none
  direct : Option Reference := none
  history : Option History := none
  contextTokens : Nat
  workingSet : Option Reference := none
  delegation : Option Delegation := none
  assignment : Option Assignment := none
  deriving FromJson, ToJson

def Reference.check (r : Reference) : Except String Unit := do
  if r.source.trimAscii.isEmpty || r.unit.trimAscii.isEmpty then
    throw "Name the reference and its unit"
  if r.count == 0 || r.lower > r.upper then throw "Invalid count or reversed bounds"

def Input.ratings (x : Input) : Except String (Rating × Rating × Rating) := do
  let (c, d, a) ← match x.rubric.bind (·.factors), x.complexity, x.drift, x.ambiguity with
    | some f, none, none, none => pure (f.coupling, f.drift, f.ambiguity)
    | none, some c, some d, some a => pure (c, d, a)
    | _, _, _, _ => throw "Supply either rubric factors or the three assignment ratings"
  let some o := x.rubric.bind (·.observed) | return (c, d, a)
  return (worst c o.complexity, worst d o.factors.drift, a)

def Input.demand (x : Input) : Except String (Option Range) := do
  let some w := x.workingSet | return x.direct.map Reference.total
  w.check
  if w.count != 1 || w.lower == 0 then throw "Supply one positive working set range"
  return some w.total

def estimate (route : Assignment → Json) (j : Json) : Except String Json := do
  let x ← (closedRecord instFromJsonInput).fromJson? j
  let (complexity, drift, ambiguity) ← x.ratings
  let (direct, basis) ← match x.direct, x.history with
    | some r, none => pure (r, j)
    | none, some h => do
      if h.rubric.isSome then throw "Supply the target rubric once on the estimate"
      let p ← { h with rubric := x.rubric }.predict
      let summary := Json.mkObj [("target", toJson h.target), ("cohort", toJson h.cohort),
        ("prediction", toJson p)]
      pure (p.reference, j.setObjVal! "history" summary)
    | _, _ => throw "Supply either a direct reference or historical attempts"
  direct.check
  if x.contextTokens == 0 || direct.lower == 0 then throw "Expected positive task and context sizes"
  let d := direct.total
  let demand ← x.demand
  let endpoint (bound : Range → Nat) := demand.map fun w => Estimate.mk (bound w) x.contextTokens
  let span := match demand with
    | none => "unknown"
    | some w => if w.lower > x.contextTokens then "always"
      else if w.upper > x.contextTokens then "sometimes" else "never"
  let mut result := Json.mkObj [("basis", basis), ("costTokens", toJson d),
    ("lower", toJson (endpoint Range.lower)), ("upper", toJson (endpoint Range.upper)),
    ("supervisionBudget", toJson (Range.mk (d.lower / 10) (d.upper / 10))),
    ("spansContexts", toJson span)]
  let size ← match x.size, x.rubric with
    | some size, none => pure size
    | none, some r => pure r.scope.size
    | _, _ => throw "Supply either size or a rubric with structural scope"
  if let some r := x.rubric then result := result.setObjVal! "rubric" r.result
  else result := result.setObjVal! "batching" (toJson size.dispatch)
  if let some a := x.assignment then
    if a.size.isSome || a.estimate.isSome || a.complexity.isSome || a.drift.isSome || a.ambiguity.isSome then
      throw "Supply size, ratings and token estimates only on the estimate"
    let dispatch := fun tokens => route { a with
      size := some size
      complexity := some complexity
      drift := some drift
      ambiguity := some ambiguity
      estimate := some ⟨tokens, x.contextTokens⟩ }
    let (lowKey, highKey, bounds) := match demand with
      | some w => ("lower", "upper", w)
      | none => ("assumingFits", "assumingSpans", Range.mk x.contextTokens (x.contextTokens + 1))
    let lo := dispatch bounds.lower
    let hi := dispatch bounds.upper
    result := result.setObjVal! "workflow" (Json.mkObj [(lowKey, lo), (highKey, hi),
      ("complexity", toJson complexity), ("drift", toJson drift), ("ambiguity", toJson ambiguity),
      ("sameDecision", toJson (lo == hi))])
  let some q := x.delegation | return result
  q.supervision.check
  if q.evidence.trimAscii.isEmpty || q.attempts == 0 || q.accepted > q.attempts then
    throw "Supply acceptance evidence and valid counts"
  return result.setObjVal! "delegation" (compareCosts q.accepted q.attempts d q.supervision.total)

theorem band_partition : ∀ s : Fin 101, band s =
    (if s.val ≥ 81 then .critical else if s.val ≥ 61 then .high
     else if s.val ≥ 41 then .moderate else if s.val ≥ 21 then .small else .trivial) := by
  decide

theorem route_partition : ∀ s : Fin 101, exampleRoute s =
    (if s.val ≥ 91 then ("gpt-5.5", "xhigh")
     else if s.val ≥ 81 then ("gpt-5.5", "high")
     else if s.val ≥ 66 then ("gpt-5.5", "medium")
     else if s.val ≥ 46 then ("gpt-5.4", "high")
     else if s.val ≥ 21 then ("gpt-5.4", "medium")
     else ("gpt-5.4-mini", "medium")) := by
  decide

end Policy.Estimation
