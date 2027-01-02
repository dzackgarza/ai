import Author

/-!
The breaches of the laws in a workflow, computed from what its gates declare. `breaches.tsv` lists
those that exist. The list is compared with an earlier one in both directions. A breach that the
earlier list does not hold fails the build. So does a row that is gone although the workflow does
nothing else than before: the author of a workflow declares its gates, and a new label repairs nothing.
-/

namespace OpenMath.Laws

open Lean (Json)

structure Row where
  law : String
  workflow : String
  /-- Empty where the workflow as a whole breaks the law. -/
  gate : String
  /-- The result, the file or the review that is concerned. -/
  detail : String
  /-- The law is broken. Otherwise only the author says that it is kept, and nobody has judged that. -/
  broken : Bool
  /-- The step that is said to keep the law, where one is named. -/
  step : String := ""
  deriving DecidableEq, Repr, Lean.ToJson

def Row.text (r : Row) : String :=
  "\t".intercalate [r.law, r.workflow, r.gate, r.detail, if r.broken then "breach" else "unjudged", r.step]

/-- A list from before the states were added holds breaches only. -/
def Row.read (line : String) : Option Row :=
  match line.splitOn "\t" with
  | [law, workflow, gate, detail] => some ⟨law, workflow, gate, detail, true, ""⟩
  | [law, workflow, gate, detail, state, step] => some ⟨law, workflow, gate, detail, state == "breach", step⟩
  | _ => none

def Row.currentRecord (r : Row) : Row :=
  if r.law != "L18" then r else
    {r with detail := match r.detail with
    | "commit-message.txt" => "commit-message.json"
    | "commit-paths.txt" => "commit-paths.json"
    | "commits.txt" => "commits.json"
    | "completion.txt" => "completion.json"
    | "too-large-TASKS.md" => "too-large-TASKS.json"
    | "too-large-unit.md" => "too-large-unit.json"
    | "request.md" => "request.jsonl"
    | "recovery.md" => "recovery.json"
    | "work.md" => "work.json"
    | "drive.md" => "drive.json"
    | "stores.md" => "stores.json"
    | "attempts.md" => "attempts.json"
    | "falsification.md" => "falsification.json"
    | "scout.md" => "scout.json"
    | "product-design.md" => "product.json"
    | "decomposition.md" => "decomposition.json"
    | name => name}

theorem Row.sameObligation (r : Row) :
    r.currentRecord.law = r.law ∧ r.currentRecord.workflow = r.workflow ∧
    r.currentRecord.gate = r.gate ∧ r.currentRecord.broken = r.broken ∧
    r.currentRecord.step = r.step := by
  unfold currentRecord
  split <;> simp

def gates (w : Workflow) : List (String × Conduct) :=
  w.nodes.filterMap fun s => match s with
    | .gate id g => some (id, g.conduct)
    | _ => none

/-- Files that a brief uses and that no brief has an agent write. Who writes them is only declared. -/
def unwritten (w : Workflow) (c : Conduct) : List String :=
  let written := (gates w).flatMap (·.2.writes)
  c.uses.filter (!written.contains ·)

/-- The row of a workflow whose work nobody but its author looks at. -/
def alone (workflow : String) : Row :=
  ⟨s!"L{Law.notOwnJudge.number}", workflow, "", "nobody else reviews the work", true, ""⟩

def found (w : Workflow) : List Row :=
  Law.all.flatMap fun law =>
    let name := s!"L{law.number}"
    (if law = .notOwnJudge && unreviewed ((gates w).map (·.2)) then [alone w.id] else [])
    ++ (gates w).flatMap fun (id, conduct) =>
      (conduct.breaches law).map (⟨name, w.id, id, ·, true, ""⟩)
      ++ (conduct.unjudged law).map (fun (detail, step) => ⟨name, w.id, id, detail, false, step⟩)
      ++ if law = .onlyClerkWrites then (unwritten w conduct).map (⟨name, w.id, id, ·, false, ""⟩) else []

def brokenAt (w : Workflow) (gate : String) (laws : List String) : List Row :=
  (found w).filter fun row => row.gate == gate && row.broken && laws.contains row.law

theorem mem_brokenAt {w : Workflow} {gate : String} {laws : List String} {r : Row} :
    r ∈ brokenAt w gate laws ↔
      r ∈ found w ∧ r.gate = gate ∧ r.broken = true ∧ r.law ∈ laws := by
  simp [brokenAt, and_assoc]

def header : String := "law\tworkflow\tgate\tdetail\tstate\tstep"

/-- The text of the list. -/
def listing (found : List Row) : String := "\n".intercalate (header :: found.map Row.text) ++ "\n"

/-- The laws that only a review can keep or break. Their rows name the review and no result. -/
def reviewLaws : List String :=
  [Law.separateReviewer, .ownExamination, .noBackChannel, .everyAttempt, .standardFirst, .exactScope].map
    fun law => s!"L{law.number}"

/-- The first review of a workflow whose work nobody else looked at before. What it still lacks weighs
less than the review that was missing, so it must not cost more to add it than to stay without one. -/
def firstReview (now before : List Row) (r : Row) : Bool :=
  reviewLaws.contains r.law && before.contains (alone r.workflow) && !now.contains (alone r.workflow)

/-- The breaches that no earlier list holds, in workflows whose text changed since. A breach in a
workflow that reads as before existed all the time and was declared wrongly: to add it must not cost
more than to leave it out. -/
def fresh (now before : List Row) (changed : String → Bool) : List Row :=
  now.filter fun r => r.broken && !before.contains r && changed r.workflow && !firstReview now before r

/-- The steps of another workflow that a review relies on and that the workflow does not have. -/
def missing (all : List Workflow) : List String :=
  all.flatMap fun w => (gates w).flatMap fun (id, c) =>
    (c.review.bind (·.examined)).toList.filterMap fun step => match step.splitOn "/" with
      | [workflow, inner] =>
        if all.any fun other => other.id == workflow && (other.nodes.map Instruction.id).contains inner then none
        else some s!"{w.id}/{id} relies on {step}, which does not exist"
      | _ => none

/-- While no list refuses a workflow, each breach in a workflow that changed was there before, or it
says what the first review of that workflow still lacks and the graver row is gone. -/
theorem no_new_breach {now before : List Row} {changed : String → Bool}
    (ok : fresh now before changed = []) {r : Row} (mem : r ∈ now) (broken : r.broken = true)
    (moved : changed r.workflow = true) :
    r ∈ before ∨ (r.law ∈ reviewLaws ∧ alone r.workflow ∈ before ∧ alone r.workflow ∉ now) := by
  have held := List.filter_eq_nil_iff.mp ok r mem
  by_cases old : r ∈ before
  · exact .inl old
  · right
    simpa [firstReview, moved, broken, old, and_assoc] using held

/-! ## Rows that are gone -/

/-- What a workflow does, read from its published text, without the prose. -/
structure Reading where
  code : Code
  /-- Each command by its step. -/
  runs : List (String × String)
  briefs : List (String × String)
  options : List (String × List String)

mutual
  partial def codeOf (step : Json) : Except String Code := do
    let id := Wire.text (Wire.get step "id")
    let guard := fun (_ : Unit) => parseGuard (Wire.text (Wire.get step "condition"))
    match Wire.text (Wire.get step "type") with
    | "gate" => match ((Wire.rows (Wire.get step "options")).map Wire.text).filter (· != "reject") with
      | first :: rest => return .gate id first rest
      | [] => throw s!"{id} has no results"
    | "shell" =>
      let run := Wire.text (Wire.get step "run")
      return if run.startsWith "printf " && run.trimAscii.endsWith ">&2; exit 1" then .halt id
        else .shell id (Wire.truthy (Wire.get step "strict"))
    | "if" => return .branch id (← guard ()) (← codesOf (Wire.get step "then")) (← codesOf (Wire.get step "else"))
    | "do-while" =>
      let most := ((Wire.get step "max_iterations").getNat?).toOption.getD 1
      return .loop id (← guard ()) (most - 1) (← codesOf (Wire.get step "steps"))
    | kind => throw s!"{id} has the unknown type {kind}"

  partial def codesOf (steps : Json) : Except String Code := do
    return (← (Wire.rows steps).mapM codeOf).foldr .seq .skip
end

partial def stepsOf (steps : Json) : List Json :=
  (Wire.rows steps).flatMap fun step =>
    step :: ["then", "else", "steps"].flatMap fun part => stepsOf (Wire.get step part)

def Reading.of (document : Json) : Except String Reading := do
  let steps := Wire.get document "steps"
  let gather := fun {α : Type} (kind : String) (value : Json → α) =>
    ((stepsOf steps).filter fun step => Wire.text (Wire.get step "type") == kind).map fun step =>
      (Wire.text (Wire.get step "id"), value step)
  return {
    code := ← codesOf steps
    runs := gather "shell" fun step => Wire.text (Wire.get step "run")
    briefs := gather "gate" fun step => Wire.text (Wire.get step "message")
    options := gather "gate" fun step => (Wire.rows (Wire.get step "options")).map Wire.text }

/-- The step is new, or runs another command than before. For a step of another workflow: the brief of
the gate starts that workflow now and did not do so before. -/
def renewed (before after : Reading) (gate step : String) : Bool :=
  match step.splitOn "/" with
  | [workflow, _] =>
    let starts := fun (r : Reading) =>
      ((r.briefs.lookup gate).getD "").contains (Brief.start "" workflow "").message
    starts after && !starts before
  | _ => after.runs.lookup step != before.runs.lookup step

/-- Why a row may be gone. Each reason is read from the text of the two workflows, and none from the
declaration alone:
- the gate or the result no longer exists, or the brief no longer names the file;
- a step that is new, that changed, or that did not run after the result before, now stands behind it;
- the clerk now takes a form there;
- for a missing "not done": the gate offers a result for it that it did not offer before;
- for a review or a whole workflow: the steps changed or the clerk now takes the reviewer's form, and
  what is said of it now is listed itself. -/
def repaired (before after : Reading) (w : Workflow) (now : List Row) (gone : Row) : Bool :=
  let same := now.filter fun r => r.gate == gone.gate && r.detail == gone.detail
  let options := fun (r : Reading) => (r.options.lookup gone.gate).getD []
  let moved := before.code.ids != after.code.ids || before.runs != after.runs
  let shown := fun (choice : String) => now.any fun r => !r.broken && r.gate == gone.gate
    && r.detail == choice && !r.step.isEmpty
    && (renewed before after gone.gate r.step || !before.code.shows gone.gate choice r.step)
  match (gates w).lookup gone.gate with
  | none => if gone.gate.isEmpty then moved else (after.options.lookup gone.gate).isNone
  | some conduct =>
    let filed := fun (choice : String) => conduct.outcomes.any fun o =>
      o.choice == choice && o.basis matches .filed _
    if reviewLaws.contains gone.law then
      let brief := fun (r : Reading) => (r.briefs.lookup gone.gate).getD ""
      let entered := conduct.outcomes.any fun o => match o.basis with
        | .filed form => (brief after).contains form.id && !(brief before).contains form.id
        | _ => false
      same.any fun r => r.law == gone.law
        && (r.broken || entered || if r.step.isEmpty then moved else renewed before after gone.gate r.step)
    else if (options before).contains gone.detail then
      !(options after).contains gone.detail
        || (!gone.broken && same.any (·.broken))
        || shown gone.detail || filed gone.detail
        || (gone.law == s!"L{Law.failureCheap.number}" && conduct.outcomes.any fun o =>
          o.act == .setback && !(options before).contains o.choice)
    else
      let names := fun (r : Reading) =>
        (recordFiles ((r.briefs.lookup gone.gate).getD "")).contains gone.detail
      let owned := now.any fun r => r.broken && r.law == gone.law && r.detail == gone.detail
      if names before then !names after || (!gone.broken && owned)
      else (options after).any fun choice => shown choice || filed choice

/-- The rows of an earlier list that are gone without a reason in the workflow. The first component
finds a workflow by its name, with its text then and now. A workflow that is gone takes its rows along. -/
def vanished (workflow : String → Option (Workflow × Reading × Reading)) (now before : List Row) :
    List Row :=
  before.filter fun r => !now.contains r && match workflow r.workflow with
    | none => false
    | some (w, was, is) => !repaired was is w (now.filter (·.workflow == r.workflow)) r

/-- While no list is refused, a row leaves it only for a reason in the text of the workflow. -/
theorem no_silent_repair {workflow : String → Option (Workflow × Reading × Reading)}
    {now before : List Row} (ok : vanished workflow now before = []) {r : Row} (mem : r ∈ before)
    {w : Workflow} {was is : Reading} (kept : workflow r.workflow = some (w, was, is)) :
    r ∈ now ∨ repaired was is w (now.filter (·.workflow == r.workflow)) r = true := by
  have := List.filter_eq_nil_iff.mp ok r mem
  by_cases listed : r ∈ now
  · exact .inl listed
  · exact .inr (by simpa [kept, listed] using this)

end OpenMath.Laws
