import Calibration
import TaskEstimation

open Lean Calibration Policy Policy.Estimation

namespace Report

structure Part where
  id : String
  ms : Option Nat := none
  output : Option Nat := none
  uncached : Option Nat := none
  cached : Option Nat := none
  deriving FromJson

structure Task where
  session : Nat
  profile : Option Profile
  ratings : Option String
  receipt : Option String
  coverage : List String
  parts : List Part
  deriving FromJson

structure Workflow where
  task : String
  runs : Json
  elapsedMs : Nat
  lowerBound : Bool
  outputTokens : Option Nat
  commit : Option String := none
  branch : Option String := none
  pushEvent : Option Nat := none
  unitEvent : Option Nat := none
  openEvent : Option Nat := none
  deriving FromJson

def rating : Char → Except String Rating
  | '0' => .ok .low
  | '1' => .ok .moderate
  | '2' => .ok .high
  | _ => .error "Invalid factor rating"

def reconstructed (profile : Profile) (levels : String) : Except String (Fin 101) := do
  let [a,b,c,d,e] ← levels.toList.mapM rating | throw "Expected five ratings"
  return points profile.band ⟨a,b,c,d,e⟩

-- Reconstructed from the original scopes. T033 and T034 reuse a prepared
-- parser with fixed fixtures. The other units span sources or interfaces.
def workflowScore : String → Except String (Fin 101)
  | "089:T033" | "089:T034" => reconstructed .multiStepCoordination "11012"
  | "089:T032" => reconstructed .crossModuleAmbiguousCostlyCheck "21112"
  | "050:T003" => reconstructed .crossModuleAmbiguousCostlyCheck "22112"
  | "024:T001" | "025:T001" => reconstructed .crossModuleAmbiguousCostlyCheck "11212"
  | name => .error s!"Missing scope for {name}"

structure Row where
  session : Nat
  points : Option (Fin 101)
  ms : Cost
  output : Cost
  uncached : Cost
  cached : Cost

def Row.inBand (b : Band) (row : Row) : Bool :=
  row.points.any fun s => band s == b

def checkIds (ids : List String) : Except String Unit := do
  unless uniqueIds ids && ids.all (fun id => !id.trimAscii.isEmpty) do
    throw "Missing or repeated effort identifier"

def observations (tasks : List Task) : Except String (List Row) := do
  checkIds (tasks.flatMap fun t => t.parts.map Part.id)
  tasks.mapM fun t => do
    if t.parts.isEmpty then throw "Empty task"
    let s ← match t.profile, t.ratings with
      | some p, some r => some <$> reconstructed p r
      | none, none => pure none
      | _, _ => throw "Incomplete profile"
    let closed := t.receipt.any (fun r => !r.trimAscii.isEmpty)
    let cost (key : String) (read : Part → Option Nat) :=
      measure closed (t.coverage.contains key) (t.parts.map read)
    return ⟨t.session, s, cost "ms" Part.ms, cost "output" Part.output,
      cost "uncached" Part.uncached, cost "cached" Part.cached⟩

structure UnitCost where
  name : String
  points : Fin 101
  ms : Cost
  visible : Cost
  generated : Cost

def taggedCounts (visible : Json) (w : Workflow) : Except String (Nat × Nat) := do
  let tagged ← ["withoutLongStrings", "byTask", w.task, "runTagged"].foldlM
    (fun j key => j.getObjVal? key) visible
  return (← tagged.getObjValAs? Nat "visibleOutput", ← tagged.getObjValAs? Nat "toolResults")

def workflowCost (visible : Json) (w : Workflow) : Except String UnitCost := do
  let s ← workflowScore w.task
  let landed := w.commit.any (fun url => !url.trimAscii.isEmpty) &&
    w.branch == some "main" && w.unitEvent.isSome && w.pushEvent.isSome
  if w.lowerBound then
    unless w.openEvent.isSome && w.commit.isNone && w.pushEvent.isNone && w.unitEvent.isNone do
      throw s!"Inconsistent open unit {w.task}"
  else unless landed && w.openEvent.isNone do
    throw s!"Missing Spec Kit landing for {w.task}"
  let (output, _) ← taggedCounts visible w
  let observation (v : Option Nat) := measure (!w.lowerBound) true [v]
  return ⟨w.task, s, observation w.elapsedMs, observation output, observation w.outputTokens⟩

def endpoints (xs : List Cost) : Option Nat × Option Nat :=
  if xs.all (· == .missing) then (none, none)
  else ((bounds xs).1, (bounds xs).2)

def sample (rows : List Row) : Json :=
  let ms := rows.map Row.ms
  let (lo, hi) := endpoints ms
  Json.mkObj [
    ("tasks", toJson rows.length), ("scoreSource", toJson "retrospective"),
    ("medianElapsedSeconds", toJson ((point2 ms).map fun n => (n + 1000) / 2000)),
    ("medianOutputTokens", toJson ((point2 (rows.map Row.output)).map fun n => (n + 1) / 2)),
    ("censoredMedianLowerSeconds", toJson (if hi.isNone then lo.map (· / 2000) else none))]

def cohort (units : List UnitCost) (b : Band) : List UnitCost :=
  units.filter fun u => band u.points == b

def learn (rows : List UnitCost) : WorkflowModel :=
  let ms := rows.map UnitCost.ms
  let (lo, hi) := endpoints ms
  let landed := rows.countP fun r => match r.ms with | .exact _ => true | _ => false
  ⟨fit ms, fit (rows.map UnitCost.visible), fit (rows.map UnitCost.generated),
    rows.length, landed, lo.map (· / 2000), hi.map (fun n => (n + 1999) / 2000)⟩

def bands : List Band := [.trivial, .small, .moderate, .high, .critical]

def parameter (v : Option Nat) : String := v.elim "none" fun n => s!"some {n}"

/-- Emit only typed numeric parameters. No text from the ledgers is spliced into Lean. -/
def parameters (units : List UnitCost) : String := Id.run do
  let mut out := "def workflowModel : Band → WorkflowModel\n"
  for b in bands do
    let m := learn (cohort units b)
    if m.tasks == 0 then continue
    let name := (toJson b).getStr?.toOption.getD ""
    out := out ++ s!"  | .{name} => ⟨{parameter m.elapsedMs}, {parameter m.visibleOutput}, " ++
      s!"{parameter m.generated}, {m.tasks}, {m.landed}, {parameter m.lower}, {parameter m.upper}⟩\n"
  return out ++ "  | _ => ⟨none, none, none, 0, 0, none, none⟩\n"

def checkSamples (rows : List Row) (units : List UnitCost) (writing : Bool) :
    Except String (List String) := do
  bands.mapM fun b => do
    let stats := sample (rows.filter (Row.inBand b))
    let m := learn (cohort units b)
    let s : Fin 101 := ⟨b.lower, by cases b <;> decide⟩
    let e ← (scored s).getObjVal? "estimate"
    let usage := (rateForForecast none).bind fun rate => m.elapsedMs.map rate.usage
    let input := usage.map UsageProjection.input
    let output := m.generated.orElse fun _ => usage.map UsageProjection.output
    let total := input.bind fun i => output.map (fun o => i + o)
    unless (← e.getObjVal? "reviewedSample") == stats do
      throw s!"Stale recorded-work sample for {(toJson b).compress}"
    unless writing do
      unless (← e.getObjVal? "reviewedWorkflows") == m.summary &&
          (← e.getObjVal? "elapsedSeconds") == toJson (m.elapsedMs.map fun n => (n+500)/1000) &&
          (← e.getObjVal? "inputTokens") == toJson input &&
          (← e.getObjVal? "outputTokens") == toJson output &&
          (← e.getObjVal? "totalTokens") == toJson total &&
          (← e.getObjVal? "visibleOutputTokens") == toJson m.visibleOutput do
        throw s!"Stale fit for {(toJson b).compress}. Run lake run calibrate --fit"
    return s!"{(toJson b).compress}  fitted ms {(toJson m.elapsedMs).compress}  " ++
      s!"input {(toJson input).compress} output {(toJson output).compress} total {(toJson total).compress}  " ++
      s!"visible output {(toJson m.visibleOutput).compress}  {m.summary.compress}"

def unitLine (visible : Json) (w : Workflow) (u : UnitCost) : Except String String := do
  let (output, received) ← taggedCounts visible w
  let relation := if w.lowerBound then "≥" else "="
  let miss := Legacy.minimumMissMs w.elapsedMs
  return s!"{w.task}  {u.points.val}/100  {relation} {w.elapsedMs} ms  " ++
    s!"legacy minimum shortfall {miss} ms across all scores  visible output {output}  " ++
    s!"tool results {received}  provider output {(toJson w.outputTokens).compress}"

-- Keep half units through the last comparison. A shortfall can never
-- enter the paired mean, even when both predictors miss the lower bound.
def formatHalf (n : Nat) : String :=
  toString (n / 2) ++ if n % 2 == 1 then ".5" else ""

def describe : Calibration.Comparison → String
  | .missing => "missing"
  | .absoluteError n => "absolute error " ++ formatHalf n
  | .shortfall n => "bound violation " ++ formatHalf n

def compareRows (rows : List Row) (name : String) (get : Row → Cost)
    (proxy : Fin 101 → Nat) : List String := Id.run do
  let mut lines := []
  let mut paired : List (Nat × Nat) := []
  for r in rows do
    let some s := r.points | continue
    let train := rows.filter fun t => t.session != r.session && Row.inBand (band s) t
    let actual := (get r).twice
    let fixed := compareCost (2 * proxy s) actual
    let fitted : Calibration.Comparison := match point2 (train.map get) with
      | some n => compareCost n actual
      | none => .missing
    match fixed, fitted with
    | .absoluteError a, .absoluteError b => paired := (a, b) :: paired
    | _, _ => pure ()
    lines := s!"{r.session}  {s.val}/100  {name}  proxy {describe fixed}  held out {describe fitted}" :: lines
  if paired.isEmpty then return lines.reverse
  let mean (ns : List Nat) : Rat := (ns.sum : Rat) / (2 * (paired.length : Rat))
  let proxyMAE := mean (paired.map Prod.fst)
  let bandMAE := mean (paired.map Prod.snd)
  return lines.reverse ++ [s!"{name}  {paired.length} paired exact cases  proxy MAE {proxyMAE}  held-out band MAE {bandMAE}"]

def renderCost : Cost → String
  | .missing => "unknown"
  | .partialCost n => s!"≥{n}"
  | .exact n => toString n

def heldOut (units : List UnitCost) (test : UnitCost) : String :=
  let others := (cohort units (band test.points)).filter fun u => u.name != test.name
  let spec (u : UnitCost) := (u.name.splitOn ":").head?
  let evaluate (train : List UnitCost) :=
    match (learn train).elapsedMs with
    | none => "no training support"
    | some p => s!"{p} ms, {describe (compareCost (2*p) test.ms.twice)} ms"
  let old := Legacy.elapsedSeconds test.points * 1000
  s!"{test.name}  held out {evaluate others}  held out spec " ++
    s!"{evaluate (others.filter fun u => spec u != spec test)}  " ++
    s!"legacy {describe (compareCost (2*old) test.ms.twice)} ms"

def report (tasks : List Task) (work : List Workflow) (visible : Json) (writing : Bool) :
    Except String (List String × String) := do
  let rows ← observations tasks
  checkIds (work.map Workflow.task)
  let runs ← work.mapM fun w => do
    let keys := (← w.runs.getObj?).toList.map Prod.fst
    if keys.isEmpty then throw s!"No start for {w.task}"
    return keys
  checkIds runs.flatten
  if work.isEmpty then throw "No workflow observations"
  let units ← work.mapM (workflowCost visible)
  let samples ← checkSamples rows units writing
  let unitLines ← (work.zip units).mapM fun (w, u) => unitLine visible w u
  let measurements := rows.map fun r =>
    s!"{r.session}  ms {renderCost r.ms}  output {renderCost r.output}  " ++
    s!"uncached {renderCost r.uncached}  cached {renderCost r.cached}"
  let lines := ["Spec Kit start to push. Reconstructed scores and filtered run-tagged text."] ++
    unitLines ++ samples ++ units.map (heldOut units) ++ ["Separate recorded-work sample."] ++ measurements ++
    compareRows rows "ms" Row.ms (fun s => Legacy.elapsedSeconds s * 1000) ++
    compareRows rows "output" Row.output Legacy.outputTokens
  return (lines, parameters units)

structure TimedTurn where
  session : Nat
  turn : String
  model : String
  ms : Nat
  input : Nat
  output : Nat
  total : Nat
  cached : Nat
  deriving FromJson

/-- Weight turns by measured duration. Never average unweighted turn rates. -/
def rateFor (model : String) (xs : List TimedTurn) : OutputRate :=
  ⟨model, (xs.map TimedTurn.output).sum, (xs.map TimedTurn.ms).sum,
    (xs.map TimedTurn.session).eraseDups.length, xs.length,
    xs.foldl (fun acc x => max acc x.ms) 0,
    (xs.map fun x => x.input - x.cached).sum, (xs.map TimedTurn.cached).sum⟩

/-- Predict each held-out session's input, output and total tokens using only its timed
intervals and the rates from other sessions of the same model. -/
def rateDiagnostic (r : OutputRate) (rows : List TimedTurn) : String := Id.run do
  let mut inputErrors := 0
  let mut outputErrors := 0
  let mut uncachedErrors := 0
  let mut cacheErrors := 0
  let mut totalErrors := 0
  let delta (x y : Nat) := (x-y) + (y-x)
  for session in (rows.map TimedTurn.session).eraseDups do
    let heldOut := rows.filter (·.session == session)
    let test := rateFor r.model heldOut
    let train := rateFor r.model (rows.filter (·.session != session))
    if train.ms == 0 then return s!"{r.model}  no independent session"
    let p := train.usage test.ms
    inputErrors := inputErrors + delta p.input test.input
    outputErrors := outputErrors + delta p.output test.tokens
    uncachedErrors := uncachedErrors + delta p.uncached test.uncached
    cacheErrors := cacheErrors + delta p.cached test.cached
    totalErrors := totalErrors + delta p.total (heldOut.map TimedTurn.total).sum
  return s!"{r.model}  held-out absolute deviations  input {inputErrors}/{r.input} " ++
    s!"output {outputErrors}/{r.tokens} total {totalErrors}/{r.total} " ++
    s!"uncached {uncachedErrors}/{r.uncached} cached {cacheErrors}/{r.cached}"

def rateReport (rows : List TimedTurn) : Except String (List String × String) := do
  checkIds (rows.map TimedTurn.turn)
  for r in rows do
    if r.total != r.input + r.output then throw s!"Inconsistent raw total in turn {r.turn}"
    if r.cached > r.input then throw s!"Cache reads exceed input in turn {r.turn}"
  if rows.isEmpty || rows.any (·.ms == 0) then throw "Missing rate data or nonpositive duration"
  let mut body := "def modelRates : List OutputRate := [\n"
  let mut params := []
  let mut diagnostics := []
  for model in (rows.map TimedTurn.model).eraseDups.mergeSort do
    unless !model.isEmpty && model.toList.all (fun c =>
        c.isAlphanum || "-_./:".toList.contains c) do throw "Invalid model name"
    let sample := rows.filter (·.model == model)
    let r := rateFor model sample
    params := s!"  ⟨{repr model}, {r.tokens}, {r.ms}, {r.sessions}, {r.turns}, {r.longestMs}, {r.uncached}, {r.cached}⟩" :: params
    diagnostics := (rateDiagnostic r sample) :: (r.estimate none).compress :: diagnostics
  body := body ++ String.intercalate ",\n" params.reverse ++ "]\n"
  let allRates := rateFor "pooled" rows
  return (rateDiagnostic allRates rows :: diagnostics.reverse, body)

def readLedger {α : Type} [FromJson α] (file : String) : IO α := do
  let text ← IO.FS.readFile ("../../../scripts/task_estimation/" ++ file)
  IO.ofExcept (Json.parse text >>= fromJson?)

/-- Broad assignments scored from scope only, without using the elapsed time,
token counters, number of retries, or observed failures as input features. -/
def longScore (name : String) : Except String (Fin 101) := do
  let ratings ← match name with
    | "affine-stubs" => pure "21111"
    | "sets-monoidal" => pure "22102"
    | "M3" | "source-port" => pure "22112"
    | "remediation" => pure "22212"
    | "preamble" | "kernel-v1" => pure "22222"
    | _ => throw s!"Unrated assignment {name}"
  reconstructed .criticalBroadOrExpensiveFailure ratings

structure LongTask where
  «case» : String
  repo : String
  includedIn : Option String := none
  lowerBound : Bool
  leadDurationMs : Nat
  rawTokens : List Nat
  sources : List (Array Json)
  deriving FromJson

structure LongLedger where
  cases : List LongTask
  deriving FromJson

structure RatedTask where
  name : String
  group : String
  cost : Allowance

def rateLongTasks (data : LongLedger) : Except String (List RatedTask) := do
  checkIds (data.cases.map LongTask.«case»)
  let roots := data.cases.filter (·.includedIn.isNone)
  if roots.isEmpty then throw "No independent long assignments"
  let threads (t : LongTask) := t.sources.mapM fun src => src[2]!.getStr?
  let mut ids := []
  let mut rows := []
  for t in data.cases do
    let name := t.«case»
    unless t.lowerBound && t.leadDurationMs > 0 && !t.sources.isEmpty do
      throw s!"Expected an unfinished assignment with counters for {name}"
    let mut inputs := 0
    let mut outputs := 0
    for src in t.sources do
      unless src.size == 6 do throw s!"Invalid source for {name}"
      let i ← src[3]!.getNat?
      let o ← src[4]!.getNat?
      unless i + o == (← src[5]!.getNat?) do throw s!"Invalid usage for {name}"
      inputs := inputs + i
      outputs := outputs + o
    unless t.rawTokens == [inputs, outputs, inputs + outputs] do
      throw s!"Unreconciled counters for {name}"
    let keys ← threads t
    if let some parent := t.includedIn then
      let some p := roots.find? (·.«case» == parent) | throw s!"Missing parent for {name}"
      let parentKeys ← threads p
      unless keys.all (parentKeys.contains ·) do throw s!"Unlinked child {name}"
      continue
    ids := keys ++ ids
    let s ← longScore name
    -- Both repositories share the preamble/framework dependency.
    let group := if t.repo == "sage-categories" then "research" else t.repo
    rows := {name, group, cost := ⟨s.val, 1, t.leadDurationMs, inputs, outputs, inputs + outputs⟩}
      :: rows
  checkIds ids
  return rows.reverse

def longReport (data : LongLedger) (writing : Bool) : Except String (List String × String) := do
  let rows ← rateLongTasks data
  let costs := rows.map RatedTask.cost
  let mut body := "def criticalAllowances : List Allowance := [\n"
  let mut knots := []
  let mut lines := []
  for score in (costs.map Allowance.score).eraseDups.mergeSort do
    let a := allowanceAt costs score
    let n := costs.countP (·.score ≤ score)
    let knot := {a with tasks := n}
    knots := knot :: knots
    lines := s!"Score {score}  {knot.summary.compress}" :: lines
    body := body ++ s!"  ⟨{score}, {n}, {a.ms}, {a.input}, {a.output}, {a.largestTotal}⟩,\n"
  body := body ++ "]\n"
  for s in List.finRange 101 do
    let n := costs.countP (·.score ≤ s.val)
    let expected := {allowanceAt costs s.val with tasks := n}
    unless (allowanceAt knots s.val).summary == expected.summary do
      throw s!"Allowance compression changed score {s.val}"
    unless writing do
      let live ← (workflowEstimate s).getObjVal? "observedBudget"
      unless live == (if n == 0 then Json.null else expected.summary) do
        throw s!"Stale long-task allowance at score {s.val}"
  for row in rows do
    let train := (rows.filter (·.group != row.group)).map RatedTask.cost
    let x := row.cost
    let a := allowanceAt train x.score
    let diff := if a.tasks == 0 then "no support" else
      s!"ms {x.ms - a.ms} input {x.input - a.input} output {x.output - a.output} total {x.total - a.total}"
    lines := s!"{row.name} {x.score} held-out group {row.group} observed shortfall: {diff}" :: lines
  return (lines.reverse, body)

end Report
