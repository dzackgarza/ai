import DecisionTree
import Forms

namespace Policy.Socratic

open Lean OpenMath OpenMath.Laws

structure Outcome where
  outcome : String
  criterion : String
  deriving FromJson, ToJson, DecidableEq

structure Observation where
  observed : String
  source : String
  deriving FromJson, ToJson

structure Item where
  id : Nat
  goal : Outcome
  observation : Option Observation := none
  exampleCase : Option String := none
  actions : List String := []
  failure : Option Observation := none
  provided : Option String := none
  lastAction : Option String := none
  deriving ToJson

structure Dependency where
  item : Item
  missing : String
  checked : String
  deriving ToJson

structure Finding where
  item : Item
  distinction : String
  source : String
  deriving ToJson

structure Record where
  count : Nat := 0
  active : List Item := []
  waiting : List Dependency := []
  findings : List Finding := []
  surveyed : Bool := false

inductive Fact where
  | started | active | failed | actionable | observed | proposed | surveyed | waiting
  deriving DecidableEq, Repr

inductive Question where
  | scope | account | contrast | distinguish | execute | obstacle | followups | owner | review
  deriving DecidableEq, Repr, ToJson

def tree : DecisionTree Fact Question :=
  .ask .started
    (.ask .active
      (.ask .failed (.leaf .obstacle)
        (.ask .actionable (.leaf .execute)
          (.ask .observed
            (.ask .proposed (.leaf .distinguish) (.leaf .contrast))
            (.leaf .account))))
      (.ask .surveyed
        (.ask .waiting (.leaf .owner) (.leaf .review))
        (.leaf .followups)))
    (.leaf .scope)

theorem reachable : tree.unreachable = [] := by decide +kernel

theorem review_iff (read : Fact → Bool) :
    tree.eval read = .review ↔
      read .started ∧ ¬ read .active ∧ read .surveyed ∧ ¬ read .waiting := by
  simp only [tree, DecisionTree.eval_ask, DecisionTree.eval_leaf]
  repeat' split at *
  all_goals simp_all

def Record.fact (r : Record) : Fact → Bool
  | .started => r.count != 0
  | .active => !r.active.isEmpty
  | .failed => r.active.head?.any (·.failure.isSome)
  | .actionable => r.active.head?.any (!·.actions.isEmpty)
  | .observed => r.active.head?.any (·.observation.isSome)
  | .proposed => r.active.head?.any (·.exampleCase.isSome)
  | .surveyed => r.surveyed
  | .waiting => !r.waiting.isEmpty

def Record.question (r : Record) := tree.eval r.fact

theorem no_review_with_work (r : Record) (h : r.active ≠ [] ∨ r.waiting ≠ []) :
    r.question ≠ .review := by
  simp [Record.question, review_iff, Record.fact]
  grind

theorem action_requires_execution (r : Record) (i : Item) (rest : List Item)
    (h : r.active = i :: rest) (started : r.count ≠ 0)
    (ready : i.failure = none) (work : i.actions ≠ []) : r.question = .execute := by
  simp [Record.question, tree, Record.fact, h, started, ready, work]

inductive Answer where
  | scope | observation | exampleCase | actions | evidence | result | failure | dependency
  | supplied | followups
  deriving DecidableEq, Repr, ToJson

def Question.accepts : Question → List Answer
  | .scope => [.scope]
  | .account => [.observation, .actions]
  | .contrast => [.exampleCase, .actions]
  | .distinguish => [.actions, .evidence]
  | .execute => [.result, .failure]
  | .obstacle => [.actions, .dependency]
  | .followups => [.followups]
  | .owner => [.supplied]
  | .review => []

private def nonempty (s : Contract.Schema) : Contract.Schema :=
  .refine (.list s) fun j =>
    if (Wire.rows j).isEmpty then some "Supply at least one item" else none

private def outcomeSchema : Contract.Schema :=
  .record "outcome" true [Contract.need "outcome" Forms.stated, Contract.need "criterion" Forms.stated]

def Answer.external : Answer → Bool
  | .result | .failure | .supplied => true
  | _ => false

def Answer.key (a : Answer) := Wire.text (toJson a)

def Answer.schema (a : Answer) (position : Nat) : Contract.Schema :=
  let form := fun fields => Form.schema { id := a.key, filer := .worker, fields }
  let record := fun fields => Contract.Schema.record a.key true
    (Contract.need "after" (.literal [toJson position]) :: fields)
  match a with
  | .scope => form [⟨"outcomes", .judgement, nonempty outcomeSchema⟩]
  | .followups => form [⟨"outcomes", .shortfall, .list outcomeSchema⟩]
  | .observation => form [⟨"observed", .sight, Forms.stated⟩, ⟨"source", .reference, Forms.stated⟩]
  | .exampleCase => form [⟨"example", .judgement, Forms.stated⟩]
  | .actions => form [⟨"steps", .shortfall, nonempty Forms.stated⟩]
  | .evidence => form [⟨"distinction", .judgement, Forms.stated⟩, ⟨"source", .reference, Forms.stated⟩]
  | .dependency => form [⟨"missing", .shortfall, Forms.stated⟩, ⟨"checked", .reference, Forms.stated⟩]
  | .result | .failure => record [Contract.need "observed" Forms.stated, Contract.need "source" Forms.stated]
  | .supplied => record [Contract.need "item" (.integer 1), Contract.need "provided" Forms.stated]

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

def Answer.templates (a : Answer) (position : Nat) (waiting : List Dependency) : List Json :=
  let body := template (a.schema position)
  if a == .supplied then
    waiting.map fun d => Json.mkObj [(a.key, body.setObjVal! "item" (toJson d.item.id))]
  else [Json.mkObj [(a.key, body)]]

private def readAnswer (q : Question) (position : Nat) (j : Json) : Except String (Answer × Json) := do
  let [(key, data)] := Wire.entries j | throw "Supply exactly one answer form"
  let some a := q.accepts.find? (·.key == key)
    | throw s!"Unexpected form {key} for {repr q}"
  return (a, ← Contract.check (a.schema position) data)

private def Record.collect (r : Record) (goals : List Outcome) : Record :=
  let items : List Item := goals.zipIdx.map fun (g, i) => { id := r.count + i + 1, goal := g }
  { r with active := items, count := r.count + items.length, surveyed := items.isEmpty }

def Record.add (r : Record) (position : Nat) (entry : Json) : Except String Record := do
  let (answer, data) ← readAnswer r.question position entry
  let field := fun key => Wire.text (Wire.get data key)
  match answer with
  | .scope | .followups => return r.collect (← fromJson? (Wire.get data "outcomes"))
  | .supplied =>
    let id : Nat ← fromJson? (Wire.get data "item")
    let some d := r.waiting.find? (·.item.id == id) | throw s!"No dependency for item {id}"
    return { r with active := [{ d.item with failure := none, provided := some (field "provided") }], surveyed := false
                    waiting := r.waiting.filter (·.item.id != id) }
  | _ =>
    let item :: rest := r.active | throw "No current outcome"
    let keep := fun (next : Item) => { r with active := next :: rest }
    match answer with
    | .observation => return keep { item with observation := some (← fromJson? data) }
    | .exampleCase => return keep { item with exampleCase := some (field "example") }
    | .actions =>
      let steps : List String ← fromJson? (Wire.get data "steps")
      return keep { item with actions := steps ++ item.actions, failure := none }
    | .result =>
      return keep { item with actions := item.actions.drop 1, lastAction := item.actions.head?
                              observation := some (← fromJson? data) }
    | .failure => return keep { item with failure := some (← fromJson? data) }
    | .dependency =>
      let d := Dependency.mk item (field "missing") (field "checked")
      return { r with active := rest, waiting := r.waiting ++ [d] }
    | .evidence =>
      let f := Finding.mk item (field "distinction") (field "source")
      return { r with active := rest, findings := r.findings ++ [f] }
    | _ => throw "Unexpected assignment form"

def replay (entries : List Json) : Except String Record :=
  entries.zipIdx.foldlM (fun r (entry, n) =>
    (r.add n entry).mapError fun e => s!"Entry {n + 1}: {e}") ({} : Record)

private def quoteText (s : String) := (Json.str s).compress

private def Item.standard (i : Item) : String :=
  s!"Outcome {i.id}: {quoteText i.goal.outcome}\nYour criterion: {quoteText i.goal.criterion}"

private def Observation.report (o : Observation) : String :=
  s!"{quoteText o.observed} at {quoteText o.source}"

private def Item.comparison (i : Item) : String :=
  i.standard ++ (i.lastAction.map fun s => s!"\nAction: {quoteText s}").getD "" ++
    (i.observation.map fun o => s!"\nYou observed {o.report}.").getD "" ++
    (i.exampleCase.map fun e => s!"\nYour possible counterexample: {quoteText e}").getD ""

private def Item.instructions (i : Item) : String :=
  let steps := i.actions.zipIdx.map fun (s, n) => s!"{n + 1}. {quoteText s}"
  let supplied := (i.provided.map fun s => s!"\nNow available: {quoteText s}").getD ""
  i.comparison ++ supplied ++ "\nOutstanding actions in order:\n" ++ String.intercalate "\n" steps

private def summary (r : Record) : String :=
  let findings := r.findings.map fun f =>
    s!"{f.item.comparison}\nYou distinguished the cases by {quoteText f.distinction} at {quoteText f.source}."
  let waiting := r.waiting.map fun d =>
    s!"{d.item.instructions}\nMissing: {quoteText d.missing}\nAlready checked: {quoteText d.checked}"
  String.intercalate "\n" (findings ++ waiting)

def Record.prompt (r : Record) : Except String String := do
  match r.question, r.active with
  | .scope, _ => return "List every requested outcome. For each, what would establish it where the user needs it?"
  | .account, i :: _ =>
    return i.standard ++ "\nWhat did you actually observe and where? If work is already apparent, list every required action in dependency order."
  | .contrast, i :: _ =>
    return i.comparison ++ "\nDescribe a case where this observation could hold while your criterion fails. If you already see a gap, list the actions that close it."
  | .distinguish, i :: _ =>
    let ask := if i.lastAction.isSome then
      "Given this result, what does your criterion require you to do next?"
    else "What would distinguish this case from success?"
    return i.comparison ++ "\n" ++ ask ++ " List the actions to find out or close the gap. If the record already rules it out, identify the distinguishing evidence and its source."
  | .execute, i :: _ =>
    let first :: _ := i.actions | throw "Missing action"
    return i.instructions ++ s!"\nDo this work now. Start with {quoteText first}. Check the result before proceeding."
  | .obstacle, i :: _ =>
    let some failure := i.failure | throw "Missing observation of failure"
    return i.instructions ++ s!"\nThe attempt returned {failure.report}. What can you check or change to make the first action possible? List those prerequisites. If only the user can supply what is missing, name it and the record you checked."
  | .followups, _ =>
    return summary r ++ "\nCompare this record with the assignment, corrections, findings and delivery rules. Which additional or independent outcomes do they require? List each with its criterion. Use an empty list if the record covers them all."
  | .owner, _ =>
    return summary r ++ "\nAsk the user for the missing inputs. On receipt, identify the item and the supplied input."
  | .review, _ =>
    return summary r ++ "\nCheck these claims against the work record and the governing completion policy."
  | _, _ => throw "Missing outcome"

def route (history : Json) : Except String Json := do
  let entries ← history.getArr?
  let r ← replay entries.toList
  let q := r.question
  let templates := fun (external : Bool) =>
    (q.accepts.filter (·.external == external)).flatMap (·.templates entries.size r.waiting)
  return Json.mkObj [
    ("question", toJson q), ("prompt", toJson (← r.prompt)),
    ("forms", toJson (templates false)), ("records", toJson (templates true)),
    ("active", toJson r.active), ("waiting", toJson r.waiting), ("findings", toJson r.findings)]
end Policy.Socratic
