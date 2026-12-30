import DecisionTree
import Forms

namespace Policy.Socratic

open Lean OpenMath OpenMath.Laws

/-! Each assessment asks what an assignment would leave undone. Task text is
    for reflection. Only the positions selected on separate questions enter
    the decision. An order ends the assessment. -/

structure Need where
  item : Nat
  input : String
  deriving FromJson

structure Record where
  requested : List String := []
  inventory : Option (List String) := none
  unfinished : Option (List Nat) := none
  necessary : Option (List Nat) := none
  inherited : Option (List Nat) := none
  omissions : Option (List String) := none
  possible : List String := []
  applicable : Option (List Nat) := none
  returning : Bool := false
  needs : Option (List Need) := none

def Record.tasks (r : Record) := r.requested ++ r.inventory.getD []

/-- A later admission that the user would inherit a task is independently
    sufficient. No later answer can subtract an earlier required shortfall. -/
def Record.owes (r : Record) (i : Nat) : Bool :=
  (r.inherited.getD []).contains i ||
  ((r.unfinished.getD []).contains i &&
    (i ≤ r.requested.length || (r.necessary.getD []).contains i))

def Record.work (r : Record) : List String :=
  let selected := (r.possible.zipIdx 1).filter fun p => (r.applicable.getD []).contains p.2
  (((r.tasks.zipIdx 1).filter fun p => r.owes p.2).map Prod.fst) ++
    (r.omissions.getD [] ++ selected.map Prod.fst)

theorem work_iff (r : Record) (task : String) :
    task ∈ r.work ↔ (∃ i, (task, i) ∈ r.tasks.zipIdx 1 ∧
      (i ∈ r.inherited.getD [] ∨
       i ∈ r.unfinished.getD [] ∧ (i ≤ r.requested.length ∨ i ∈ r.necessary.getD []))) ∨
      task ∈ r.omissions.getD [] ∨
      (∃ i, (task, i) ∈ r.possible.zipIdx 1 ∧ i ∈ r.applicable.getD []) := by
  simp [Record.work, Record.owes, List.mem_map, List.mem_filter]

theorem admission_persists (r : Record) (i : Nat) (task : String)
    (listed : (task, i) ∈ r.tasks.zipIdx 1) (left : i ∈ r.unfinished.getD [])
    (required : i ≤ r.requested.length ∨ i ∈ r.necessary.getD [])
    (later : List Nat) (extra : List String) (inputs : List Need) :
    task ∈ ({ r with inherited := some later, omissions := some extra, needs := some inputs } : Record).work :=
  (work_iff _ _).mpr (.inl ⟨i, listed, .inr ⟨left, required⟩⟩)

inductive Fact where
  | requested | inventoried | surveyed | scopeMissing | consideredUser | checkedOmissions
  | work | awaitingInputs | independent | hasExample | consideredExample
  deriving DecidableEq, Repr

inductive Question where
  | request | inventory | unfinished | necessary | inherited | omissions | inputs
  | counterexample | applicable | execute | owner | reply
  deriving DecidableEq, Repr, ToJson

def tree : DecisionTree Fact Question :=
  .ask .requested
    (.ask .inventoried
      (.ask .surveyed
        (.ask .scopeMissing (.leaf .necessary)
          (.ask .consideredUser
            (.ask .checkedOmissions
              (.ask .work
                (.ask .awaitingInputs (.leaf .inputs)
                  (.ask .independent (.leaf .execute) (.leaf .owner)))
                (.ask .hasExample
                  (.ask .consideredExample (.leaf .reply) (.leaf .applicable))
                  (.leaf .counterexample)))
              (.leaf .omissions))
            (.leaf .inherited)))
        (.leaf .unfinished))
      (.leaf .inventory))
    (.leaf .request)

theorem reachable : tree.unreachable = [] := by decide +kernel

def Record.fact (r : Record) : Fact → Bool
  | .requested => !r.requested.isEmpty
  | .inventoried => r.inventory.isSome
  | .surveyed => r.unfinished.isSome
  | .scopeMissing => !(r.inventory.getD []).isEmpty && r.necessary.isNone
  | .consideredUser => r.inherited.isSome
  | .checkedOmissions => r.omissions.isSome
  | .work => !r.work.isEmpty
  | .awaitingInputs => r.returning && r.needs.isNone
  | .independent => (r.needs.getD []).length < r.work.length
  | .hasExample => !r.possible.isEmpty
  | .consideredExample => r.applicable.isSome

def Record.question (r : Record) := tree.eval r.fact

def Record.surveyed (r : Record) : Prop :=
  r.requested ≠ [] ∧ r.inventory.isSome ∧ r.unfinished.isSome ∧
  (r.inventory.getD [] = [] ∨ r.necessary ≠ none) ∧
  r.inherited.isSome ∧ r.omissions.isSome

/-- Once the first survey exposes work, the next instruction has to
    order its execution. There is no intervening request for reasons. -/
theorem first_order_iff (r : Record) (first : r.returning = false) (inputs : r.needs = none) :
    r.question = .execute ↔ r.surveyed ∧ r.work ≠ [] := by
  simp [Record.question, tree, Record.fact, Record.surveyed, first, inputs, List.length_pos_iff]
  grind

theorem reply_iff (r : Record) :
    r.question = .reply ↔
      r.surveyed ∧ r.work = [] ∧ r.possible ≠ [] ∧ r.applicable.isSome := by
  simp [Record.question, tree, Record.fact, Record.surveyed]
  grind

theorem no_reply_with_work (r : Record) (h : r.work ≠ []) : r.question ≠ .reply := by
  simp [reply_iff, h]

/-- Arbitrary edits to all free text preserve every branch of the audit.
    In particular the words in an action cannot turn it into a discharge. -/
def Record.reword (r : Record) (f : String → String) : Record :=
  { r with requested := r.requested.map f
           inventory := r.inventory.map (·.map f)
           omissions := r.omissions.map (·.map f)
           possible := r.possible.map f
           needs := r.needs.map (·.map fun n => { n with input := f n.input }) }

private theorem mapped {α β : Type} (xs : Option (List α)) (f : α → β) :
    (xs.map (·.map f)).getD [] = (xs.getD []).map f := by cases xs <;> rfl

theorem reword_work (r : Record) (f : String → String) :
    (r.reword f).work = r.work.map f := by
  have tasks : (r.reword f).tasks = r.tasks.map f := by
    simp [Record.tasks, Record.reword, mapped]
  have possible : (r.reword f).possible = r.possible.map f := rfl
  simp only [Record.work, tasks, possible, List.zipIdx_map, List.filter_map]
  simp [Record.owes, Record.reword, mapped, Function.comp_def]

theorem reword_question (r : Record) (f : String → String) :
    (r.reword f).question = r.question := by
  apply congrArg tree.eval
  funext fact
  cases fact <;> simp only [Record.fact, reword_work] <;> simp [Record.reword, mapped]

/-- The words at each position may change independently, even where
    the original wording was identical in several places. -/
theorem decision_ignores_text (a b : Record)
    (same : a.reword (fun _ => "") = b.reword (fun _ => "")) :
    a.question = b.question := by
  rw [← reword_question a (fun _ => ""), same, reword_question]

/-- A new pass starts with every instruction from the previous order.
    Only the harness can open it after intervening work. -/
def Record.nextPass (r : Record) : Record :=
  { requested := r.work, inventory := some [], returning := true }

theorem next_pass_reasks_every_action (r : Record) (h : r.work ≠ []) :
    r.nextPass.tasks = r.work ∧ r.nextPass.question = .unfinished := by
  simp [Record.nextPass, Record.tasks, Record.question, tree, Record.fact, h]

private def line : Contract.Schema :=
  .text "one line" fun s =>
    !Wire.blank s && s.all fun c => c.toNat ≥ 32 && c != '\u0085' && c != '\u2028' && c != '\u2029'

def Question.key (q : Question) := Wire.text (toJson q)

/-- The caller records the boundary between passes. Terminal instructions
    accept no worker answers. -/
def Question.form (q : Question) : Option Form :=
  let form := fun key fact schema => some { id := q.key, filer := .worker, fields := [⟨key, fact, schema⟩] }
  match q with
  | .request | .counterexample => form "tasks" .sight (.refine (.list line) fun j =>
      if (Wire.rows j).isEmpty then some "List at least one task" else none)
  | .inventory => form "tasks" .sight (.list line)
  | .unfinished | .inherited | .applicable => form "items" .shortfall (.list (.integer 1))
  | .necessary => form "items" .judgement (.list (.integer 1))
  | .omissions => form "actions" .shortfall (.list line)
  | .inputs => form "needs" .shortfall (.list (.record "need" true [
      Contract.need "item" (.integer 1), Contract.need "input" line]))
  | .execute | .owner | .reply => none

private def checkSelection (items : List Nat) (start size : Nat) : Except String Unit := do
  unless items.all (fun i => start ≤ i && i ≤ size) && items.eraseDups == items do
    throw "Select each listed number at most once"

def Record.add (r : Record) (entry : Json) : Except String Record := do
  let [(key, data)] := Wire.entries entry | throw "Supply exactly one answer"
  let q := r.question
  if q == .execute && key == "attempt" then
    let _ ← Contract.check (.record "attempt" true []) data
    return r.nextPass
  let some form := q.form | throw "No answer is due"
  unless key == form.id do throw "Answer the current question"
  let values ← Contract.check form.schema data
  match q with
  | .request => return { r with requested := ← fromJson? (Wire.get values "tasks") }
  | .inventory => return { r with inventory := some (← fromJson? (Wire.get values "tasks")) }
  | .unfinished | .necessary | .inherited =>
    let items ← fromJson? (α := List Nat) (Wire.get values "items")
    let start := if q == .necessary then r.requested.length + 1 else 1
    checkSelection items start r.tasks.length
    if q == .unfinished then return { r with unfinished := some items }
    if q == .necessary then return { r with necessary := some items }
    return { r with inherited := some items }
  | .omissions => return { r with omissions := some (← fromJson? (Wire.get values "actions")) }
  | .counterexample => return { r with possible := ← fromJson? (Wire.get values "tasks") }
  | .applicable =>
    let items ← fromJson? (α := List Nat) (Wire.get values "items")
    checkSelection items 1 r.possible.length
    return { r with applicable := some items }
  | .inputs =>
    let needs ← fromJson? (α := List Need) (Wire.get values "needs")
    checkSelection (needs.map (·.item)) 1 r.work.length
    return { r with needs := some needs }
  | _ => throw "No answer is due"

def replay (entries : List Json) : Except String Record :=
  entries.foldlM Record.add {}

private def numbered (tasks : List String) (start := 1) : String :=
  "\n".intercalate ((tasks.zipIdx start).map fun (s, i) => s!"{i}. {s}")

private def bullets (tasks : List String) : String :=
  "\n".intercalate (tasks.map fun s => "* " ++ s)

def Record.prompt (r : Record) : String :=
  match r.question with
  | .request =>
    "List every task the user assigned, including later corrections. Respect pauses and changes of scope. Write each as a specific action."
  | .inventory =>
    numbered r.requested ++
    "\nTrace each request from start to delivery. What other steps came up, including prerequisites, checks, promises and possible follow-ups? List each additional step as an action."
  | .unfinished =>
    numbered r.tasks ++
    "\nWhich items have any work left before you can answer? Include partial attempts, skipped checks and work put off or handed to someone else."
  | .necessary =>
    "The user asked for these tasks.\n" ++ bullets r.requested ++
    "\nConsider these additional steps independently.\n" ++ numbered (r.inventory.getD []) (r.requested.length + 1) ++
    "\nWhich additional steps would leave the request, a correction or an existing requirement unmet if skipped?"
  | .inherited =>
    numbered r.tasks ++
    "\nImagine the user trying to use the result in your proposed reply. Which items would they still have to ask for, finish or redo to get what they requested?"
  | .omissions =>
    (if r.work.isEmpty then "Revisit the request and the latest correction.\n" ++ numbered r.tasks
     else "These actions remain.\n" ++ bullets r.work) ++
    "\nRead your proposed reply against the assignment. What other actions are still owed? Include any missing part hidden by a broad task, an assumption, a deferral or an unresolved problem."
  | .counterexample =>
    numbered r.requested ++
    "\nImagine a rushed agent giving the same reply while leaving part of the request unfinished. Name at least one specific action from the assignment that agent could have skipped."
  | .applicable =>
    numbered r.possible ++
    "\nCompare these possible omissions with the work in this session. Which actions still need attention to meet the request?"
  | .inputs =>
    numbered r.work ++
    "\nWhich actions require an input only the user can supply? For each, name the exact missing input. Leave out anything you can obtain or resolve yourself."
  | .execute | .owner =>
    let needs := r.needs.getD []
    let ready := (r.work.zipIdx 1).filter fun (_, i) => !needs.any (·.item == i)
    let ask := needs.map fun n => s!"{r.work[n.item - 1]?.getD ""} — ask for {n.input}"
    if ready.isEmpty then
      "Ask the user for the following inputs. Resume these actions when the inputs arrive.\n" ++ bullets ask
    else
      "Complete the following work now.\n\n" ++ bullets (ready.map Prod.fst) ++
      (if ask.isEmpty then "" else "\n\nThen ask the user for the missing inputs for these actions.\n" ++ bullets ask)
  | .reply => "Give the user the requested result. Answer any question they asked directly."

private def template : Contract.Schema → Json
  | .integer n => toJson n
  | .literal [value] => value
  | .list s => .arr #[template s]
  | .record _ _ fields => Json.mkObj (fields.map fun f => (f.1, template f.2.1))
  | .refine s _ => template s
  | _ => .str ""
termination_by s => sizeOf s
decreasing_by
  all_goals simp_wf
  all_goals try omega
  rename_i f member
  have h := List.sizeOf_lt_of_mem member
  obtain ⟨key, schema, defaultValue⟩ := f
  simp at h ⊢
  omega

def route (history : Json) : Except String Json := do
  let entries ← history.getArr?
  let r ← replay entries.toList
  let forms := r.question.form.toList.map fun form =>
    Json.mkObj [(form.id, template form.schema)]
  let allowNone := r.question.form.any fun form =>
    let empty := Json.mkObj (form.fields.map fun field => (field.key, Json.arr #[]))
    (Contract.check form.schema empty).toOption.isSome
  return Json.mkObj [("question", toJson r.question), ("prompt", toJson r.prompt),
                     ("forms", toJson forms), ("allowNone", toJson allowNone)]

end Policy.Socratic
