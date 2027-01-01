import Product
import Plan
import Orchestrator

open Lean
open OpenMath.Wire
open OpenMath.Contract (Schema need among)

namespace OpenMath.Planning

inductive Question where
  | journeys | reuse | images | model | order | audit
  deriving DecidableEq, Repr, ToJson

def Question.key (q : Question) := text (toJson q)

inductive Fact where
  | ui
  | answered (question : Question)
  deriving DecidableEq, Repr

abbrev Step := Option Question

def ask (q : Question) (next : DecisionTree Fact Step) : DecisionTree Fact Step :=
  .ask (.answered q) next (.leaf (some q))

def tree : DecisionTree Fact Step :=
  let design := ask .model (ask .order (ask .audit (.leaf none)))
  ask .journeys (ask .reuse (.ask .ui (ask .images design) design))

def ordered (p : DecisionTree.Trace Fact Step) : Bool :=
  let images := if p.lookup .ui == some true then [Question.images] else []
  let route := [.journeys, .reuse] ++ images ++ [.model, .order, .audit]
  p.result.all route.contains &&
    (route.takeWhile (some · != p.result)).all fun q => p.lookup (.answered q) == some true

theorem reachable : tree.unreachable = [] := by decide +kernel

theorem asked_in_order (read : Fact → Bool) : ordered (tree.run read) = true :=
  (tree.verified_iff ordered).mp (by decide +kernel) read

def Question.prompt : Question → String
  | .journeys => "Who uses the result, when and why? Record each story with its real starting item, steps, friction and desired experience through the visible outcome. Use the accepted design and actual data. Does any journey involve a graphical interface? Give the stories in order. Later answers use their numbers, starting at 1."
  | .reuse => "Which parts already exist? Search the owner's tools and repositories, platform facilities, maintained libraries and comparable products. Cite each candidate and its fit, what to reuse or omit, and what remains to own and why. Record sources for relevant observations and measurements."
  | .images => "Collect and inspect screenshots of comparable flows in premium iOS apps. Cite the app, screen, source and the image URL or relative image path in the research. Which visible detail serves this journey? State what to adopt or avoid and why."
  | .model => "Before code, inspect actual inputs and schemas. Identify the source and real types, boundaries, module responsibilities and ownership. Describe the smallest architecture and, for UI work, the screen skeleton that supports the first journey."
  | .order => "List features in delivery order. Link each to a story. Give the happy path and blockers seen with current data priority over tuning or rare cases. Classify by what the evidence shows. A failure on the current journey is a blocker even if it concerns speed or unusual data. Omit speculative chores. Account for every story."
  | .audit => "Quote each recorded requirement and scenario result, and each plan statement and acceptance check, as separate claims. Cite each source. Remove unsupported obligations. For a metric give the measured or published figure and comparable conditions."

abbrev Answers := List (Question × Json)

def next (answers : Answers) : Step :=
  tree.eval fun
    | .ui => get ((answers.lookup .journeys).getD .null) "surface" == .str "ui"
    | .answered q => (answers.lookup q).isSome

def required (s : Schema) : Schema :=
  .refine (.list s) fun a => if (rows a).isEmpty then some "Give at least one entry." else none

def immediate := ["prerequisite", "normal journey", "current blocker"]

def Question.schema (q : Question) (documents : List String) (stories : Nat) : Schema :=
  let excerpt := Schema.text "exact excerpt from the feature documents" fun s =>
    !blank s && documents.any (within s)
  let story := Schema.refine (.integer 1) fun n =>
    if n.getNat?.toOption.any (· ≤ stories) then none else some "Use a listed story number."
  let image := Schema.refine excerpt fun value =>
    let s := text value
    if s.startsWith "https://" || [".png", ".jpg", ".jpeg", ".webp", ".avif", ".heic"].any
        (fun ext => s.toLower.endsWith ext) then none else some "Cite an image URL or screenshot path."
  let row := Schema.record q.key true
  match q with
  | .journeys => row [need "surface" (among ["ui", "nonvisual"]), need "stories" (required
      (.record "story" true [need "name" excerpt, need "input" excerpt, need "steps" excerpt, need "outcome" excerpt]))]
  | .reuse => required (row [need "source" excerpt, need "decision" excerpt])
  | .images => required (row [need "story" story, need "app" excerpt, need "image" image, need "lesson" excerpt])
  | .model => row [need "sourceTypes" excerpt, need "ownership" excerpt, need "skeleton" excerpt]
  | .order => .refine (required (row [need "story" story, need "feature" excerpt,
      need "need" (among (immediate ++ ["tuning", "rare case"])), need "reason" excerpt])) fun a =>
    let items := rows a
    let urgent := fun item => immediate.contains (text (get item "need"))
    if !(Product.positions stories).all (fun i => items.any (fun item => get item "story" == toJson i)) then
      some "Each story needs a feature."
    else if (items.dropWhile urgent).any urgent then
      some "Finish the immediate journey before long-tail work."
    else none
  | .audit => required (.refine (row [need "claim" excerpt,
      need "kind" (among ["behaviour", "owner constraint", "measurement", "publication"]), need "citation" excerpt,
      Contract.preset "conditions" (.optional excerpt) .null]) fun item =>
        if ["measurement", "publication"].contains (text (get item "kind")) && get item "conditions" == .null then
          some "Give the conditions under which this figure was measured or published."
        else none)

def accept (documents : List String) (answers : Answers) (entry : Json) : Except String Answers := do
  let some q := next answers | throw "The audit is complete. Revise the earliest affected answer."
  let [(key, data)] := entries entry | throw "Supply one answer."
  unless key == q.key do throw s!"Answer {q.key} first."
  let stories := rows (get ((answers.lookup .journeys).getD .null) "stories")
  let value ← Contract.check (q.schema documents stories.length) data
  return answers ++ [(q, value)]

def prompt (answers : Answers) : String :=
  match next answers with
  | none => "Planning is complete. Request independent plan review."
  | some q =>
    let stories := rows (get ((answers.lookup .journeys).getD .null) "stories")
    let names := "\n".intercalate ((stories.zipIdx 1).map fun (s, i) => s!"{i}. {text (get s "name")}")
    let form := Json.mkObj [(q.key, Product.template (q.schema [] stories.length))]
    q.prompt ++ "\n" ++ names ++ "\nUse exact excerpts from the spec, plan, research, model or contracts for text fields.\n" ++ form.pretty

partial def statements : Json → List String
  | .str s => [s]
  | .obj o => o.toList.flatMap fun (_,v) => statements v
  | .arr a => a.toList.flatMap statements
  | _ => []

private def inspectPlan (run : String) (files : List (String × String)) (action : List String)
    (expected : List String) : IO String := do
  unless Product.valid run do Product.refused "Name the run by its ID."
  let path := Product.folder run / "planning.json"
  let saved ← if ← path.pathExists then Orchestrator.load path else pure Json.null
  let files := files.filter fun (name, _) =>
    name.endsWith ".json" && !["product.json", "review.json"].contains name
  let documents := (← files.mapM fun (_, value) => IO.ofExcept (Json.parse value)).flatMap statements ++ expected
  let submit := fun answers entry => do
    let fresh ← accept documents answers entry
    if next answers == some .audit then
      let claims := (rows (get entry "audit")).map fun item => text (get item "claim")
      for claim in expected do
        unless claims.contains claim do throw s!"Missing audit claim: {claim}"
    return fresh
  let planned := files.any fun (name, body) => ["design.json", "plan.json"].contains name && !blank body
  let digest ← Orchestrator.sha256 (Json.mkObj (files.map fun (name, body) => (name, .str body))).compress
  let mut answers : Answers := []
  let mut kept : List Json := []
  for entry in rows (get saved "answers") do
    if let ["revise", key] := action then
      if (next answers).any (·.key == key) then break
    if next answers == some .audit && (!planned || get saved "digest" != .str digest) then break
    match submit answers entry with
    | .error _ => break
    | .ok fresh =>
      answers := fresh
      kept := kept ++ [entry]
  match action with
  | ["check"] =>
    if (next answers).isSome then Product.refused s!"Run speckit-flow planning show {run}.\n{prompt answers}"
  | ["show"] => pure ()
  | ["answer"] | ["revise", _] =>
    if let ["revise", key] := action then
      unless (next answers).any (·.key == key) do Product.refused "Name a question already reached."
    else
      if next answers == some .audit && !planned then Product.refused "Write the plan before its audit."
      let entry ← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd))
      answers ← IO.ofExcept (submit answers entry)
      kept := kept ++ [entry]
    let saved := Json.mkObj [("answers", toJson kept), ("digest", .str digest)]
    IO.FS.writeFile path (saved.pretty ++ "\n")
  | _ => Product.refused "Use planning show, answer or revise."
  return prompt answers

namespace Evidence

inductive Page where
  | spec | tasks
  deriving DecidableEq, Repr, ToJson

def Page.key (page : Page) := text (toJson page)

def atReview (route phase : String) : Option Page :=
  if !["feature", "revise", "plan", "checklist", "tasks"].contains route then none
  else if phase == "spec" then some .spec
  else if phase == "analysis" then some .tasks
  else none

theorem analysis_only (phase : String) : atReview "analyze" phase = none := by
  simp [atReview]

theorem atReview_iff (route phase : String) (page : Page) :
    atReview route phase = some page ↔
      ["feature", "revise", "plan", "checklist", "tasks"].contains route = true ∧
        ((phase = "spec" ∧ .spec = page) ∨ (phase = "analysis" ∧ .tasks = page)) := by
  unfold atReview
  split <;> rename_i hr
  · simp_all
  · split <;> rename_i hp
    · simp_all <;> grind
    · split <;> simp_all <;> grind

inductive Point where
  | obligations | scenarios | slices | checks
  deriving DecidableEq, Repr, ToJson

def Point.key (p : Point) := text (toJson p)

def Page.order : Page → Point × Point
  | .spec => (.obligations, .scenarios)
  | .tasks => (.slices, .checks)

def next (page : Page) (answered : Point → Bool) : Option Point :=
  let (first, last) := page.order
  if !answered first then some first else if !answered last then some last else none

theorem complete_iff (page : Page) (answered : Point → Bool) :
    next page answered = none ↔ answered page.order.1 = true ∧ answered page.order.2 = true := by
  cases page <;> simp [next, Page.order] <;> grind

theorem first_before_last (page : Page) (answered : Point → Bool) (h : answered page.order.1 = false) :
    next page answered = some page.order.1 := by
  cases page <;> simp_all [next, Page.order]

def Point.prompt : Point → String
  | .obligations => "Which user outcomes must survive the design? Pair each requirement in spec.json with the exact passage that justifies it in the accepted design. Include existing behaviour the user needs to keep. Check for both omissions and invented restrictions."
  | .scenarios => "For every requirement above, what concrete starting state and action distinguish success from the old behaviour? Quote the observable result from spec.json. Use the requirement numbers shown."
  | .slices => "Group the task IDs by independently usable result. Which promised outcome in spec.json does each group deliver? Quote the prerequisite or ordering decision in plan.json that lets the first group work before later refinements."
  | .checks => "For each group, where can the user see that result? Quote the acceptance check in plan.json and the behaviour in the specification that it must demonstrate. Use the group numbers shown."

abbrev Files := List (String × String)

def excerpt (files : Files) (name : String) : Schema :=
  let values := ((files.lookup name).bind fun raw => (Json.parse raw).toOption).toList.flatMap statements
  .text s!"excerpt from {name}" fun s => !blank s && values.any (within s)

def missing (ids supplied : List String) : List String := ids.filter (!supplied.contains ·)

theorem covers (ids supplied : List String) (ok : missing ids supplied = []) :
    ∀ id ∈ ids, id ∈ supplied := by
  simpa [missing, List.filter_eq_nil_iff] using ok

def form (p : Point) (files : Files) (first : Json) : Except String Schema := do
  let spec := excerpt files "spec.json"
  let tasks := excerpt files "plan.json"
  let row := Schema.record p.key true
  match p with
  | .obligations =>
    let design := if (files.lookup "product.json").isSome then "product.json" else "spec.json"
    return required (row [need "source" (excerpt files design), need "requirement" spec])
  | .slices =>
    let plan ← Plan.parseText ((files.lookup "plan.json").getD "")
    let ids := plan.tasks.map (·.id)
    return .refine (required (row [need "tasks" (required (among ids)), need "outcome" spec, need "order" tasks])) fun data =>
      let given := (rows data).flatMap fun group => (rows (get group "tasks")).map text
      let absent := missing ids given
      if !absent.isEmpty then some ("Unassigned tasks: " ++ ", ".intercalate absent)
      else if given.eraseDups.length != given.length then some "Assign each task once."
      else none
  | .scenarios | .checks =>
    let numbered := (rows first).zipIdx 1
    let fields := if p == .scenarios then [need "start" spec, need "action" spec, need "result" spec]
      else [need "acceptance" tasks, need "behaviour" spec]
    return .refine (required (row (need "number" (.integer 1) :: fields))) fun data =>
      if (rows data).map (get · "number") == numbered.map (toJson ·.2) then none
      else some "Give one row for each number in order."

abbrev FilesJson := List (String × Json)

def inspect (page : Page) (run : String) (files : Files) (action : List String) : IO String := do
  unless Product.valid run do Product.refused "Name the run by its ID."
  let path := Product.folder run / (page.key ++ "-decisions.json")
  let stored ← if ← path.pathExists then Orchestrator.load path else pure Json.null
  let relevant := if page == .spec then ["product.json", "spec.json"] else ["spec.json", "design.json", "plan.json"]
  let mut sources := files.filter fun (name, _) => relevant.contains name
  if (files.lookup "spec.json").isNone then
    if let some raw := files.lookup "plan.json" then
      let plan ← IO.ofExcept (Plan.parseText raw)
      sources := ("spec.json", (toJson plan.requirements).compress) :: sources
  let digest ← Orchestrator.sha256 (Json.mkObj (sources.map fun (name, body) => (name, .str body))).compress
  let (first, last) := page.order
  let command := "speckit-flow planning " ++ page.key
  let mut answers := []
  for p in [first, last] do
    if action == ["revise", p.key] || (p == last && get stored "digest" != .str digest) then break
    let schema ← IO.ofExcept (form p sources (get stored first.key))
    let .ok value := Contract.check schema (get stored p.key) | break
    answers := answers ++ [(p.key, value)]
  let pending := fun (a : FilesJson) => next page fun p => (a.lookup p.key).isSome
  let question : FilesJson → Point → IO String := fun a p => do
    let earlier := (a.lookup first.key).getD .null
    let schema ← IO.ofExcept (form p sources earlier)
    let numbers := (rows earlier).zipIdx 1 |>.map fun (r, i) => s!"{i}. {r.compress}"
    let template := Json.mkObj [(p.key, Product.template schema)]
    return "\n".intercalate ([p.prompt] ++ numbers ++ [s!"Supply exact excerpts to {command} answer {run} on stdin.", template.pretty])
  match action with
  | ["show"] => pure ()
  | ["check"] =>
    if let some p := pending answers then Product.refused s!"Run {command} show {run}.\n{← question answers p}"
  | ["answer"] | ["revise", _] =>
    let some p := pending answers | Product.refused "This stage is complete. Revise a named answer."
    if let ["revise", key] := action then
      unless key == p.key do Product.refused s!"Answer {p.key} first."
    else
      let entry ← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd))
      let [(key, data)] := entries entry | Product.refused "Give one answer."
      unless key == p.key do Product.refused s!"Answer {p.key} first."
      let schema ← IO.ofExcept (form p sources ((answers.lookup first.key).getD .null))
      let value ← IO.ofExcept (Contract.check schema data)
      answers := answers ++ [(key, value)]
    IO.FS.writeFile path ((Json.mkObj (("digest", .str digest) :: answers)).pretty ++ "\n")
  | _ => Product.refused s!"Use {command} show, answer or revise."
  if let some p := pending answers then return ← question answers p
  return "The evidence is complete. Request independent review."

end Evidence

/-- Recheck the same declared obligations at submission, replay and independent review. -/
def inspect (run : String) (files : List (String × String)) (action : List String)
    (route : String) : IO String := do
  unless Product.valid run do Product.refused "Name the run by its ID."
  let path := Product.folder run / "spec-decisions.json"
  let mut expected := []
  if (Evidence.atReview route "spec").isSome || (← path.pathExists) then
    discard <| Evidence.inspect .spec run files ["check"]
    let spec ← Orchestrator.load path
    expected := (rows (get spec "obligations")).map (fun r => text (get r "requirement")) ++
      (rows (get spec "scenarios")).map (fun r => text (get r "result"))
  if let some raw := files.lookup "plan.json" then
    let plan ← IO.ofExcept (Plan.parseText raw)
    expected := expected ++ plan.requirements.flatMap fun r => [r.statement, r.acceptance]
  inspectPlan run files action expected

end OpenMath.Planning
