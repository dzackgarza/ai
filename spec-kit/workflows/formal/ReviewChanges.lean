import Wire

/-!
What a follow-up review of documents reads first: the change of the reviewed files since the request
of the last answered review. The reader's program asks the two decisions here and writes the listing
into the folder of the reviewer.
-/

namespace OpenMath.ReviewChanges

open Lean Wire

/-- One line of the comparison of two texts. -/
inductive Edit where
  | keep (line : String)
  | drop (line : String)
  | add (line : String)
  deriving Repr, DecidableEq, Inhabited

def Edit.old : Edit → Option String
  | .keep line | .drop line => some line
  | .add _ => none

def Edit.new : Edit → Option String
  | .keep line | .add line => some line
  | .drop _ => none

def Edit.changed : Edit → Bool
  | .keep _ => false
  | _ => true

/-- The comparison of two texts line by line. Where the next lines differ, drops says whether the
    old line goes first; it gets the numbers of lines that follow on each side. -/
def walk (drops : Nat → Nat → Bool) : List String → List String → List Edit
  | [], new => new.map .add
  | old, [] => old.map .drop
  | x :: old, y :: new =>
    if x = y then .keep x :: walk drops old new
    else if drops old.length new.length then .drop x :: walk drops old (y :: new)
    else .add y :: walk drops (x :: old) new
termination_by old new => old.length + new.length

theorem old_keep (line : String) (rest : List Edit) :
    (Edit.keep line :: rest).filterMap Edit.old = line :: rest.filterMap Edit.old := rfl
theorem old_drop (line : String) (rest : List Edit) :
    (Edit.drop line :: rest).filterMap Edit.old = line :: rest.filterMap Edit.old := rfl
theorem old_add (line : String) (rest : List Edit) :
    (Edit.add line :: rest).filterMap Edit.old = rest.filterMap Edit.old := rfl
theorem new_keep (line : String) (rest : List Edit) :
    (Edit.keep line :: rest).filterMap Edit.new = line :: rest.filterMap Edit.new := rfl
theorem new_drop (line : String) (rest : List Edit) :
    (Edit.drop line :: rest).filterMap Edit.new = rest.filterMap Edit.new := rfl
theorem new_add (line : String) (rest : List Edit) :
    (Edit.add line :: rest).filterMap Edit.new = line :: rest.filterMap Edit.new := rfl

theorem adds_old (lines : List String) : (lines.map Edit.add).filterMap Edit.old = [] := by
  induction lines with
  | nil => rfl
  | cons line rest step => rw [List.map_cons, old_add, step]

theorem adds_new (lines : List String) : (lines.map Edit.add).filterMap Edit.new = lines := by
  induction lines with
  | nil => rfl
  | cons line rest step => rw [List.map_cons, new_add, step]

theorem drops_old (lines : List String) : (lines.map Edit.drop).filterMap Edit.old = lines := by
  induction lines with
  | nil => rfl
  | cons line rest step => rw [List.map_cons, old_drop, step]

theorem drops_new (lines : List String) : (lines.map Edit.drop).filterMap Edit.new = [] := by
  induction lines with
  | nil => rfl
  | cons line rest step => rw [List.map_cons, new_drop, step]

/-- The kept and the dropped lines are the old text, whatever order the choice takes. -/
theorem walk_old (drops : Nat → Nat → Bool) (old new : List String) :
    (walk drops old new).filterMap Edit.old = old := by
  fun_induction walk drops old new <;>
    first | exact adds_old _ | exact drops_old _ | simp_all [old_keep, old_drop, old_add]

/-- The kept and the added lines are the new text. -/
theorem walk_new (drops : Nat → Nat → Bool) (old new : List String) :
    (walk drops old new).filterMap Edit.new = new := by
  fun_induction walk drops old new <;>
    first | exact adds_new _ | exact drops_new _ | simp_all [new_keep, new_drop, new_add]

/-- A text compared with itself has no changed line. -/
theorem walk_same (drops : Nat → Nat → Bool) (lines : List String) :
    walk drops lines lines = lines.map .keep := by
  induction lines with
  | nil => simp [walk]
  | cons line rest step => simp [walk, step]

/-- The longest common part of each pair of ends: row r, place s holds its length for the last r old
    lines and the last s new lines. -/
def table (old new : Array String) : Array (Array Nat) := Id.run do
  let mut rows := #[Array.replicate (new.size + 1) 0]
  for r in [1:old.size + 1] do
    let above := rows[r - 1]!
    let mut row := #[0]
    for s in [1:new.size + 1] do
      row := row.push (if old[old.size - r]! == new[new.size - s]! then above[s - 1]! + 1
        else max above[s]! row[s - 1]!)
    rows := rows.push row
  return rows

/-- Above this many pairs of lines the comparison drops the old lines before it adds the new ones. -/
def largest : Nat := 4000000

def script (old new : List String) : List Edit :=
  if old.length * new.length > largest then walk (fun _ _ => true) old new
  else
    let lengths := table old.toArray new.toArray
    walk (fun r s => lengths[r]![s + 1]! ≥ lengths[r + 1]![s]!) old new

/-- The listing accounts for both texts: its kept and dropped lines are the old one, and its kept
    and added lines are the new one. -/
theorem script_exact (old new : List String) :
    (script old new).filterMap Edit.old = old ∧ (script old new).filterMap Edit.new = new := by
  unfold script
  split <;> exact ⟨walk_old .., walk_new ..⟩

theorem script_same (lines : List String) : script lines lines = lines.map .keep := by
  unfold script
  split <;> exact walk_same ..

def lines (text : String) : List String :=
  let parts := text.splitOn "\n"
  if parts.getLast? == some "" then parts.dropLast else parts

def around : Nat := 3

structure Hunk where
  old : Nat
  new : Nat
  dropped : Nat := 0
  added : Nat := 0
  body : String := ""

def Hunk.take (hunk : Hunk) : Edit → Hunk
  | .keep line => { hunk with dropped := hunk.dropped + 1, added := hunk.added + 1, body := hunk.body ++ " " ++ line ++ "\n" }
  | .drop line => { hunk with dropped := hunk.dropped + 1, body := hunk.body ++ "-" ++ line ++ "\n" }
  | .add line => { hunk with added := hunk.added + 1, body := hunk.body ++ "+" ++ line ++ "\n" }

def Hunk.text (hunk : Hunk) : String :=
  let first := fun before count => if count == 0 then before else before + 1
  s!"@@ -{first hunk.old hunk.dropped},{hunk.dropped} +{first hunk.new hunk.added},{hunk.added} @@\n" ++ hunk.body

/-- The changed lines of one file with three lines around each, in the unified form. -/
def hunks (name : String) (edits : Array Edit) : String := Id.run do
  let mut out := s!"--- earlier/{name}\n+++ files/{name}\n"
  let mut old := 0
  let mut new := 0
  let mut hunk : Option Hunk := none
  for place in [0:edits.size] do
    let edit := edits[place]!
    let near := (List.range (2 * around + 1)).any fun step =>
      place + step ≥ around && ((edits[place + step - around]?).map Edit.changed).getD false
    if near then
      hunk := some ((hunk.getD { old, new }).take edit)
    else if let some found := hunk then
      out := out ++ found.text
      hunk := none
    if edit.old.isSome then old := old + 1
    if edit.new.isSome then new := new + 1
  if let some found := hunk then out := out ++ found.text
  return out

def part (name : String) (edits : List Edit) : String :=
  if edits.any Edit.changed then hunks name edits.toArray else ""

def listing (name before after : String) : String := part name (script (lines before) (lines after))

theorem keeps_unchanged (found : List String) : (found.map Edit.keep).any Edit.changed = false := by
  induction found with
  | nil => rfl
  | cons line rest step => simp [Edit.changed]

/-- A file that did not change is not in the listing. -/
theorem unchanged_is_silent (name text : String) : listing name text text = "" := by
  unfold listing part
  rw [script_same, keeps_unchanged]
  rfl

/-- The listing of all files of the two requests, by name. A file that only one request has is new or
    removed as a whole. -/
def changes (before after : Json) : String :=
  let names := ((entries before ++ entries after).map (·.1)).eraseDups.mergeSort
  "".intercalate (names.map fun name => listing name (text (get before name)) (text (get after name)))

/-- The phases whose requests are documents. -/
def documents : List String := ["design", "spec", "plan", "analysis", "decomposition", "definition"]

/-- The files that the last answered review of this work read. earlier holds the entries of the
    earlier requests and of their reviews. A research request and a contribution get none, and so
    does a request without an answered review before it. -/
def since (subject : Json) (earlier : List Json) : Option Json :=
  if !documents.contains (text (get subject "phase")) || truthy (get subject "policies") then none
  else
    let answered := earlier.filterMap fun entry =>
      if truthy (get entry "reviewer") then (get entry "request").getNat?.toOption else none
    let asked := earlier.filterMap fun entry => do
      let number ← (get entry "number").getNat?.toOption
      if get entry "form" == .str "request" && answered.contains number then
        some (number, get (get entry "subject") "files") else none
    (asked.foldl (fun (last : Option (Nat × Json)) found =>
      if last.all (·.1 < found.1) then some found else last) none).map (·.2)

theorem research_has_no_listing (subject : Json) (earlier : List Json) (research : truthy (get subject "policies") = true) :
    since subject earlier = none := by
  simp [since, research]

theorem first_request_has_no_listing (subject : Json) : since subject [] = none := by
  simp [since]

end OpenMath.ReviewChanges
