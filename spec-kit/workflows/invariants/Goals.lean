import SpeckitMain
import Stage
import Decide
import Tasks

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

/-- The plan has one decision for each key, so none is lost when `plan.json` is written. -/
def W5_032a : Prop :=
  ∀ (needs : List Json) (observed : Json) (expected : List (String × String)),
    ((assign needs observed expected).map Prod.fst).Nodup

/-- A decision that is not a wait has the key that the plan expects for the repository of its need,
and no earlier need of the plan took the turn of that repository. The keys of a plan are distinct
(`W5_032a`), so at most one decision of a plan acts on a repository. -/
def W5_032b : Prop :=
  ∀ (needs : List Json) (observed : Json) (expected : List (String × String)),
    ∀ pair ∈ assign needs observed expected, ∃ need ∈ needs, ∃ used,
      pair = (text (get need "key"), (settle observed expected used need).1) ∧
        ((∃ kind detail, pair.2 = waiting need kind detail) ∨
          (expected.lookup (text (get need "repository")) = some pair.1 ∧
            text (get need "repository") ∉ used))

/-- Every lane of a repository in the facts has a decision in the plan. -/
def W5_032c : Prop :=
  ∀ (observed answers attempts : Json) (run : System.FilePath) (name : String) (repository lane : Json),
    (name, repository) ∈ entries (get observed "repositories") →
      lane ∈ rows (get observed "lanes") → get lane "repository" = .str name →
        ((orderedDecisions observed answers attempts run).lookup (text (get lane "key"))).isSome = true

/-- A commission that states an accepted assessment is sealed only if the run holds this assessment. -/
def W6_065 : Prop :=
  ∀ (order decision judged : Json),
    get (get order "admission") "kind" = .str "accepted-independent-assessment" →
      Investigation.sealable order decision judged = none →
        (judged == .null) = false ∧ (judged == get order "admission") = true

/-- When the order check accepts the prerequisites and a node is unfinished, some unfinished node
has no unfinished prerequisite. -/
def W1_084a : Prop :=
  ∀ (kind : String) (nodes : List String) (edges : List (String × String)) (complete : String → Bool),
    Tasks.sorted kind nodes edges = .ok () → (∃ node ∈ nodes, complete node = false) →
      ∃ node, complete node = false ∧ (node ∈ nodes ∨ ∃ edge ∈ edges, edge.1 = node) ∧
        ∀ edge ∈ edges, edge.2 = node → complete edge.1 = true

end OpenMath.Goals
