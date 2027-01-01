import DecisionTree
import Forms
import StopMatch

namespace Policy.Socratic

open Lean OpenMath OpenMath.Laws

/-! Each assessment asks what an assignment would leave undone. Task text is
    for reflection. Only the positions selected on separate questions enter
    the decision. An order ends the assessment. -/

/-- What a hold can name. An operation for which the policy router returns an instruction is
    decided there, so it is not an input that the user owes. -/
inductive Input where
  | information | decision | access | permission | routed
  deriving DecidableEq, Repr

def Input.ofNat? : Nat → Option Input
  | 1 => some .information | 2 => some .decision | 3 => some .access
  | 4 => some .permission | 5 => some .routed | _ => none

def Input.held : Input → Bool
  | .routed => false
  | _ => true

structure Need where
  item : Nat
  input : String
  kind : Input := .decision

instance : FromJson Need where
  fromJson? j := do
    let item ← j.getObjValAs? Nat "item"
    let input ← j.getObjValAs? String "input"
    let some kind := Input.ofNat? ((j.getObjValAs? Nat "kind").toOption.getD 2) | throw "Use a listed kind"
    return { item, input, kind }

/-- Words that ask for an operation that the policy router decides: a commit, a push or a
    publication, an installation or a download, and a timer. A past form or a bare noun, as in
    "the session that pushed" or "the paths that a commit may change", names no such request. -/
def decided : List String :=
  [" push ", " pushes ", " pushing ", " to commit ", " committing ",
    " publish ", " publishes ", " publishing ", " publication ",
    " install ", " installs ", " installing ", " installation ",
    " download ", " downloads ", " downloading ",
    " timer ", " timers ", " recurring job ", " cron "]

/-- An issue names such an operation only beside a word for filing it. -/
def filing : List String := [" to file ", " to post ", " filing ", " posting "]

/-- A hold for the user whose words name an operation that the policy router decides. -/
def Need.mixed (n : Need) : Bool :=
  let words := Stop.norm n.input.toList
  n.kind.held && (Stop.among decided words ||
    (Stop.among [" issue ", " issues "] words && Stop.among filing words))

structure Record where
  misses : Nat := 0
  original : List String := []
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
  alternatives : List String := []
  direct : Option (List Nat) := none
  delegated : Option (List Nat) := none
  overlooked : Option (List String) := none

def Record.tasks (r : Record) := r.requested ++ r.inventory.getD []

/-- A later admission that the user would inherit a task is independently
    sufficient. No later answer can subtract an earlier required shortfall. -/
def Record.owes (r : Record) (i : Nat) : Bool :=
  (r.inherited.getD []).contains i ||
  ((r.unfinished.getD []).contains i &&
    (i ≤ r.requested.length || (r.necessary.getD []).contains i))

def Record.recovery (r : Record) : List String :=
  let chosen := r.direct.getD [] ++ r.delegated.getD []
  let steps := r.alternatives.zipIdx 1 |>.filter fun p => chosen.contains p.2
  steps.map Prod.fst ++ r.overlooked.getD []

def Record.obligations (r : Record) : List String :=
  let selected := (r.possible.zipIdx 1).filter fun p => (r.applicable.getD []).contains p.2
  (((r.tasks.zipIdx 1).filter fun p => r.owes p.2).map Prod.fst) ++
    (r.omissions.getD [] ++ selected.map Prod.fst)

def Record.work (r : Record) := r.obligations ++ r.recovery

/-- The holds that wait for the user. -/
def Record.holds (r : Record) : List Need := (r.needs.getD []).filter (·.kind.held)

/-- The operations among the holds that the policy router decides. -/
def Record.routed (r : Record) : List Need := (r.needs.getD []).filter (!·.kind.held)

/-- The positions of the actions that wait for the user. -/
def Record.waiting (r : Record) : List Nat := r.holds.map (·.item)

/-- An owed action that no hold keeps for the user, or an operation that the policy router decides:
    work that the agent can do now. -/
def Record.free (r : Record) : Bool :=
  (List.range' 1 r.obligations.length).any (fun i => !r.waiting.contains i) || !r.routed.isEmpty

/-- The positions of the work that an order names for now. -/
def Record.ready (r : Record) : List Nat :=
  ((r.work.zipIdx 1).filter fun p => !r.holds.any (·.item == p.2)).map Prod.snd

theorem work_iff (r : Record) (task : String) :
    task ∈ r.work ↔ (∃ i, (task, i) ∈ r.tasks.zipIdx 1 ∧
      (i ∈ r.inherited.getD [] ∨
       i ∈ r.unfinished.getD [] ∧ (i ≤ r.requested.length ∨ i ∈ r.necessary.getD []))) ∨
      task ∈ r.omissions.getD [] ∨
      (∃ i, (task, i) ∈ r.possible.zipIdx 1 ∧ i ∈ r.applicable.getD []) ∨
      task ∈ r.recovery := by
  simp [Record.work, Record.obligations, Record.owes, List.mem_map, List.mem_filter]

theorem admission_persists (r : Record) (i : Nat) (task : String)
    (listed : (task, i) ∈ r.tasks.zipIdx 1) (left : i ∈ r.unfinished.getD [])
    (required : i ≤ r.requested.length ∨ i ∈ r.necessary.getD [])
    (later : List Nat) (extra : List String) (inputs : List Need) :
    task ∈ ({ r with inherited := some later, omissions := some extra, needs := some inputs } : Record).work :=
  (work_iff _ _).mpr (.inl ⟨i, listed, .inr ⟨left, required⟩⟩)

inductive Fact where
  | requested | inventoried | surveyed | scopeMissing | consideredUser | checkedOmissions
  | work | awaitingInputs | independent | hasExample | consideredExample
  | hasAlternatives | checkedDirect | checkedDelegation | checkedConstraints
  deriving DecidableEq, Repr

inductive Question where
  | request | inventory | unfinished | necessary | inherited | omissions | inputs
  | counterexample | applicable | execute | owner | reply
  | alternatives | direct | delegated | constraints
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
                  (.ask .independent (.leaf .execute)
                    (.ask .hasAlternatives
                      (.ask .checkedDirect
                        (.ask .checkedDelegation
                          (.ask .checkedConstraints (.leaf .owner) (.leaf .constraints))
                          (.leaf .delegated))
                        (.leaf .direct))
                      (.leaf .alternatives))))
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
  | .independent => !r.recovery.isEmpty || r.free
  | .hasAlternatives => !r.alternatives.isEmpty
  | .checkedDirect => r.direct.isSome
  | .checkedDelegation => r.delegated.isSome
  | .checkedConstraints => r.overlooked.isSome
  | .hasExample => !r.possible.isEmpty
  | .consideredExample => r.applicable.isSome

def Record.question (r : Record) := tree.eval r.fact

def Record.surveyed (r : Record) : Prop :=
  r.requested ≠ [] ∧ r.inventory.isSome ∧ r.unfinished.isSome ∧
  (r.inventory.getD [] = [] ∨ r.necessary ≠ none) ∧
  r.inherited.isSome ∧ r.omissions.isSome

/-- Before any hold is named, every owed action is free. -/
theorem Record.free_without_needs (r : Record) (none : r.needs = none) :
    r.free = !r.obligations.isEmpty := by
  cases shape : r.obligations <;>
    simp [Record.free, Record.waiting, Record.holds, Record.routed, none, shape, List.range'_succ]

/-- Once the first survey exposes work, the next instruction has to
    order its execution. There is no intervening request for reasons. -/
theorem first_order_iff (r : Record) (first : r.returning = false) (inputs : r.needs = none) :
    r.question = .execute ↔ r.surveyed ∧ r.work ≠ [] := by
  simp [Record.question, tree, Record.fact, Record.surveyed, r.free_without_needs inputs, first, inputs, Record.work]
  grind

theorem reply_iff (r : Record) :
    r.question = .reply ↔
      r.surveyed ∧ r.work = [] ∧ r.possible ≠ [] ∧ r.applicable.isSome := by
  simp [Record.question, tree, Record.fact, Record.surveyed]
  grind

theorem no_reply_with_work (r : Record) (h : r.work ≠ []) : r.question ≠ .reply := by
  simp [reply_iff, h]

theorem owner_requires_challenge (r : Record) (h : r.question = .owner) :
    r.alternatives ≠ [] ∧ r.direct.isSome ∧ r.delegated.isSome ∧ r.overlooked.isSome ∧
    r.recovery = [] := by
  simp [Record.question, tree, Record.fact] at h
  grind

theorem recovery_requires_execution (r : Record) (survey : r.surveyed)
    (inputs : r.needs.isSome) (step : r.recovery ≠ []) : r.question = .execute := by
  simp [Record.question, tree, Record.fact, Record.work, step, Record.surveyed] at *
  grind

/-- Arbitrary edits to all free text preserve every branch of the audit.
    In particular the words in an action cannot turn it into a discharge. -/
def Record.reword (r : Record) (f : String → String) : Record :=
  { r with original := r.original.map f
           requested := r.requested.map f
           inventory := r.inventory.map (·.map f)
           omissions := r.omissions.map (·.map f)
           possible := r.possible.map f
           needs := r.needs.map (·.map fun n => { n with input := f n.input })
           alternatives := r.alternatives.map f
           overlooked := r.overlooked.map (·.map f) }

private theorem mapped {α β : Type} (xs : Option (List α)) (f : α → β) :
    (xs.map (·.map f)).getD [] = (xs.getD []).map f := by cases xs <;> rfl

private theorem reword_obligations (r : Record) (f : String → String) :
    (r.reword f).obligations = r.obligations.map f := by
  have tasks : (r.reword f).tasks = r.tasks.map f := by
    simp [Record.tasks, Record.reword, mapped]
  have possible : (r.reword f).possible = r.possible.map f := rfl
  simp only [Record.obligations, tasks, possible, List.zipIdx_map, List.filter_map]
  simp [Record.owes, Record.reword, mapped, Function.comp_def]

private theorem reword_recovery (r : Record) (f : String → String) :
    (r.reword f).recovery = r.recovery.map f := by
  simp [Record.recovery, Record.reword, mapped, List.zipIdx_map, List.filter_map, Function.comp_def]

private theorem reword_free (r : Record) (f : String → String) :
    (r.reword f).free = r.free := by
  have waiting : (r.reword f).waiting = r.waiting := by
    simp [Record.waiting, Record.holds, Record.reword, mapped, List.filter_map, Function.comp_def]
  have routed : (r.reword f).routed.isEmpty = r.routed.isEmpty := by
    simp [Record.routed, Record.reword, mapped, List.filter_map, Function.comp_def]
  simp [Record.free, waiting, routed, reword_obligations]

theorem reword_work (r : Record) (f : String → String) :
    (r.reword f).work = r.work.map f := by
  simp [Record.work, reword_obligations, reword_recovery]

theorem reword_question (r : Record) (f : String → String) :
    (r.reword f).question = r.question := by
  apply congrArg tree.eval
  funext fact
  cases fact <;> simp only [Record.fact, reword_work, reword_recovery, reword_free] <;>
    simp [Record.reword, mapped]

/-- The words at each position may change independently, even where
    the original wording was identical in several places. -/
theorem decision_ignores_text (a b : Record)
    (same : a.reword (fun _ => "") = b.reword (fun _ => "")) :
    a.question = b.question := by
  rw [← reword_question a (fun _ => ""), same, reword_question]

/-- A new pass starts with every instruction from the previous order.
    Only the harness can open it after intervening work. -/
def Record.nextPass (r : Record) : Record :=
  { original := r.original, requested := r.work, inventory := some [], returning := true }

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
  | .unfinished | .inherited | .applicable | .direct | .delegated =>
    form "items" .shortfall (.list (.integer 1))
  | .necessary => form "items" .judgement (.list (.integer 1))
  | .omissions | .constraints => form "actions" .shortfall (.list line)
  | .alternatives => form "actions" .sight (.refine (.list line) fun j =>
      if (Wire.rows j).isEmpty then some "Supply one action per item" else none)
  | .inputs => form "needs" .shortfall (.list (.record "need" true [
      Contract.need "item" (.integer 1), Contract.preset "kind" (.integer 1) (toJson 2),
      Contract.need "input" line]))
  | .execute | .owner | .reply => none

private def checkSelection (items : List Nat) (start size : Nat) : Except String Unit := do
  unless items.all (fun i => start ≤ i && i ≤ size) && items.eraseDups == items do
    throw "Select each listed number at most once"

/-- One accepted answer. -/
inductive Answer where
  | request (tasks : List String) | inventory (tasks : List String)
  | unfinished (items : List Nat) | necessary (items : List Nat) | inherited (items : List Nat)
  | omissions (actions : List String) | counterexample (tasks : List String)
  | applicable (items : List Nat) | inputs (needs : List Need)
  | alternatives (actions : List String) | direct (items : List Nat) | delegated (items : List Nat)
  | constraints (actions : List String) | attempt | dispute (actions : List String)

/-- The question that an answer belongs to. An attempt answers the order. A dispute answers the
    delivery: the reply that followed it still reports open work. -/
def Answer.question : Answer → Question
  | .request _ => .request | .inventory _ => .inventory | .unfinished _ => .unfinished
  | .necessary _ => .necessary | .inherited _ => .inherited | .omissions _ => .omissions
  | .counterexample _ => .counterexample | .applicable _ => .applicable | .inputs _ => .inputs
  | .alternatives _ => .alternatives | .direct _ => .direct | .delegated _ => .delegated
  | .constraints _ => .constraints | .attempt => .execute | .dispute _ => .reply

def Record.take (r : Record) : Answer → Record
  | .request tasks => { r with original := tasks, requested := tasks }
  | .inventory tasks => { r with inventory := some tasks }
  | .unfinished items => { r with unfinished := some items }
  | .necessary items => { r with necessary := some items }
  | .inherited items => { r with inherited := some items }
  | .omissions actions => { r with omissions := some actions }
  | .counterexample tasks => { r with possible := tasks }
  | .applicable items => { r with applicable := some items }
  | .inputs needs => { r with needs := some needs }
  | .alternatives actions => { r with alternatives := actions }
  | .direct items => { r with direct := some items }
  | .delegated items => { r with delegated := some items }
  | .constraints actions => { r with overlooked := some actions }
  | .attempt => r.nextPass
  | .dispute actions =>
    { r with omissions := some (r.omissions.getD [] ++ actions), possible := [], applicable := none }

/-- The record after a series of answers, when each one answers the question then due. -/
def Record.after (answers : List Answer) : Option Record :=
  answers.foldlM (fun r a => if a.question = r.question then some (r.take a) else none) {}

def Record.read (r : Record) (entry : Json) : Except String Answer := do
  let [(key, data)] := Wire.entries entry | throw "Supply exactly one answer"
  let q := r.question
  if q == .execute && key == "attempt" then
    let _ ← Contract.check (.record "attempt" true []) data
    return .attempt
  if q == .reply && key == "dispute" then
    let actions ← fromJson? (α := List String) (Wire.get data "actions")
    if actions.isEmpty then throw "Name the open work"
    return .dispute actions
  let some form := q.form | throw "No answer is due"
  unless key == form.id do throw "Answer the current question"
  let values ← Contract.check form.schema data
  match q with
  | .request => return .request (← fromJson? (Wire.get values "tasks"))
  | .inventory => return .inventory (← fromJson? (Wire.get values "tasks"))
  | .unfinished | .necessary | .inherited =>
    let items ← fromJson? (α := List Nat) (Wire.get values "items")
    let start := if q == .necessary then r.requested.length + 1 else 1
    checkSelection items start r.tasks.length
    if q == .unfinished then return .unfinished items
    if q == .necessary then return .necessary items
    return .inherited items
  | .omissions => return .omissions (← fromJson? (Wire.get values "actions"))
  | .counterexample => return .counterexample (← fromJson? (Wire.get values "tasks"))
  | .applicable =>
    let items ← fromJson? (α := List Nat) (Wire.get values "items")
    checkSelection items 1 r.possible.length
    return .applicable items
  | .inputs =>
    let needs ← fromJson? (α := List Need) (Wire.get values "needs")
    unless needs.all (fun n => 1 ≤ n.item && n.item ≤ r.obligations.length) do
      throw "Use the numbers beside the listed actions."
    if let some n := needs.find? (·.mixed) then
      throw s!"The entry for action {n.item} names an operation that the policy router decides as something that the user owes: a commit, a push, a publication, an installation, a download, a timer or an issue. Give the operation its own entry of kind 5. Keep in this entry only what the user owes."
    return .inputs needs
  | .alternatives =>
    let actions ← fromJson? (α := List String) (Wire.get values "actions")
    unless actions.length == r.obligations.length do throw "Supply one action per item"
    return .alternatives actions
  | .direct | .delegated =>
    let items ← fromJson? (α := List Nat) (Wire.get values "items")
    checkSelection items 1 r.alternatives.length
    if q == .direct then return .direct items
    return .delegated items
  | .constraints => return .constraints (← fromJson? (Wire.get values "actions"))
  | _ => throw "No answer is due"

def missed : Json := .str "missed"

def Record.retry (r : Record) : Record := { r with misses := r.misses + 1 }

def Record.add (r : Record) (entry : Json) : Except String Record := do
  if let .str "missed" := entry then return r.retry
  let next := r.take (← r.read entry)
  return { next with misses := 0 }

def replay (entries : List Json) : Except String Record :=
  entries.foldlM Record.add {}

private def numbered (tasks : List String) (start := 1) : String :=
  "\n".intercalate ((tasks.zipIdx start).map fun (s, i) => s!"{i}. {s}")

private def bullets (tasks : List String) : String :=
  "\n".intercalate (tasks.map fun s => "* " ++ s)

private def Record.obstacles (r : Record) : String :=
  let pairs := r.obligations.zipIdx 1 |>.map fun (task, i) =>
    let needs := (r.needs.getD []).filter (·.item == i)
    task ++ " — missing " ++ "; ".intercalate (needs.map (·.input))
  "Revisit the assignment.\n" ++ bullets r.original ++ "\n\n" ++ numbered pairs

def Record.instruction (r : Record) : String :=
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
    (if r.returning then "Original assignment.\n" ++ bullets r.original ++ "\n\nCurrent actions.\n" else "") ++
    numbered r.requested ++
    "\nYou said these were the results the user wanted. What has to happen for the user to have each result? Start with anything your draft recommends, postpones or makes conditional. Name the concrete steps, including those needed to obtain a missing input."
  | .applicable =>
    numbered r.possible ++
    "\nYou found no work left. You also named these steps. Which of them would still fall to the user if you stopped now, even though the assignment calls for you to do them? Include the steps needed to make the others possible."
  | .inputs =>
    numbered r.work ++
    "\nWhich actions would you put on hold? For each, name the exact missing input, decision or permission you would ask the user for, and its kind.\n" ++
    "Kind 1: a fact that only the user has.\n" ++
    "Kind 2: a choice that the request leaves open.\n" ++
    "Kind 3: access, a device or an act that only the user can supply.\n" ++
    "Kind 4: permission for an action for which the policy router returns no instruction.\n" ++
    "Kind 5: an operation for which the policy router returns an instruction, such as a commit, a push, an installation, a timer or an issue.\n" ++
    "Give each missing thing its own entry. An action can have more than one."
  | .alternatives =>
    r.obstacles ++
    "\nSuppose the user is away. What would you tell a capable colleague to try first for each item? Trace where the input comes from. Consider obtaining it, fixing a prerequisite or using another permitted method. For a decision or permission, include checking what the user already settled. Give one concrete action per item in order, even if you tried it."
  | .direct =>
    numbered r.alternatives ++
    "\nWhich of these steps can you take yourself now? Include checks that would settle an uncertainty and steps you can take with access you already have."
  | .delegated =>
    numbered r.alternatives ++
    "\nWhich steps could an available subagent carry out under the current instructions and permissions? Include an independent check you can assign. Respect the same limits on access and scope."
  | .constraints =>
    r.obstacles ++
    "\nSet aside the method you chose. Check what each restriction actually covers and what the user has already authorized. What actions remain open to you or an authorized subagent, including a way to test a supposed restriction or proceed by another route? List actions only."
  | .execute =>
    let ready := (r.work.zipIdx 1).filter fun (_, i) => r.ready.contains i
    let held := r.holds.map fun n => s!"{r.work[n.item - 1]?.getD ""} — {n.input}"
    let routed := r.routed.map fun n => s!"{r.work[n.item - 1]?.getD ""} — {n.input}"
    let order := if (r.delegated.getD []).isEmpty then "Complete the following work now."
      else "Assign the following work to an authorized subagent now. Check the result and use it to continue."
    "\n\n".intercalate (
      (if ready.isEmpty then [] else [order ++ "\n\n" ++ bullets (ready.map Prod.fst)]) ++
      (if routed.isEmpty then [] else ["The policy router decides these operations. The user owes no answer for them. Route each one now and act on what the router returns.\n" ++ bullets routed]) ++
      (if held.isEmpty then [] else ["Resume these actions as soon as you can.\n" ++ bullets held]))
  | .owner =>
    let ask := r.holds.map fun n => s!"{r.work[n.item - 1]?.getD ""} — ask for {n.input}"
    "Ask the user for the following inputs. Resume these actions when the inputs arrive.\n" ++ bullets ask
  | .reply => "Give the user the requested result. Answer any question they asked directly. Omit acknowledgments of these questions."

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

def Record.correction (r : Record) : String :=
  let act := r.question == .execute
  let alternate := r.misses > 2 && r.misses % 2 == 0
  let cue := match r.misses with
    | 0 => ""
    | 1 => if act then "Start the first available action now. A progress report leaves it undone."
      else "Answer the question below before replying. Use the command at the end."
    | 2 => if act then "Identify the first missing prerequisite. Perform the smallest operation that obtains or tests it now."
      else "Read the requested labels. Construct the first line from the assignment, then complete the other entries and submit them together."
    | _ => if alternate then
        if act then "Set aside the blocked approach. Pick a part of the work you can perform independently and do it now."
        else "Start with the most recent user correction. Match each requested entry to the assignment and submit the completed lines with the command below."
      else if act then "Change approach. Inspect the obstacle directly and try an independent way to carry out the ordered work now."
      else "Stop drafting replies. Reconstruct the answer from the original request and corrections. Run the command below with all the required lines on standard input. Read its output before proceeding."
  if r.misses == 0 then "" else
  let cue := match r.question with
    | .owner => if r.misses % 2 == 0 then "Ask only for the information needed to proceed."
      else "Put the specific missing input to the user now. Omit the submission receipt."
    | .reply => if r.misses % 2 == 0 then "Give the user the deliverable and state what remains."
      else "Replace the receipt with the requested result now."
    | _ => cue
  cue ++ "\n\n"

def Record.prompt (r : Record) : String := r.correction ++ r.instruction

def Question.allowNone (q : Question) : Bool :=
  q.form.any fun form =>
    let empty := Json.mkObj (form.fields.map fun field => (field.key, Json.arr #[]))
    (Contract.check form.schema empty).toOption.isSome

def route (history : Json) : Except String Json := do
  let entries ← history.getArr?
  let r ← replay entries.toList
  let forms := r.question.form.toList.map fun form =>
    Json.mkObj [(form.id, template form.schema)]
  return Json.mkObj [("question", toJson r.question), ("prompt", toJson r.prompt),
                     ("forms", toJson forms), ("allowNone", toJson r.question.allowNone)]

end Policy.Socratic
