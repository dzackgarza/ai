import TaskRouting

namespace Policy.Estimation

open Lean

/-- The May rubric and its example routing table have different cut points. -/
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

structure ScoreInput where
  points : Nat
  rationale : String
  deriving FromJson, ToJson

def score (j : Json) : Except String Json := do
  let x ← (closedRecord instFromJsonScoreInput).fromJson? j
  if x.rationale.trimAscii.isEmpty then throw "Explain the score"
  if h : x.points < 101 then
    let s : Fin 101 := ⟨x.points, h⟩
    let (model, effort) := exampleRoute s
    return Json.mkObj [("score", j), ("band", toJson (band s)),
      ("exampleRoute", Json.mkObj [("model", toJson model), ("effort", toJson effort)])]
  else throw "Score must be in 0 through 100"

inductive Size where
  | xs | s | m | l | xl
  deriving DecidableEq, FromJson, ToJson

inductive Scope where
  | focusedEdit | fileOrSmallModuleWithTests | severalFilesInSubsystem
  | selfContainedModule | multipleSubsystems | interfaceFamily | exceedsOneUnit
  deriving FromJson, ToJson

def Scope.size : Scope → Size
  | .focusedEdit => .xs
  | .fileOrSmallModuleWithTests => .s
  | .severalFilesInSubsystem | .selfContainedModule => .m
  | .multipleSubsystems | .interfaceFamily => .l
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

structure Rubric where
  profile : Profile
  rationale : String
  scope : Scope
  exposure : Exposure
  childDrift : List Rating
  factors : Option Factors := none
  deriving FromJson, ToJson

attribute [-instance] instFromJsonRubric
instance : FromJson Rubric where
  fromJson? j := do
    let x ← (closedRecord instFromJsonRubric).fromJson? j
    if x.rationale.trimAscii.isEmpty then throw "Explain the rubric choices"
    return x

def Rubric.result (x : Rubric) : Json :=
  let scores := (List.finRange 101).filter fun s => band s == x.profile.band
  let drift := x.childDrift.foldl worst x.exposure.drift
  let b := x.profile.band
  let base := Json.mkObj [("basis", toJson x), ("band", toJson b),
    ("lower", toJson b.lower), ("upper", toJson (b.lower + b.width)),
    ("size", toJson x.scope.size), ("batching", toJson x.scope.size.dispatch),
    ("issueDrift", toJson drift), ("review", review drift)]
  match x.factors with
  | none => base.setObjVal! "exampleRoutes" (toJson (scores.map exampleRoute).eraseDups)
  | some f =>
    let s := points b f
    let (model, effort) := exampleRoute s
    ((base.setObjVal! "factorTotal" (toJson f.total)).setObjVal! "points" (toJson s.val)).setObjVal!
      "exampleRoute" (Json.mkObj [("model", toJson model), ("effort", toJson effort)])

/-- Bounds on strong-model tokens per comparable unit, including verification. -/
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

/-- Numerator over attempts. A rejection incurs the full direct cost. -/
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

structure Attempt where
  id : String
  task : String
  cohort : Cohort
  tokens : Nat
  accepted : Bool
  rubric : Option Rubric := none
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

structure Prediction where
  reference : Reference
  medianTokens : Nat
  totalTokens : Nat
  accepted : Nat
  attempts : Nat
  tasks : Nat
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
  let costs := (rows.map (·.tokens)).mergeSort
  let some lo := costs.head? | throw "No comparable attempts outside the target task"
  let n := costs.length
  let median := (costs[(n-1)/2]! + costs[n/2]!) / 2
  return {
    reference := ⟨h.source, "attempt", 1, lo, costs.getLast!⟩
    medianTokens := median
    totalTokens := costs.sum
    accepted := rows.countP (·.accepted)
    attempts := n
    tasks := (rows.map (·.task)).eraseDups.length }

private def calibrationCheck : Bool :=
  let c : Cohort := ⟨"model", "harness", "family"⟩
  let f : Factors := ⟨.moderate, .moderate, .moderate, .moderate, .moderate⟩
  let r : Rubric := ⟨.multiStepCoordination, "fixture", .severalFilesInSubsystem,
    .checkableReuseFailsFast, [], some f⟩
  let a : Attempt := ⟨"1", "first", c, 100, true, some r⟩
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

def History.backtest (h : History) : Except String Json := do
  let p ← h.predict
  let test := h.attempts.filter fun a => a.task == h.target && a.cohort == h.cohort &&
    a.rubric.map Rubric.key == h.rubric.map Rubric.key
  if test.isEmpty then throw "No held-out observations for this target"
  let errors := test.map fun a => (a.tokens - p.medianTokens) + (p.medianTokens - a.tokens)
  let losses := test.map fun a =>
    (if a.accepted then p.attempts - p.accepted else p.accepted) ^ 2
  let covered := test.countP fun a => p.reference.lower ≤ a.tokens && a.tokens ≤ p.reference.upper
  return Json.mkObj [("target", toJson h.target), ("prediction", toJson p),
    ("tested", toJson test.length), ("covered", toJson covered),
    ("absoluteTokenErrors", toJson errors), ("brierNumerator", toJson losses.sum),
    ("brierDenominator", toJson (test.length * p.attempts ^ 2))]

structure Input where
  size : Option Size := none
  rubric : Option Rubric := none
  complexity : Option Rating := none
  drift : Option Rating := none
  ambiguity : Option Rating := none
  direct : Option Reference := none
  history : Option History := none
  contextTokens : Nat
  delegation : Option Delegation := none
  assignment : Option Assignment := none
  deriving FromJson, ToJson

def Reference.check (r : Reference) : Except String Unit := do
  if r.source.trimAscii.isEmpty || r.unit.trimAscii.isEmpty then
    throw "Name the reference and its unit"
  if r.count == 0 || r.lower > r.upper then throw "Invalid count or reversed bounds"

def estimate (route : Assignment → Json) (j : Json) : Except String Json := do
  let x ← (closedRecord instFromJsonInput).fromJson? j
  let (complexity, drift, ambiguity) ← match x.rubric.bind (·.factors), x.complexity, x.drift, x.ambiguity with
    | some f, none, none, none => pure (f.coupling, f.drift, f.ambiguity)
    | none, some c, some d, some a => pure (c, d, a)
    | _, _, _, _ => throw "Supply either rubric factors or the three assignment ratings"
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
  let endpoint (tokens : Nat) := toJson (Estimate.mk tokens x.contextTokens)
  let mut result := Json.mkObj [("basis", basis), ("lower", endpoint d.lower), ("upper", endpoint d.upper),
    ("supervisionBudget", toJson (Range.mk (d.lower / 10) (d.upper / 10))),
    ("spansContexts", toJson (if d.lower > x.contextTokens then "always"
      else if d.upper > x.contextTokens then "sometimes" else "never"))]
  match x.size, x.rubric with
  | some size, none => result := result.setObjVal! "batching" (toJson size.dispatch)
  | none, some r => result := result.setObjVal! "rubric" r.result
  | _, _ => throw "Supply either size or a rubric with structural scope"
  if let some a := x.assignment then
    if a.estimate.isSome || a.complexity.isSome || a.drift.isSome || a.ambiguity.isSome then
      throw "Supply ratings and token estimates only on the estimate"
    let dispatch := fun tokens => route { a with
      complexity := some complexity
      drift := some drift
      ambiguity := some ambiguity
      estimate := some ⟨tokens, x.contextTokens⟩ }
    let lo := dispatch d.lower
    let hi := dispatch d.upper
    result := result.setObjVal! "workflow" (Json.mkObj [("lower", lo), ("upper", hi),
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
