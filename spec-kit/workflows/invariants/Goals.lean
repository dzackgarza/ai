import SpeckitMain
import Stage
import Decide

/-!
The statements that remain to be proved about the running program.

`OpenMath.Goals.W5_031` is the statement of the entry `W5-031` of
`specs/051-workflow-invariants/invariants.tsv`. The planner owns this file. A proof unit writes
`Invariants/W5_031.lean` with one theorem of the same name, whose type is this goal, so a proof
cannot weaken the statement that it was asked for. Predicates that several goals share have
lower-case names.
-/

open Lean

namespace OpenMath.Goals

open Wire Decide

/-- The fleet facts show busy work in the repository, or a chat of it that is not idle. -/
def busy (observed : Json) (name : String) : Prop :=
  let repository := get (get observed "repositories") name
  truthy (get repository "busy") = true ∨ ∃ chat ∈ rows (get repository "chats"), get chat "state" ≠ .str "idle"

/-- Every decision comes from `settle` for a need of the plan with the same key, and it is a wait
that takes no turn when the repository of the need has a busy chat. -/
def W5_031 : Prop :=
  ∀ (needs : List Json) (observed : Json) (expected : List (String × String)),
    ∀ pair ∈ assign needs observed expected, ∃ need ∈ needs, ∃ used,
      pair = (text (get need "key"), (settle observed expected used need).1) ∧
        (busy observed (text (get need "repository")) →
          ∃ kind detail, settle observed expected used need = (waiting need kind detail, false))

end OpenMath.Goals
