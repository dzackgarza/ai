import Contract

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
  defect : Bool
  research : Bool
  product : Bool
  unspecified : Bool
  changed : Bool
  planned : Bool
  checked : Bool
  tasked : Bool

inductive Route where
  | diagnose | bug | research | designSource | source | feature | revise | analyze
  deriving DecidableEq

def Route.name : Route → String
  | .diagnose => "diagnose" | .bug => "bug" | .research => "research" | .designSource => "design-source"
  | .source => "source" | .feature => "feature" | .revise => "revise" | .analyze => "analyze"

/-- A stale plan, checklist or task list makes each document after it stale, so every stage from the
specification on runs again. Each of them can retain what still holds. -/
def earliest (f : Facts) : Route :=
  if f.unspecified then .feature
  else if f.changed || !f.planned || !f.checked || !f.tasked then .revise
  else .analyze

def route (f : Facts) : Route :=
  if f.diagnosis then .diagnose
  else if f.defect then .bug
  else if f.assigned then earliest f
  else if f.research then .research
  else if !f.product then .source
  else if f.design then .designSource
  else earliest f

theorem diagnosis_repairs_nothing {f : Facts} (asked : f.diagnosis = true) : route f = .diagnose := by
  simp [route, asked]

theorem defect_reproduced_first {f : Facts} (repair : f.diagnosis = false) (found : f.defect = true) :
    route f = .bug := by
  simp [route, repair, found]

theorem behavior_never_source {f : Facts} (defines : f.product = true) : route f ≠ .source := by
  unfold route earliest
  repeat' split
  all_goals simp_all

theorem analyze_current {f : Facts} (ready : route f = .analyze) :
    f.unspecified = false ∧ f.changed = false ∧ f.planned = true ∧ f.checked = true ∧ f.tasked = true := by
  unfold route earliest at ready
  repeat' split at ready
  all_goals simp_all

theorem unit_uses_artifacts {f : Facts} (bound : f.assigned = true) (repair : f.diagnosis = false)
    (sound : f.defect = false) : route f = earliest f := by
  simp [route, bound, repair, sound]

def facts (assigned : Bool) (seen : Json) : Facts :=
  let is := fun (key value : String) => get seen key == .str value
  { assigned, diagnosis := is "authorization" "diagnosis", design := is "authorization" "design",
    defect := truthy (get seen "defect"), research := truthy (get seen "research"),
    product := truthy (get seen "product_behavior"), unspecified := is "specification" "missing",
    changed := is "specification" "changed", planned := is "plan" "current", checked := is "checklist" "current",
    tasked := is "tasks" "current" }

def selected (path : System.FilePath) (assigned : Bool) : IO String := do
  return (route (facts assigned (← IO.ofExcept (check observation (← IO.ofExcept (Json.parse (← IO.FS.readFile path))))))).name

end OpenMath.Intake
