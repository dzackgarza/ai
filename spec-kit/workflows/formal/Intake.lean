import Contract
import DecisionTree

open Lean

namespace OpenMath.Intake

open Wire Contract

def observation : Schema :=
  .record "IntakeObservation" true [
    need "authorization" (among ["diagnosis", "design", "planning", "implementation"]),
    need "defect" .flag, need "research" .flag, need "product_behavior" .flag,
    need "specification" (among ["missing", "changed", "current"]), need "plan" (among ["stale", "current"]),
    need "checklist" (among ["stale", "current"]), need "tasks" (among ["stale", "current"]),
    need "evidence" string]

structure Facts where
  assigned : Bool
  diagnosis : Bool
  design : Bool
  planning : Bool
  defect : Bool
  research : Bool
  product : Bool
  unspecified : Bool
  changed : Bool
  planned : Bool
  checked : Bool
  tasked : Bool

inductive Route where
  | diagnose | bug | research | designSource | source | feature | revise | plan | checklist | tasks | analyze
  deriving DecidableEq

def Route.name : Route → String
  | .diagnose => "diagnose" | .bug => "bug" | .research => "research" | .designSource => "design-source"
  | .source => "source" | .feature => "feature" | .revise => "revise" | .plan => "plan"
  | .checklist => "checklist" | .tasks => "tasks" | .analyze => "analyze"

inductive ArtifactFact where
  | unspecified | changed | planned | checked | tasked
  deriving DecidableEq

def artifacts : DecisionTree ArtifactFact Route :=
  .ask .unspecified (.leaf .feature)
    (.ask .changed (.leaf .revise)
      (.ask .planned
        (.ask .checked
          (.ask .tasked (.leaf .analyze) (.leaf .tasks))
          (.leaf .checklist))
        (.leaf .plan)))

inductive Intent where
  | implement | plan | design | repair | diagnose | research | source
  deriving DecidableEq, Repr

def Intent.tree : Intent → DecisionTree ArtifactFact Route
  | .implement | .plan => artifacts
  | .diagnose => .leaf .diagnose
  | .repair => .leaf .bug
  | .design => .leaf .designSource
  | .research => .leaf .research
  | .source => .leaf .source

def Intent.authorization : Intent → Option String
  | .implement => some "implement"
  | .plan => some "plan_only"
  | _ => none

inductive RequestFact where
  | diagnosis | planning | defect | assigned | research | product | design
  deriving DecidableEq

def request : DecisionTree RequestFact Intent :=
  .ask .diagnosis (.leaf .diagnose)
    (.ask .planning (.leaf .plan)
      (.ask .defect (.leaf .repair)
        (.ask .assigned (.leaf .implement)
          (.ask .research (.leaf .research)
            (.ask .product (.ask .design (.leaf .design) (.leaf .implement)) (.leaf .source))))))

theorem intake_paths_reachable (i : Intent) :
    request.unreachable = [] ∧ i.tree.unreachable = [] := by
  cases i <;> decide +kernel

def Facts.intent (f : Facts) : Intent :=
  request.eval fun
    | .diagnosis => f.diagnosis
    | .planning => f.planning
    | .defect => f.defect
    | .assigned => f.assigned
    | .research => f.research
    | .product => f.product
    | .design => f.design

def Facts.artifact (f : Facts) : ArtifactFact → Bool
  | .unspecified => f.unspecified
  | .changed => f.changed
  | .planned => f.planned
  | .checked => f.checked
  | .tasked => f.tasked

def earliest (f : Facts) : Route := artifacts.eval f.artifact

def route (f : Facts) : Route := f.intent.tree.eval f.artifact

theorem diagnosis_repairs_nothing {f : Facts} (asked : f.diagnosis = true) : route f = .diagnose := by
  simp [route, Facts.intent, request, asked, Intent.tree]

theorem planning_uses_artifacts {f : Facts} (work : f.diagnosis = false) (plan : f.planning = true) :
    route f = earliest f ∧ f.intent.authorization = some "plan_only" := by
  simp [route, Facts.intent, request, work, plan, Intent.tree, Intent.authorization, earliest]

/-- A request for a plan alone, with no specification, starts at the specification, also when the
    plan is stale. -/
theorem planning_starts_at_missing_specification {f : Facts} (work : f.diagnosis = false)
    (plan : f.planning = true) (missing : f.unspecified = true) : route f = .feature := by
  simp [(planning_uses_artifacts work plan).1, earliest, artifacts, DecisionTree.eval, DecisionTree.run,
    DecisionTree.Trace.result, Facts.artifact, missing]

/-- A request for a plan alone, with a current specification and a stale plan, starts at the plan. -/
theorem planning_starts_at_stale_plan {f : Facts} (work : f.diagnosis = false) (plan : f.planning = true)
    (written : f.unspecified = false) (same : f.changed = false) (stale : f.planned = false) :
    route f = .plan := by
  simp [(planning_uses_artifacts work plan).1, earliest, artifacts, DecisionTree.eval, DecisionTree.run,
    DecisionTree.Trace.result, Facts.artifact, written, same, stale]

theorem defect_reproduced_first {f : Facts} (repair : f.diagnosis = false)
    (authorized : f.planning = false) (found : f.defect = true) :
    route f = .bug := by
  simp [route, Facts.intent, request, repair, authorized, found, Intent.tree]

theorem behavior_never_source {f : Facts} (defines : f.product = true) : route f ≠ .source := by
  have notSource : f.intent ≠ .source := by
    simp [Facts.intent, request, defines]
    grind
  unfold route
  cases h : f.intent <;> simp [Intent.tree, artifacts] <;> grind

theorem analyze_current {f : Facts} (ready : route f = .analyze) :
    f.unspecified = false ∧ f.changed = false ∧ f.planned = true ∧ f.checked = true ∧ f.tasked = true := by
  unfold route at ready
  cases h : f.intent <;> simp [h, Intent.tree, artifacts, Facts.artifact] at ready <;> grind

theorem unit_uses_artifacts {f : Facts} (bound : f.assigned = true) (repair : f.diagnosis = false)
    (sound : f.defect = false) : route f = earliest f := by
  simp [route, Facts.intent, request, earliest, bound, repair, sound]
  split <;> rfl

def facts (assigned : Bool) (seen : Json) : Facts :=
  let is := fun (key value : String) => get seen key == .str value
  { assigned, diagnosis := is "authorization" "diagnosis", design := is "authorization" "design",
    planning := is "authorization" "planning",
    defect := truthy (get seen "defect"), research := truthy (get seen "research"),
    product := truthy (get seen "product_behavior"), unspecified := is "specification" "missing",
    changed := is "specification" "changed", planned := is "plan" "current", checked := is "checklist" "current",
    tasked := is "tasks" "current" }

def readFacts (path : System.FilePath) (assigned : Bool) : IO Facts := do
  let seen ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
  return facts assigned (← IO.ofExcept (check observation seen))

end OpenMath.Intake
