import Machine

/-!
Whether a program step runs after a choice, computed from the order of the steps. The author of a
workflow says which step observes a result. That the step runs at all is not left to the author.
-/

namespace OpenMath

/-- The value of a guard where only the last choice at one gate is known. `none` is unknown. -/
def Guard.known (key value : String) : Guard → Option Bool
  | .eq k v => if k = key then some (value == v) else none
  | .neg g => (g.known key value).map (!·)
  | .both g h => match g.known key value, h.known key value with
    | some false, _ | _, some false => some false
    | some true, some true => some true
    | _, _ => none
  | .either g h => match g.known key value, h.known key value with
    | some true, _ | _, some true => some true
    | some false, some false => some false
    | _, _ => none

/-- The last choice at the gate, and whether the step has run since. -/
abbrev Seen := String × Bool

/-- Every state that this part of the workflow can end in. A path that stops the run ends nowhere. A
guard about anything but the gate can go either way. -/
def Code.after (gate step : String) : Code → List Seen → List Seen
  | .skip, states => states
  | .seq a b, states => b.after gate step (a.after gate step states)
  | .halt _, _ => []
  | .gate id first rest, states =>
    if id = gate && !states.isEmpty then (first :: rest).map (·, false) else states
  | .shell id _, states =>
    if id = step then (states.map fun state => (state.1, true)).eraseDups else states
  | .branch _ g yes no, states =>
    let key := s!"steps.{gate}.output.choice"
    (yes.after gate step (states.filter fun state => g.known key state.1 != some false)
      ++ no.after gate step (states.filter fun state => g.known key state.1 != some true)).eraseDups
  | .loop _ g more body, states =>
    let key := s!"steps.{gate}.output.choice"
    let again := fun found : List Seen => (found ++ body.after gate step
      (found.filter fun state => g.known key state.1 != some false)).eraseDups
    let rec repeated : Nat → List Seen → List Seen
      | 0, found => found
      | n + 1, found => let next := again found
        if next.length = found.length then found else repeated n next
    repeated more (body.after gate step states)

/-- On each path from this choice to the end of the run, the step runs. -/
def Code.shows (code : Code) (gate choice step : String) : Bool :=
  (code.after gate step [("", true)]).all fun state => state.1 != choice || state.2

/-- The commands of the steps can hold a file name anywhere, also below a directory. -/
def commandFiles (command : String) : List String :=
  ((command.splitToList fun c => c.isWhitespace || "/,;:()'\"`=".contains c).filter fun name =>
    [".md", ".json", ".jsonl", ".txt", ".tsv"].any fun e => name.endsWith e && name.length > e.length).eraseDups

end OpenMath
