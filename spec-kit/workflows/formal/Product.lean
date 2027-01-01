import Records
import DecisionTree
import Conduct

/-!
The questions of a product design, asked one at a time.

A design goes wrong when its author chooses an organizing idea first and fits the request to it
afterwards. A procedure in prose does not prevent that, because an agent reads it and writes the
document in its own order. So this program holds the order. It asks one question, takes the answer in
a form, refuses an answer that breaks what an earlier answer fixed, and names the next question. The
agent supplies each judgement. The program decides what is asked next and what an answer has to
cover, and it writes the design document from the answers.

The record of a run is the list of its accepted answers in their order. The gates of a workflow read
that record through \`observed\`, so the word of the agent that the design is framed is not needed.
-/

namespace OpenMath.Product

open Lean
open Contract (Schema need preset)

inductive Question where
  | inventory | aim | situations | requirements | dropped | systems | product
  | precedent | models | walkthrough | premortem | assumptions | decision
  deriving DecidableEq, Repr, ToJson

/-- The order in which the questions are asked. Each answer needs the ones before it. -/
def Question.all : List Question :=
  [.inventory, .aim, .situations, .requirements, .dropped, .systems, .product,
   .precedent, .models, .walkthrough, .premortem, .assumptions, .decision]

def Question.key (q : Question) : String := Wire.text (toJson q)

def Question.named (name : String) : Option Question := Question.all.find? (·.key == name)

/-- The questions that state the product. The others choose how the user works with it. -/
def Question.framing : Question → Bool
  | .inventory | .aim | .situations | .requirements | .dropped | .systems | .product => true
  | _ => false

inductive Fact where
  /-- The run repairs a defect. The product stays as it is, so only the intended operation is asked. -/
  | repair
  | answered (q : Question)
  /-- Each capability of the existing product is the source of a line, or its removal has a reason. -/
  | accounted
  deriving DecidableEq, Repr

inductive Step where
  | ask (q : Question)
  | done
  deriving DecidableEq, Repr

/-- What the answer to a question has to make true before the next one is asked. -/
def Question.gate : Question → Fact
  | .dropped => .accounted
  | q => .answered q

def chain : List Question → DecisionTree Fact Step
  | [] => .leaf .done
  | q :: rest => .ask q.gate (chain rest) (.leaf (.ask q))

/-- What a repair is asked: the words that report the defect, and what the user must be able to do. -/
def Question.repairing : List Question := [.aim, .requirements]

def tree : DecisionTree Fact Step := .ask .repair (chain Question.repairing) (chain Question.all)

theorem reachable : tree.unreachable = [] := by decide +kernel

/-- The questions that stand before a step in a list. -/
def Step.earlier (asked : List Question) : Step → List Question
  | .ask q => asked.takeWhile (· != q)
  | .done => asked

/-- The path to a step holds a yes for the gate of each earlier question of its list. -/
def ordered (p : DecisionTree.Trace Fact Step) : Bool :=
  let asked := if p.lookup .repair == some true then Question.repairing else Question.all
  (p.result.earlier asked).all fun q => p.lookup q.gate == some true

/-- Whatever the answers are, a question is asked only after each earlier one is settled. So no
    question of the interaction is asked before the product is stated, and the run is not done while a
    capability of the existing product is unaccounted for. -/
theorem asked_in_order (read : Fact → Bool) : ordered (tree.run read) = true :=
  (tree.verified_iff ordered).mp (by decide +kernel) read

structure Entry where
  capability : String
  place : String
  level : String
  state : String
  deriving FromJson, ToJson, Repr

structure Aim where
  quote : String
  entries : List Nat
  deriving FromJson, ToJson, Repr

structure Situation where
  who : String
  situation : String
  wants : String
  deriving FromJson, ToJson, Repr

structure Line where
  line : String
  quote : Option String := none
  inventory : Option Nat := none
  deriving FromJson, ToJson, Repr

structure Dropped where
  item : Nat
  line : Option Nat := none
  quote : Option String := none
  deriving FromJson, ToJson, Repr

structure System where
  item : Nat
  system : String
  read : String
  adds : String
  deriving FromJson, ToJson, Repr

structure Place where
  item : Nat
  place : String
  deriving FromJson, ToJson, Repr

structure Statement where
  paragraph : String
  model : String
  places : List Place
  excludes : List String
  failure : List String
  deriving FromJson, ToJson, Repr

structure Precedent where
  known : String
  expects : String
  deriving FromJson, ToJson, Repr

structure Model where
  name : String
  model : String
  weak : List Nat
  cost : String
  deriving FromJson, ToJson, Repr

structure Walk where
  situation : Nat
  items : List String
  steps : List String
  friction : String
  deriving FromJson, ToJson, Repr

structure Reason where
  reason : String
  answer : String
  deriving FromJson, ToJson, Repr

structure Assumption where
  assumption : String
  question : String
  deriving FromJson, ToJson, Repr

structure Decision where
  model : Nat
  reason : String
  accepts : List String
  deriving FromJson, ToJson, Repr

structure Record where
  /-- Read from the route of the run. No answer sets it. -/
  repair : Bool := false
  inventory : Option (List Entry) := none
  aim : Option Aim := none
  situations : List Situation := []
  lines : List Line := []
  dropped : Option (List Dropped) := none
  systems : List System := []
  product : Option Statement := none
  precedent : List Precedent := []
  models : List Model := []
  walks : List Walk := []
  reasons : List Reason := []
  assumptions : Option (List Assumption) := none
  decision : Option Decision := none
  deriving Repr

def Record.answered (r : Record) : Question → Bool
  | .inventory => r.inventory.isSome
  | .aim => r.aim.isSome
  | .situations => !r.situations.isEmpty
  | .requirements => !r.lines.isEmpty
  | .dropped => r.dropped.isSome
  | .systems => !r.systems.isEmpty
  | .product => r.product.isSome
  | .precedent => !r.precedent.isEmpty
  | .models => !r.models.isEmpty
  | .walkthrough => !r.walks.isEmpty
  | .premortem => !r.reasons.isEmpty
  | .assumptions => r.assumptions.isSome
  | .decision => r.decision.isSome

def Record.entries (r : Record) : List Entry := r.inventory.getD []

/-- The numbers that an answer uses for a list of the given length. -/
def positions (length : Nat) : List Nat := List.range' 1 length

/-- The entries of the inventory that no line names as its source. -/
def Record.uncovered (r : Record) : List Nat :=
  (positions r.entries.length).filter fun i => !r.lines.any (·.inventory == some i)

def Record.accounted (r : Record) : Bool :=
  r.uncovered.all fun i => (r.dropped.getD []).any (·.item == i)

def Record.fact (r : Record) : Fact → Bool
  | .repair => r.repair
  | .answered q => r.answered q
  | .accounted => r.accounted

def Record.next (r : Record) : Step := tree.eval r.fact

/-- Nothing that the existing product lets its user do leaves the design without a statement: where
    the record counts as accounted, each entry that no line continues stands in the answer about
    the dropped entries. -/
theorem nothing_dropped_silently (r : Record) (holds : r.fact .accounted = true) (i : Nat)
    (open_ : i ∈ r.uncovered) : ∃ d ∈ r.dropped.getD [], d.item = i := by
  simp only [Record.fact, Record.accounted, List.all_eq_true, List.any_eq_true] at holds
  obtain ⟨d, member, same⟩ := holds i open_
  exact ⟨d, member, by simpa using same⟩

inductive Answer where
  | inventory (entries : List Entry)
  | aim (aim : Aim)
  | situations (rows : List Situation)
  | requirements (lines : List Line)
  | dropped (items : List Dropped)
  | systems (rows : List System)
  | product (statement : Statement)
  | precedent (rows : List Precedent)
  | models (rows : List Model)
  | walkthrough (walks : List Walk)
  | premortem (reasons : List Reason)
  | assumptions (rows : List Assumption)
  | decision (decision : Decision)
  /-- Takes back the answer to a question. -/
  | revise (q : Question)

def Record.clear (r : Record) : Question → Record
  | .inventory => { r with inventory := none }
  | .aim => { r with aim := none }
  | .situations => { r with situations := [] }
  | .requirements => { r with lines := [] }
  | .dropped => { r with dropped := none }
  | .systems => { r with systems := [] }
  | .product => { r with product := none }
  | .precedent => { r with precedent := [] }
  | .models => { r with models := [] }
  | .walkthrough => { r with walks := [] }
  | .premortem => { r with reasons := [] }
  | .assumptions => { r with assumptions := none }
  | .decision => { r with decision := none }

def Record.take (r : Record) : Answer → Record
  | .inventory entries => { r with inventory := some entries }
  | .aim aim => { r with aim := some aim }
  | .situations rows => { r with situations := rows }
  | .requirements lines => { r with lines := lines }
  | .dropped items => { r with dropped := some items }
  | .systems rows => { r with systems := rows }
  | .product statement => { r with product := some statement }
  | .precedent rows => { r with precedent := rows }
  | .models rows => { r with models := rows }
  | .walkthrough walks => { r with walks := walks }
  | .premortem reasons => { r with reasons := reasons }
  | .assumptions rows => { r with assumptions := some rows }
  | .decision decision => { r with decision := some decision }
  | .revise q => r.clear q

/-- A question whose answer was taken back is open again. -/
theorem revise_reopens (r : Record) (q : Question) : (r.take (.revise q)).answered q = false := by
  cases q <;> rfl

/-- Taking back one answer leaves each other answer as it was. -/
theorem revise_keeps (r : Record) (q other : Question) (different : other ≠ q) :
    (r.take (.revise q)).answered other = r.answered other := by
  cases q <;> cases other <;> first | rfl | exact absurd rfl different

/-- The recorded answer to a question, in the form in which it was given. -/
def Record.answerOf (r : Record) : Question → Option Answer
  | .inventory => r.inventory.map .inventory
  | .aim => r.aim.map .aim
  | .situations => if r.situations.isEmpty then none else some (.situations r.situations)
  | .requirements => if r.lines.isEmpty then none else some (.requirements r.lines)
  | .dropped => r.dropped.map .dropped
  | .systems => if r.systems.isEmpty then none else some (.systems r.systems)
  | .product => r.product.map .product
  | .precedent => if r.precedent.isEmpty then none else some (.precedent r.precedent)
  | .models => if r.models.isEmpty then none else some (.models r.models)
  | .walkthrough => if r.walks.isEmpty then none else some (.walkthrough r.walks)
  | .premortem => if r.reasons.isEmpty then none else some (.premortem r.reasons)
  | .assumptions => r.assumptions.map .assumptions
  | .decision => r.decision.map .decision

def lower (s : String) : String := String.ofList (s.toList.map Char.toLower)

/-- The words of a text in lower case, where a word is a run of letters and digits. -/
def wordsOf (s : String) : List String :=
  ((String.ofList (s.toList.map fun c => if c.isAlphanum then c.toLower else ' ')).splitOn " ").filter (· != "")

/-- The text stands in the recorded request, as at least three words in their order. The request is
    what the requester wrote. A sentence that the author of the design wrote is no source. -/
def quotes (request quote : String) : Bool :=
  let said := wordsOf quote
  3 ≤ said.length && Wire.within (" " ++ " ".intercalate said ++ " ") (" " ++ " ".intercalate (wordsOf request) ++ " ")

/-- Words that name a part of a screen. A requirement says what the user can do, and the design
    chooses the screen later. -/
def controls : List String :=
  ["button", "buttons", "screen", "screens", "tab", "tabs", "modal", "dropdown", "menu", "menus", "dialog",
   "sidebar", "toolbar", "checkbox", "click", "clicks"]

def capability (line : String) : Bool := line.startsWith "The user can " && 13 < line.length

def among (length : Nat) (i : Nat) : Bool := 1 ≤ i && i ≤ length

def unquoted := "Quote at least three words in a row from the recorded request, as its author wrote them. A sentence of your own is no source."
def numbers := "Use the numbers beside the listed items."

/-- Why an answer is refused, from what the earlier answers fixed. -/
def Record.fits (r : Record) (request : String) : Answer → Option String
  | .inventory entries => Wire.refusal [
      (entries.all (capability ·.capability), "Write each capability as: The user can ...")]
  | .aim aim => Wire.refusal [
      (quotes request aim.quote, unquoted),
      (aim.entries.all (among r.entries.length), numbers)]
  | .situations rows => Wire.refusal [
      (3 ≤ rows.length, "Give at least three situations. One person at two different moments gives two.")]
  | .requirements lines => Wire.refusal [
      (!lines.isEmpty, "Give at least one line."),
      (lines.all (capability ·.line), "Write each line as: The user can ..."),
      (lines.all (fun l => (wordsOf l.line).all (!controls.contains ·)),
        "A line says what the user can do. It names no screen and no control. Write the line again without that word."),
      (lines.all (fun l => l.quote.isSome != l.inventory.isSome),
        "Give each line one source: quote for words of the request, or inventory for the number of an entry."),
      (lines.all (fun l => l.quote.all (quotes request)), unquoted),
      (lines.all (fun l => l.inventory.all (among r.entries.length)), numbers)]
  | .dropped items => Wire.refusal [
      (r.uncovered.all (fun i => items.any (·.item == i)),
        s!"Give one item for each of the entries {r.uncovered}."),
      (items.all (fun d => r.uncovered.contains d.item), "Name only entries that no line has as its source."),
      (items.all (fun d => d.line.isSome != d.quote.isSome),
        "Give each item one reason: line for the number of the line that gives the same capability, or quote for the words of the request that remove it."),
      (items.all (fun d => d.line.all (among r.lines.length)), numbers),
      (items.all (fun d => d.quote.all (quotes request)), unquoted)]
  | .systems rows => Wire.refusal [
      (rows.map (·.item) == positions r.lines.length, "Give one row for each line, in the order of the lines.")]
  | .product statement => Wire.refusal [
      (statement.places.map (·.item) == positions r.lines.length,
        "Give one place for each line, in the order of the lines."),
      (!statement.excludes.isEmpty, "Say at least one thing that the product is not."),
      (!statement.failure.isEmpty, "Say at least one thing that makes the product a failure for its user.")]
  | .precedent rows => Wire.refusal [(!rows.isEmpty, "Name at least one product or convention that the user knows.")]
  | .models rows => Wire.refusal [
      (2 ≤ rows.length && rows.length ≤ 4, "Give two to four whole models, the conventional one first."),
      (rows.all (fun m => m.weak.all (among r.lines.length)), numbers)]
  | .walkthrough walks => Wire.refusal [
      (3 ≤ (walks.map (·.situation)).eraseDups.length, "Walk through three different situations."),
      (walks.all (fun w => among r.situations.length w.situation), numbers),
      (walks.all (fun w => !w.items.isEmpty && !w.steps.isEmpty),
        "Each walk needs the actual items that the user has in front of them, and the steps.")]
  | .premortem reasons => Wire.refusal [(3 ≤ reasons.length, "Give the three most likely reasons.")]
  | .assumptions _ => none
  | .decision decision => Wire.refusal [(among r.models.length decision.model, numbers)]
  | .revise q => Wire.refusal [(r.answered q, s!"The question {q.key} has no answer to take back.")]

/-- An accepted answer about the owner's systems has one row for each line, in their order. -/
theorem systems_cover (r : Record) (request : String) (rows : List System)
    (accepted : r.fits request (.systems rows) = none) : rows.map (·.item) = positions r.lines.length := by
  have := Wire.accepted accepted (List.mem_singleton.mpr rfl)
  simpa using this

/-- An accepted statement of the product gives each line its place. -/
theorem product_places (r : Record) (request : String) (statement : Statement)
    (accepted : r.fits request (.product statement) = none) :
    statement.places.map (·.item) = positions r.lines.length := by
  have := Wire.accepted accepted (List.mem_cons_self ..)
  simpa using this

/-- An accepted answer about the dropped entries leaves the record accounted. -/
theorem dropped_accounts (r : Record) (request : String) (items : List Dropped)
    (accepted : r.fits request (.dropped items) = none) : (r.take (.dropped items)).fact .accounted = true := by
  have := Wire.accepted accepted (List.mem_cons_self ..)
  simpa [Record.take, Record.fact, Record.accounted, Record.uncovered, Record.entries] using this

private def line : Schema :=
  .text "one line" fun s => !Wire.blank s && s.all fun (c : Char) => c.toNat ≥ 32

private def passage : Schema := .text "text" fun s => !Wire.blank s

private def number : Schema := .integer 1

private def table (name : String) (fields : List (String × Schema × Option Json)) : Schema :=
  .list (.record name true fields)

def Question.schema : Question → Schema
  | .inventory => .record "inventory" true [need "entries" (table "entry" [
      need "capability" line, need "place" line, need "level" line,
      need "state" (Contract.among ["working", "broken", "fake", "duplicate"])])]
  | .aim => .record "aim" true [need "quote" passage, need "entries" (.list number)]
  | .situations => .record "situations" true [need "rows" (table "situation" [
      need "who" line, need "situation" line, need "wants" line])]
  | .requirements => .record "requirements" true [need "lines" (table "line" [
      need "line" line, preset "quote" (.optional passage) .null, preset "inventory" (.optional number) .null])]
  | .dropped => .record "dropped" true [need "items" (table "item" [
      need "item" number, preset "line" (.optional number) .null, preset "quote" (.optional passage) .null])]
  | .systems => .record "systems" true [need "rows" (table "row" [
      need "item" number, need "system" line, need "read" line, need "adds" line])]
  | .product => .record "product" true [need "paragraph" passage, need "model" passage,
      need "places" (table "place" [need "item" number, need "place" line]),
      need "excludes" (.list line), need "failure" (.list line)]
  | .precedent => .record "precedent" true [need "rows" (table "row" [need "known" line, need "expects" line])]
  | .models => .record "models" true [need "rows" (table "model" [
      need "name" line, need "model" passage, need "weak" (.list number), need "cost" line])]
  | .walkthrough => .record "walkthrough" true [need "walks" (table "walk" [
      need "situation" number, need "items" (.list line), need "steps" (.list line), need "friction" line])]
  | .premortem => .record "premortem" true [need "reasons" (table "reason" [need "reason" line, need "answer" line])]
  | .assumptions => .record "assumptions" true [need "rows" (table "row" [need "assumption" line, need "question" line])]
  | .decision => .record "decision" true [need "model" number, need "reason" passage, need "accepts" (.list line)]

/-- The question that an answer can be given to now: the one that is due, and each one that has an answer, because a
    new answer replaces the old one. A question after the due one stays closed, so nothing is answered ahead. -/
def Record.admits (r : Record) (q : Question) : Bool := r.next == .ask q || r.answered q

def Record.read (r : Record) (entry : Json) : Except String Answer := do
  let [(key, data)] := Wire.entries entry | throw "Supply one answer: an object with the name of the question as its only key."
  if key == "revise" then
    let some q := Question.named (Wire.text data) | throw "Name the question to take back."
    return .revise q
  let some q := Question.named key | throw "Supply one answer: an object with the name of the question as its only key."
  unless r.admits q do
    throw (match r.next with
      | .ask due => s!"The question that is due is {due.key}."
      | .done => s!"The question {q.key} is not asked in this run.")
  let values ← Contract.check q.schema data
  let part := fun (name : String) => Wire.get values name
  match q with
  | .inventory => return .inventory (← fromJson? (part "entries"))
  | .aim => return .aim (← fromJson? values)
  | .situations => return .situations (← fromJson? (part "rows"))
  | .requirements => return .requirements (← fromJson? (part "lines"))
  | .dropped => return .dropped (← fromJson? (part "items"))
  | .systems => return .systems (← fromJson? (part "rows"))
  | .product => return .product (← fromJson? values)
  | .precedent => return .precedent (← fromJson? (part "rows"))
  | .models => return .models (← fromJson? (part "rows"))
  | .walkthrough => return .walkthrough (← fromJson? (part "walks"))
  | .premortem => return .premortem (← fromJson? (part "reasons"))
  | .assumptions => return .assumptions (← fromJson? (part "rows"))
  | .decision => return .decision (← fromJson? values)

/-- Keeps the answer to a later question where it still fits the record, and opens the question again where it does
    not. -/
def Record.keep (request : String) (r : Record) (later : Question) : Record :=
  match r.answerOf later with
  | some answer => if (r.fits request answer).isSome then r.clear later else r
  | none => r

/-- After a new answer to a question, each later answer is checked against the record as it is now, in the order of
    the questions. An answer that a change left standing is not asked for again. -/
def Record.settle (request : String) (r : Record) (q : Question) : Record :=
  ((Question.all.dropWhile (· != q)).drop 1).foldl (Record.keep request) r

/-- An answer that is kept fits the record that keeps it. -/
theorem keep_fits (request : String) (r : Record) (later : Question) (answer : Answer)
    (kept : r.answerOf later = some answer) (same : r.keep request later = r) (answered : r.answered later = true) :
    r.fits request answer = none := by
  by_cases refused : (r.fits request answer).isSome
  · have cleared : (r.clear later).answered later = false := by cases later <;> rfl
    have changed : r.keep request later = r.clear later := by simp [Record.keep, kept, refused]
    rw [← changed, same] at cleared
    exact absurd answered (by simp [cleared])
  · simpa using refused

def Answer.question : Answer → Option Question
  | .inventory _ => some .inventory
  | .aim _ => some .aim
  | .situations _ => some .situations
  | .requirements _ => some .requirements
  | .dropped _ => some .dropped
  | .systems _ => some .systems
  | .product _ => some .product
  | .precedent _ => some .precedent
  | .models _ => some .models
  | .walkthrough _ => some .walkthrough
  | .premortem _ => some .premortem
  | .assumptions _ => some .assumptions
  | .decision _ => some .decision
  | .revise _ => none

def Record.add (request : String) (r : Record) (entry : Json) : Except String Record := do
  let answer ← r.read entry
  if let some reason := r.fits request answer then throw reason
  return match answer.question with
    | some q => (r.take answer).settle request q
    | none => r.take answer

def replay (request : String) (repair : Bool) (entries : List Json) : Except String Record :=
  entries.foldlM (Record.add request) { repair }

/-- The answers of an earlier run, as far as they hold against the request of this one. -/
def inherited (request : String) (repair : Bool) (entries : List Json) : List Json :=
  (entries.foldl (fun (kept : List Json × Record × Bool) entry =>
    match kept with
    | (taken, _, false) => (taken, kept.2.1, false)
    | (taken, record, true) =>
      match record.add request entry with
      | .ok next => (taken ++ [entry], next, true)
      | .error _ => (taken, record, false)) ([], { repair }, true)).1

private def numbered (items : List String) : String :=
  "\n".intercalate ((items.zipIdx 1).map fun (s, i) => s!"{i}. {s}")

partial def template : Schema → Json
  | .integer n => toJson n
  | .literal values => .str (" | ".intercalate (values.map Wire.text))
  | .list s => .arr #[template s]
  | .optional _ => .null
  | .record _ _ fields => Json.mkObj (fields.map fun f => (f.1, template f.2.1))
  | .refine s _ => template s
  | _ => .str ""

def Record.listed (r : Record) : String := numbered (r.lines.map (·.line))

def Question.ask (r : Record) : Question → String
  | .inventory =>
    "What does the existing product let its user see and do today? Read the product itself: run it, and read its source files completely, because a search finds only what you expect. Include each earlier product that it absorbed. Read also the records of the owner's requests, such as a README, stored prompts, issues and commit messages.\n" ++
    "Give one entry for each capability: the capability as \"The user can ...\", the place where the user finds it, the level at which it works (all repositories, one group, one item) and its state.\n" ++
    "For a product that does not exist yet, give an empty list."
  | .aim =>
    (if r.entries.isEmpty then "" else numbered (r.entries.map (·.capability)) ++ "\n\n") ++
    "What does the request call wrong or missing? Quote its words. Then give the numbers of the entries that these words are about. A request for a coherent or integrated product names how the product is organized. It does not name what the product contains."
  | .situations =>
    "Who uses the product, and in which situations? One row is one person at one moment: who they are, what they have in front of them and what just happened, and what they want at that moment. Take the situations from the request, from the product and from the owner's records. Do not invent a persona."
  | .requirements =>
    (if r.entries.isEmpty then "" else "The existing product:\n" ++ numbered (r.entries.map (·.capability)) ++ "\n\n") ++
    "What must the user be able to do? Write one line for each capability, as \"The user can ...\". Give each line its source: the words of the request, quoted, or the number of the entry of the existing product that it continues. Name no screen, no control and no mechanism. Do not order the lines by an idea of your own about what the product is for."
  | .dropped =>
    "These capabilities of the existing product are the source of no line:\n" ++
    "\n".intercalate (r.uncovered.map fun i => s!"{i}. {((r.entries[i - 1]?).map (·.capability)).getD ""}") ++
    "\n\nThe lines:\n" ++ r.listed ++
    "\n\nThe owner asked for each of these capabilities once. For each entry give the number of the line that gives the user the same capability, or quote the words of the request that remove it. If neither exists, the entry needs a line: supply the requirements again with that line. A purpose that you derived is no reason to remove a capability."
  | .systems =>
    r.listed ++
    "\n\nFor each line: which system of the owner holds the things that the line is about today? Read that system now, and give the command, the path or the address where you read it. Then say what this product adds for the user over that system used directly. If it adds nothing, say so."
  | .product =>
    r.listed ++
    "\n\nState the product. paragraph: three to five sentences that its user would agree with, about what the product is for them. model: the things that the user works with, in the user's words, and how they relate. places: for each line, where in that model the user does it. excludes: what the product is not. failure: what makes it a failure for its user.\n" ++
    "The product is the lines together. If the paragraph needs an idea that no line has, the idea is yours and not the user's."
  | .precedent =>
    "Which products or conventions does the user know? Include the existing product and the owner's tools. For a UI, collect and inspect reference images from premium iOS apps that serve the same journey before choosing a model. In known, cite the app, screen and image link. In expects, explain the convention the image shows and how it serves this user. Carry these references into planning."
  | .models =>
    r.listed ++
    "\n\nGive two to four whole models of the product: different answers to how the user's things are organized and reached, not different controls. Put the simplest conventional model first. For each model: a name, the model in two sentences, the numbers of the lines that it serves badly, and its cost for the user."
  | .walkthrough =>
    numbered (r.situations.map fun s => s!"{s.who}: {s.situation}. Wants: {s.wants}") ++
    "\n\nWalk three of these situations through the model that you prefer. Use actual items of the owner, read from the owner's systems now: real names, not placeholders. Give the steps as the user takes them, one per line, and what slows the user down or what they cannot do. Write \"none\" only after you have looked for it."
  | .premortem =>
    "The owner stopped using the product one week after delivery. Give the three most likely reasons. For each reason, say what in the design answers it, or write \"open\"."
  | .assumptions =>
    "Which of your answers rests on something that you assumed, and neither read nor took from the request? For each one: if a file, a command or the product can settle it, settle it now and supply again the answer that it changes. Give here only what the owner alone can decide, each with the question to ask them. An empty list says that you found none."
  | .decision =>
    numbered (r.models.map (·.name)) ++
    "\n\nWhich model does the design take? Give its number, the reason in terms of the lines and the walks, and what the user gives up with this choice."

/-- What the gates of a workflow can do at this point. -/
def Record.notice (r : Record) : String :=
  match r.next with
  | .ask .precedent => "The product is stated. The gate product-ideation can advance framed. The question below belongs to the gate interaction-design.\n\n"
  | .done => "The gates product-ideation and interaction-design can advance.\n\n"
  | _ => ""

def Step.prompt (r : Record) : Step → String
  | .ask q =>
    r.notice ++ q.ask r ++ "\n\nAnswer with this form:\n" ++ (Json.mkObj [(q.key, template q.schema)]).pretty
  | .done => r.notice ++ "Each question has its answer. To change an answer, supply the new answer to its question. The answers after it stay where they still fit the changed record, and the program asks again for each that does not."

/-- Only the current design leaves the host. Private quotations and withdrawn
answers stay in the replay log. -/
def Record.review (r : Record) : Json :=
  let requirements := r.lines.map fun l =>
    Json.mkObj [("line", toJson l.line), ("inventory", toJson l.inventory)]
  let dropped := (r.dropped.getD []).map fun d =>
    Json.mkObj [("item", toJson d.item), ("line", toJson d.line)]
  Json.mkObj [
    ("inventory", toJson r.entries), ("aim", toJson (r.aim.map (·.entries))),
    ("situations", toJson r.situations), ("requirements", toJson requirements),
    ("dropped", toJson dropped), ("systems", toJson r.systems), ("product", toJson r.product),
    ("precedent", toJson r.precedent), ("models", toJson r.models), ("walks", toJson r.walks),
    ("reasons", toJson r.reasons), ("assumptions", toJson r.assumptions), ("decision", toJson r.decision)]

theorem review_independent_of_quotes (r : Record) (aim : String)
    (line : Line → Option String) (drop : Dropped → Option String) :
    ({ r with
       aim := r.aim.map fun a => { a with quote := aim }
       lines := r.lines.map fun l => { l with quote := line l }
       dropped := r.dropped.map (List.map fun d => { d with quote := drop d }) } : Record).review =
    r.review := by
  cases hd : r.dropped <;> simp [Record.review, Record.entries, hd, List.map_map, Function.comp_def]

/-- The design document, written from the record. -/
def Record.document (r : Record) : String :=
  let part := fun (title : String) (body : List String) =>
    if body.isEmpty then [] else ["## " ++ title ++ "\n\n" ++ "\n".intercalate body]
  let source := fun (l : Line) => match l.inventory with
    | some i => s!"existing product, entry {i}"
    | none => "request"
  "\n\n".intercalate (["# Product design"] ++
    part "Existing product" ((r.entries.zipIdx 1).map fun (e, i) =>
      s!"{i}. {e.capability} ({e.place}; {e.level}; {e.state})") ++
    part "What the request names" (r.aim.toList.map fun a =>
      if a.entries.isEmpty then "The request names no entry of the existing product." else s!"Entries {a.entries} of the existing product.") ++
    part "Users and situations" ((r.situations.zipIdx 1).map fun (s, i) =>
      s!"{i}. {s.who}: {s.situation}. Wants: {s.wants}") ++
    part "User requirements" ((r.lines.zipIdx 1).map fun (l, i) => s!"{i}. {l.line} [{source l}]") ++
    part "Entries without a line" ((r.dropped.getD []).map fun d => match d.line, d.quote with
      | some l, _ => s!"- Entry {d.item}: line {l} gives the same capability"
      | _, some _ => s!"- Entry {d.item}: the request removes it"
      | _, _ => "") ++
    part "The owner's systems" (r.systems.map fun s =>
      s!"- Line {s.item}: {s.system} (read: {s.read}). The product adds: {s.adds}") ++
    part "The product" (r.product.toList.flatMap fun p =>
      [p.paragraph, "", "Model: " ++ p.model, ""] ++ p.places.map (fun x => s!"- Line {x.item}: {x.place}") ++
      [""] ++ p.excludes.map ("- It is not: " ++ ·) ++ p.failure.map ("- It fails when: " ++ ·)) ++
    part "Expectations and precedent" (r.precedent.map fun p => s!"- {p.known}: {p.expects}") ++
    part "Models compared" ((r.models.zipIdx 1).map fun (m, i) =>
      s!"{i}. {m.name}: {m.model} Serves badly: lines {m.weak}. Cost: {m.cost}") ++
    part "Walkthrough" (r.walks.flatMap fun w =>
      [s!"Situation {w.situation}, with {", ".intercalate w.items}:"] ++ (w.steps.zipIdx 1).map (fun (s, i) => s!"  {i}. {s}") ++
      [s!"  Friction: {w.friction}", ""]) ++
    part "After one week" (r.reasons.map fun x => s!"- {x.reason} Answer: {x.answer}") ++
    part "For the owner to decide" ((r.assumptions.getD []).map fun a => s!"- {a.assumption} Question: {a.question}") ++
    part "Decision" (r.decision.toList.flatMap fun d =>
      [s!"Model {d.model}. {d.reason}"] ++ d.accepts.map ("- Given up: " ++ ·))) ++ "\n"

/-- The gate of the product statement can pass: no question that states the product is open. -/
def Record.framed (r : Record) : Bool :=
  match r.next with
  | .ask q => !q.framing
  | .done => true

def valid (run : String) : Bool := !run.isEmpty && run.all fun c => c.isAlphanum || c == '-'

def folder (run : String) : System.FilePath := System.FilePath.mk ".specify/workflows/runs" / run

def refused {α : Type} (message : String) : IO α := throw (IO.userError message)

structure Loaded where
  request : String
  entries : List Json
  record : Record

def answersIn (path : System.FilePath) : IO (List Json) := do
  if !(← path.pathExists) then return []
  IO.ofExcept (Json.parse (← IO.FS.readFile path) >>= fromJson?)

def load (run : String) : IO Loaded := do
  unless valid run do refused "Name the run by its ID."
  let top ← IO.Process.output { cmd := "git", args := #["rev-parse", "--show-toplevel"] }
  if top.exitCode != 0 then refused "Run this inside the repository of the run."
  IO.Process.setCurrentDir (System.FilePath.mk (top.stdout.trimAscii.toString))
  let source := folder run / "request.jsonl"
  unless ← source.pathExists do refused s!"Run {run} has no request.jsonl. The intake step of the run records the request."
  let request ← Records.requestText source
  let state ← IO.ofExcept (Json.parse (← IO.FS.readFile (folder run / "state.json")))
  let choice := Wire.get (Wire.get (Wire.get (Wire.get state "step_results") "intake") "output") "choice"
  let repair := choice == .str "bug"
  let path := folder run / "product.json"
  let earlier := Wire.text (Wire.get (Wire.get state "inputs") "supersedes")
  let entries ← if ← path.pathExists then answersIn path
    else if valid earlier then pure (inherited request repair (← answersIn (folder earlier / "product.json")))
    else pure []
  return { request, entries, record := ← IO.ofExcept (replay request repair entries) }

def store (run : String) (entries : List Json) (record : Record) : IO Unit := do
  IO.FS.writeFile (folder run / "product.json") ("[\n" ++ ",\n".intercalate (entries.map (·.compress)) ++ "\n]\n")
  IO.FS.writeFile (folder run / "product-design.md") record.document

def submit (run : String) (entry : Json) : IO String := do
  let found ← load run
  let record ← IO.ofExcept (found.record.add found.request entry)
  store run (found.entries ++ [entry]) record
  return record.next.prompt record

def observed (run : String) (whole : Bool) : IO Json := do
  let found ← load run
  let reached := if whole then found.record.next == Step.done else found.record.framed
  unless reached do
    refused ("The questions of the design are not all answered. The next one:\n\n" ++ found.record.next.prompt found.record)
  unless ← (folder run / "product.json").pathExists do refused "Save the accepted product answers first."
  return Json.mkObj [("answers", toJson found.entries.length), ("lines", toJson found.record.lines.length)]

def main (arguments : List String) : IO UInt32 := do
  let work : IO String := match arguments with
    | ["show", run] => do
      let found ← load run
      store run found.entries found.record
      return found.record.next.prompt found.record
    | ["answer", run] => do
      submit run (← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd)))
    | ["revise", run, question] => submit run (Json.mkObj [("revise", .str question)])
    | _ => refused "usage: speckit-flow product show RUN | speckit-flow product answer RUN < ANSWER.json | speckit-flow product revise RUN QUESTION"
  match ← work.toBaseIO with
  | .ok text =>
    IO.println text
    return 0
  | .error problem =>
    IO.eprintln (toString problem)
    return 1

end OpenMath.Product
