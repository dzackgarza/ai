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

structure Rubric where
  profile : Profile
  rationale : String
  scope : Scope
  exposure : Exposure
  childDrift : List Rating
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
  Json.mkObj [("basis", toJson x), ("band", toJson x.profile.band),
    ("lower", toJson (scores.head?.map Fin.val)), ("upper", toJson (scores.getLast?.map Fin.val)),
    ("exampleRoutes", toJson (scores.map exampleRoute).eraseDups),
    ("size", toJson x.scope.size), ("batching", toJson x.scope.size.dispatch),
    ("issueDrift", toJson drift), ("review", review drift)]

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

structure Input where
  size : Option Size := none
  rubric : Option Rubric := none
  complexity : Rating
  drift : Rating
  ambiguity : Rating
  direct : Reference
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
  x.direct.check
  if x.contextTokens == 0 || x.direct.lower == 0 then throw "Expected positive task and context sizes"
  let d := x.direct.total
  let endpoint (tokens : Nat) := toJson (Estimate.mk tokens x.contextTokens)
  let mut result := Json.mkObj [("basis", j), ("lower", endpoint d.lower), ("upper", endpoint d.upper),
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
      complexity := some x.complexity
      drift := some x.drift
      ambiguity := some x.ambiguity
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
