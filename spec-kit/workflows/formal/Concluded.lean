import Paths
import Wire

/-!
The comparison of one recorded run with what its workflow promises.

`Paths.conclusion` proves each promise for the model of the engine. The engine itself is another program,
and a record can also be changed after the fact. So the last step of a workflow with promises reads the
record of its own run and holds each promise against it. The step carries the promises in its own text: a
run answers to the promises that it started with, also when the workflow has changed since.
-/

namespace OpenMath.Concluded

open Lean (Json)
open Paths
open Wire (get text)

/-- A claim in postfix order: a word for each fact, and a word for each connective after its parts. -/
def written : Claim → List (List String)
  | .fact (.is key value) => [["is", key, value]]
  | .fact (.since a b) => [["since", a, b]]
  | .no c => written c ++ [["no"]]
  | .all c d => written c ++ written d ++ [["all"]]
  | .any c d => written c ++ written d ++ [["any"]]

def readFrom : List (List String) → List Claim → Option (List Claim)
  | [], stack => some stack
  | ["is", key, value] :: rest, stack => readFrom rest (.fact (.is key value) :: stack)
  | ["since", a, b] :: rest, stack => readFrom rest (.fact (.since a b) :: stack)
  | ["no"] :: rest, c :: stack => readFrom rest (.no c :: stack)
  | ["all"] :: rest, d :: c :: stack => readFrom rest (.all c d :: stack)
  | ["any"] :: rest, d :: c :: stack => readFrom rest (.any c d :: stack)
  | _ :: _, _ => none

def read (words : List (List String)) : Option Claim :=
  match readFrom words [] with
  | some [c] => some c
  | _ => none

theorem read_from (c : Claim) : ∀ rest stack, readFrom (written c ++ rest) stack = readFrom rest (c :: stack) := by
  induction c with
  | fact f => intro rest stack; cases f <;> simp [written, readFrom]
  | no c ih => intro rest stack; simp [written, ih, readFrom]
  | all c d left right | any c d left right => intro rest stack; simp [written, left, right, readFrom]

/-- The step reads back exactly the claim that the definition states. -/
theorem read_written (c : Claim) : read (written c) = some c := by
  have h := read_from c [] []
  simp only [List.append_nil] at h
  simp [read, h, readFrom]

/-- The promises as the text that the last step carries. It holds no brace, so the engine finds no
expression to fill in. -/
def carried (promises : List Promise) : Json :=
  .arr (promises.map fun p => Json.arr #[.str p.says, Lean.toJson (written p.claim)]).toArray

structure Said where
  says : String
  claim : Claim

def parsed (carried : Json) : Except String (List Said) :=
  (Wire.rows carried).mapM fun row => match Wire.rows row with
    | [.str says, words] => do
      match read (← Lean.fromJson? words) with
      | some claim => return ⟨says, claim⟩
      | none => throw s!"This promise has no readable claim: {says}"
    | _ => throw "A promise has two parts, its sentence and its claim."

/-- The recorded value under a key, as the text that a condition compares. A value that was never recorded
is the empty text, as in the model. -/
def recorded (state : Json) (key : String) : String :=
  let found := match key.splitOn "." with
    | "steps" :: step :: path => path.foldl get (get (get state "step_results") step)
    | "inputs" :: path => path.foldl get (get state "inputs")
    | _ => .null
  match found with
  | .null => ""
  | .str s => s
  | value => value.compress

/-- The engine records a step in a loop as `loop:step:iteration`. -/
def plain (step : String) : String :=
  match (step.splitOn ":").reverse with
  | _ :: name :: _ :: _ => name
  | _ => step

/-- The step that an entry of the log reports as done. The steps of a child workflow are its own. -/
def passed (entry : Json) : Option String :=
  if get entry "workflow_id" != .null then none
  else if get entry "event" == .str "step_completed" && get entry "status" == .str "completed"
      || get entry "event" == .str "step_continue_on_error" then some (plain (text (get entry "step_id")))
  else none

/-- What the record of a run says about a fact. -/
def shows (state : Json) (log : List Json) : Fact → Bool :=
  (·.holds (recorded state) (log.filterMap passed).reverse)

def judged (promises : List Said) (state : Json) (log : List Json) : Except String Unit :=
  match promises.find? fun p => !p.claim.holds (shows state log) with
  | none => .ok ()
  | some p => .error (s!"The record of this run does not show what its workflow guarantees: {p.says} "
      ++ "The run stays open. The workflow is proved to guarantee this, so either the record was changed or the "
      ++ "engine and its model differ. Report it in the ai repository with the run ID, and supersede this run.")

/-- A run whose last step passes has a record that shows each promise. -/
theorem kept {promises : List Said} {state : Json} {log : List Json}
    (ok : judged promises state log = .ok ()) {p : Said} (member : p ∈ promises) :
    p.claim.holds (shows state log) = true := by
  unfold judged at ok
  split at ok
  · rename_i none
    simpa using List.find?_eq_none.mp none p member
  · cases ok

end OpenMath.Concluded
