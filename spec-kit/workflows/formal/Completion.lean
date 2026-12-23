import Author
import Execution

namespace OpenMath.Completion

open Execution

abbrev Values := List (String × String)

def environment (values : Values) : Env := fun k => (values.lookup k).getD ""

def validInput (env : Env) (input : Input) : Bool :=
  let value := env ("inputs." ++ input.key)
  match input with
  | .required .. => value.toList.any (!·.isWhitespace)
  | .choice _ vs => vs.contains value
  | .optional .. => true

inductive Event where
  | control
  | choose (id value : String)
  | shell (id : String) (data : Values)
  deriving Repr

def Event.receipt : Event → Receipt
  | .control => .move .control
  | .choose k v => .move (.choose k v)
  | .shell k data => .move (.success k) (environment data)

abbrev Witness := Values × List Event

def initial (w : Workflow) (inputs : Values) : Bool :=
  let env := environment inputs
  inputs.map Prod.fst == w.inputs.map (fun i => "inputs." ++ i.key) &&
    w.inputs.all (validInput env) && env "inputs.block_reason" == "" && env "$failed" == ""

def certifies (w : Workflow) (p : Witness) : Bool :=
  let env := environment p.1
  initial w p.1 &&
    match replay (start w.code env) (p.2.map Event.receipt) with
    | some (.active ⟨[], out⟩) => out "$failed" == ""
    | _ => false

def Successful (w : Workflow) : Prop :=
  ∃ (inputs : Values) (out : Env) (events : List Event), initial w inputs ∧ out "$failed" = "" ∧
    replay (start w.code (environment inputs)) (events.map Event.receipt) = some (.active ⟨[], out⟩) ∧
    Path ⟨[.run w.code], environment inputs⟩ ⟨[], out⟩

private theorem path_of_events {s t : Run} {es : List Event}
    (h : replay s (es.map Event.receipt) = some t) : Path s.current t.current := by
  induction es generalizing s with
  | nil => cases h; exact .refl
  | cons a es ih =>
    cases step : consume s a.receipt with
    | none => simp [replay, step] at h
    | some u =>
      have taken : Step s.current u.current := by
        cases a <;> exact move_step step
      exact .head taken (ih (by simpa [replay,step] using h))

theorem sound {w : Workflow} (p : Witness) (h : certifies w p) : Successful w := by
  simp only [certifies, Bool.and_eq_true] at h
  obtain ⟨valid, done⟩ := h
  split at done
  · rename_i out reached
    exact ⟨p.1, out, p.2, valid, beq_iff_eq.mp done, reached, path_of_events reached⟩
  · contradiction

private def assignments (fields : List (String × List String)) : List Values :=
  fields.foldr (fun (k,vs) tails => vs.flatMap fun v => tails.map ((k,v) :: ·)) [[]]

private def alternatives (atoms : Values) (k : String) : List String :=
  (atoms.filterMap fun (key,v) => if key == k then some v else none).eraseDups

private def starts (w : Workflow) : List Values :=
  assignments <| w.inputs.map fun input =>
    let k := "inputs." ++ input.key
    (k, match input with
    | .required .. => alternatives w.code.atoms k ++ ["witness"]
    | .choice _ vs => vs
    | .optional _ v => (v :: alternatives w.code.atoms k).eraseDups)

private def candidates (atoms : Values) (f : Frame) : List Event :=
  match f with
  | .run (.halt _) => []
  | .run (.gate k x xs) => (x :: xs).map (.choose k ·)
  | .run (.shell k _) =>
    let keys := (atoms.map Prod.fst).eraseDups.filter (·.startsWith ("steps." ++ k ++ ".output."))
    let values := assignments (keys.map fun key => (key, alternatives atoms key ++ [""]))
    values.map (.shell k ·)
  | _ => [.control]

private def seek (atoms : Values) (short : Bool) : Nat → Run → Option (List Event)
  | _, .active ⟨[], env⟩ => if env "$failed" == "" then some [] else none
  | _, .held _ => none
  | 0, _ => none
  | n+1, .active ⟨f :: rest, env⟩ =>
    let options : List Event := match f with
      | .test _ g (_+1) _ => if short && g.eval env then [] else [.control]
      | _ => candidates atoms f
    options.findSome? fun e => do
      let t ← consume (.active ⟨f :: rest, env⟩) e.receipt
      return e :: (← seek atoms short n t)

def find? (w : Workflow) : Option Witness :=
  let c := w.code
  let atoms := c.atoms.eraseDups
  [true, false].findSome? fun short => (starts w).findSome? fun vals => do
    let steps ← seek atoms short c.cost (start c (environment vals))
    let p := (vals, steps)
    if certifies w p then some p else none

def certificate (w : Workflow) : Except String String := do
  let some p := find? w | throw s!"no successful control path found for {w.id}"
  return "theorem successful : Completion.Successful workflow :=\n  Completion.sound " ++
    reprStr p ++ " (by decide +kernel)"

end OpenMath.Completion
