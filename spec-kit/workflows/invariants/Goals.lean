import SpeckitMain
import Concluded
import RegisterDesk
import Stage
import Decide
import Driver
import Tasks
import Receiving
import Research
import Occurrence
import Coordinate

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

/-- A return that the check of its phase accepts plans the number of units that this phase starts: one for the
opening and the introduction (`one-unit`), at most two for the pilots (`pilot-units`). -/
def W4_073 : Prop :=
  ∀ (limit : Nat) (stage : String) (decision next : Json) (items : List Json) (subject : Json),
    (refusal (Receiving.received (Receiving.step "one-unit") limit stage decision next items subject) = none →
      items.length = 1) ∧
    (refusal (Receiving.received (Receiving.step "pilot-units") limit stage decision next items subject) = none →
      items.length ≤ 2)

/-- A concept design that is accepted and commissions a definition is a candidate. -/
def W4_105 : Prop :=
  ∀ (receiver : Option Receiving.Step) (limit : Nat) (decision next : Json) (items : List Json) (subject : Json),
    refusal (Receiving.received receiver limit "concept" decision next items subject) = none →
      items ≠ [] → decision = .str "candidate"

/-- The refusal of a design run names another run when this one is complete, and names its resumption otherwise. -/
def W6_024 : Prop :=
  ∀ (state : Json) (reason : String), Coordinate.undelivered state = some reason →
    (get state "status" = .str "completed" →
      reason = "The design run is complete and delivered no workflow that its evaluation accepted. " ++
        "Start another design run and name it after `Design: ` in work.md") ∧
    (get state "status" ≠ .str "completed" →
      reason = "Resume the design run through its delivery decision: its last evaluation has to be complete")

/-- A design run is usable only when it is complete, its workflow is installed, and its evaluation accepted it. -/
def W6_025 : Prop :=
  ∀ state : Json, Coordinate.undelivered state = none →
    get state "status" = .str "completed" ∧
      get (get (get state "step_results") "installed") "status" = .str "completed" ∧
      get (get (get (get state "step_results") "evaluate") "output") "choice" = .str "complete"

/-- An incident that is neither the recorded one nor a part of it never settles the predicate. -/
def W6_060 : Prop :=
  ∀ (seen settings stated holder : Json),
    get (Investigation.observe seen settings stated holder) "kind" ≠ .str "predicate-unsettled" →
      ∃ rest : List Char, (text (get seen "incident")).toList = "dzackgarza/ai#141".toList ++ rest ∧
        ∀ next ∈ rest.head?, next.isDigit = false

/-- A worker of a known operation whose session ended with neither a result nor a blocker has given the operation up. -/
def W6_076 : Prop :=
  ∀ seen : Json,
    get (get (get seen "occurrence") "operation") "kind" = .str "initial-implementation" →
      get (get seen "turn") "result" = .null → get (get seen "turn") "blocker" = .null →
        get (get seen "turn") "state" = .str "ended" →
          get (Occurrence.initial seen) "kind" = .str "reclaim-exhausted"

/-- The field holds a text that is not blank. -/
def written (value : Json) (key : String) : Prop :=
  ∃ words, get value key = .str words ∧ blank words = false

/-- No two items hold one scope_id. -/
def distinct (items : List Json) : Prop :=
  items.Pairwise fun a b => ∀ id, get a "scope_id" = .str id → get b "scope_id" ≠ .str id

/-- Each item of an accepted plan of lanes has the task that its lane starts with. -/
def W4_027 : Prop :=
  ∀ (limit : Nat) (stage : String) (decision next : Json) (items : List Json) (subject : Json),
    refusal (Receiving.received (Receiving.step "lanes") limit stage decision next items subject) = none →
      ∀ item ∈ items, written item "task"

/-- An accepted plan of lanes keeps within the bound and names each lane once, so each of its items is explored. -/
def W4_028 : Prop :=
  ∀ (limit : Nat) (stage : String) (decision next : Json) (items : List Json) (subject : Json),
    refusal (Receiving.received (Receiving.step "lanes") limit stage decision next items subject) = none →
      items.length ≤ limit ∧ distinct items

/-- An accepted return of a lane either ends the lane or commissions one exploration with its question and subject. -/
def W4_030 : Prop :=
  ∀ (limit : Nat) (stage : String) (decision next : Json) (items : List Json) (subject : Json),
    refusal (Receiving.received (Receiving.step "successor") limit stage decision next items subject) = none →
      (items = [] ∧ next = .str "none") ∨
        ∃ item, items = [item] ∧ next = .str "explore" ∧ get item "action" = .str "explore" ∧ written item "task" ∧
          Receiving.object (get item "subject") = true

/-- An assessment that decides to continue names an action, whatever its receiver. -/
def W4_032 : Prop :=
  ∀ (receiver : String) (limit : Nat) (next : Json) (items : List Json) (subject : Json),
    refusal (Receiving.received (Receiving.step receiver) limit "saturation" (.str "continue") next items subject)
        = none →
      next ≠ .null ∧ ∀ word ∈ ["", "stop", "none", "close"], next ≠ .str word

/-- An accepted design of examinations holds only reviews and reconstructions, at least one review, and for each
review the four answers that its reviewer works with. -/
def W4_033 : Prop :=
  ∀ (limit : Nat) (stage : String) (decision next : Json) (items : List Json) (subject : Json),
    refusal (Receiving.received (Receiving.step "examinations") limit stage decision next items subject) = none →
      (∀ item ∈ items, get item "action" = .str "review" ∨ get item "action" = .str "reconstruct") ∧
      (∃ item ∈ items, get item "action" = .str "review") ∧
      ∀ item ∈ items, get item "action" = .str "review" → ∀ question ∈ ["mathematical_hinge", "relevant_hypotheses",
        "discriminating_construction", "outcome_interpretation"], written (get item "constraints") question

/-- An accepted design of examinations has at most one reconstruction, and it is given no candidate proof, formal
proof, construction or other material beyond the statement and its background. -/
def W4_034 : Prop :=
  ∀ (limit : Nat) (stage : String) (decision next : Json) (items : List Json) (subject : Json),
    refusal (Receiving.received (Receiving.step "examinations") limit stage decision next items subject) = none →
      (items.filter fun item => get item "action" == .str "reconstruct").length ≤ 1 ∧
      ∀ item ∈ items, get item "action" = .str "reconstruct" → ∀ material ∈ rows (get item "materials"),
        ∃ kind ∈ ["target", "statement", "definition", "background", "source", "control"],
          get material "kind" = .str kind

/-- The items of each accepted return have different scope_ids, whatever step receives them. -/
def W4_052 : Prop :=
  ∀ (receiver : String) (limit : Nat) (stage : String) (decision next : Json) (items : List Json) (subject : Json),
    refusal (Receiving.received (Receiving.step receiver) limit stage decision next items subject) = none →
      distinct items

/-- While a usage meter of the provider is full, the plan starts nothing and sends nothing: each decision is a wait
or work that the cycle does itself. -/
def W5_029 : Prop :=
  ∀ (needs : List Json) (observed : Json) (expected : List (String × String)),
    truthy (get observed "limited") = true → ∀ pair ∈ assign needs observed expected,
      get pair.2 "kind" = .str "wait" ∨ get pair.2 "kind" = .str "work"

/-- The provider's usage counts as full exactly when the meter shows no row, or a row at 100 percent or more. -/
def W5_028 : Prop :=
  ∀ fleet allocations meter agents : Json,
    Wire.get (Collect.observe fleet allocations meter agents) "limited" = .bool true ↔
      rows (get meter "rows") = [] ∨
        ∃ row ∈ rows (get meter "rows"), ∃ used : JsonNumber, get row "pct_used" = .num used ∧
          100 * (10 ^ used.exponent : Nat) ≤ used.mantissa

/-- A session whose contract, holder, parent or place is unknown, or whose holder is not the contract's, is
preserved: its work is not handed to another. -/
def W6_074 : Prop :=
  (∀ seen : Json,
    (get seen "persisted" = .null ∨ get seen "holder" = .null ∨ get seen "parent" = .null ∨
      get (get (get seen "persisted") "contract") "kind" ≠ .str "initial-implementation" ∨
      ∃ holder, get seen "holder" = .str holder ∧
        get (get (get seen "persisted") "contract") "holder" ≠ .str holder) →
        get (Occurrence.persistedDecision seen) "kind" = .str "preserve-unknown-owner") ∧
  ∀ seen : Json,
    (get seen "occurrence" = .null ∨
      get (get (get seen "occurrence") "operation") "kind" ≠ .str "initial-implementation") →
        get (Occurrence.initial seen) "kind" = .str "preserve-unknown-owner"

/-- The entry of the register is a finished review of the request. -/
def reviewed (asked entry : Json) : Prop :=
  get entry "form" = .str "review" ∧ (get entry "request" == get asked "number") = true ∧ get entry "unfinished" = .null

/-- A request has an answer only when two models have finished a review of it, and the answer accepts the work only
when each finished review of the request in the register does. -/
def W3_019 : Prop :=
  ∀ (register : List Json) (asked found : Json), Clerk.reviewOf register asked = some found →
    (∃ first ∈ register, ∃ second ∈ register, reviewed asked first ∧ reviewed asked second ∧
      Clerk.modelOf first ≠ Clerk.modelOf second) ∧
    (get found "outcome" = .str "aligned" →
      ∀ entry ∈ register, reviewed asked entry → get entry "outcome" = .str "aligned")

/-- The clerk takes a review from the reviewer's user alone, and it takes nothing else from that user. -/
def W3_020 : Prop :=
  ∀ (filer : String) (form : Clerk.Form), Clerk.files (Clerk.reviewDesk filer).role form = true →
    (form = .review ↔ filer = "agent-reviewer")

/-- A policy passes in the joint answer only when it passes in each review. -/
def W3_021a : Prop :=
  ∀ (answers : List Json) (index : Nat) (joint : Json),
    (rows (get (Clerk.jointPolicies answers) "policies"))[index]? = some joint → get joint "result" = .str "pass" →
      ∀ answer ∈ answers, ∀ own : Json, (rows (get answer "policies"))[index]? = some own →
        get own "result" = .str "pass"

/-- Each holding finding of an earlier review of the same work is put to the next review, which passes only when it
settles each of them. -/
def L8_02a : Prop :=
  (∀ (register : List Json) (asked entry finding : Json), entry ∈ register → get entry "form" = .str "review" →
    (rows (get asked "earlier")).contains (get entry "request") = true →
      finding ∈ rows (get (get entry "answer") "findings") → get finding "holding" = .bool true →
        (Clerk.natural (get entry "number"), text (get finding "id")) ∈ Clerk.held register asked) ∧
  ∀ answer : Clerk.Answer, Clerk.judge answer = .aligned → ∀ settled ∈ answer.earlier, settled = true

/-- The last step of a workflow with promises passes only when the recorded answers and the recorded order of the
steps show each promise that the step carries. -/
def W7_085a : Prop :=
  ∀ (promises : List Concluded.Said) (state : Json) (log : List Json),
    Concluded.judged promises state log = .ok () →
      ∀ p ∈ promises, p.claim.holds (Concluded.shows state log) = true

/-- The last step reads back exactly the claim that the generator wrote into it. -/
def W7_085b : Prop := ∀ claim : Paths.Claim, Concluded.read (Concluded.written claim) = some claim

/-- A name is a scope exactly when it starts with a letter or digit, has at most 160 characters, and each is a letter,
a digit, `_`, `.` or `-`. -/
def W4_110 : Prop :=
  ∀ name : String, Research.scopeId name = true ↔
    0 < name.toList.length ∧ name.toList.length ≤ 160 ∧ (∀ c ∈ name.toList.head?, c.isAlphanum = true) ∧
      ∀ c ∈ name.toList, c.isAlphanum = true ∨ c = '_' ∨ c = '.' ∨ c = '-'

/-- A cycle gets the finding that it stalled exactly when both snapshots hold the same lanes and no row of its account
moves anything. The finding names this cycle. -/
def W5_020 : Prop :=
  ∀ (cycle : String) (before after : List Monitor.Lane) (account : Json),
    (Monitor.cycleStall cycle before after account ≠ [] ↔
      (∀ lane, lane ∈ before ↔ lane ∈ after) ∧ ∀ row ∈ entries account, Cycle.moves row.2 = false) ∧
    ∀ found ∈ Monitor.cycleStall cycle before after account,
      get found "property" = .str "stalled_cycle" ∧ get found "run" = .str cycle

/-- The amount spent reaches the limit exactly when its value, a decimal fraction, is not smaller. -/
def W6_085 : Prop :=
  (∀ spent limit : JsonNumber, Occurrence.atLeast (.num spent) (.num limit) = true ↔
    limit.mantissa * (10 ^ spent.exponent : Nat) ≤ spent.mantissa * (10 ^ limit.exponent : Nat)) ∧
  ∀ value limit : Json, Occurrence.atLeast value limit = true → ∃ spent allowed, value = .num spent ∧ limit = .num allowed

/-- A commit without a run passes exactly when its author declared it trivial, or when it has paths and each lies
below the definitions. -/
def W7_063 : Prop :=
  ∀ (trivial : Bool) (paths : List String), Stage.ownPaths trivial paths = true ↔
    trivial = true ∨ paths ≠ [] ∧ ∀ path ∈ paths, path.startsWith "spec-kit/workflows/" = true

/-- A wake over an empty snapshot, or over allocations that do not name exactly the repositories of the snapshot, is
refused. When it finds nothing to do, each repository was observed and its allocation is not outstanding. -/
def W5_063a : Prop :=
  ∀ snapshot allocations : Json,
    ((entries snapshot = [] ∨ (entries snapshot).map (·.1) ≠ (entries allocations).map (·.1)) →
      Driver.actionable snapshot allocations = .error "incomplete fleet snapshot or allocation coverage") ∧
    (Driver.actionable snapshot allocations = .ok false →
      ∀ entry ∈ entries allocations, ∃ lanes, (get snapshot entry.1).getObjVal? "lanes" = .ok lanes ∧
        Driver.outstanding entry.2 lanes = false)

/-- A lane that its owner paused becomes a wait for the owner, whatever the other answers say. A review without a
separate author is reconciled first. -/
def W5_051a : Prop :=
  ∀ (lane answers repository : Json) (cycle : String) (free : Bool),
    get lane "state" = .str "blocked" → (get lane "presence" == .str "busy") = false →
    truthy (get (get answers s!"{text (get lane "key")}:pause") "value") = true →
    (get lane "workflow" == .str "review" &&
      (!truthy (get lane "author") || get lane "holder" == get lane "author")) = false →
    get (laneNeed lane answers repository cycle free) "kind" = .str "wait" ∧
      get (get (laneNeed lane answers repository cycle free) "wait") "kind" = .str "owner_pause"

/-- An accepted account has exactly one checked result for each command that the plan decided, and the host work names
exactly the decided work. -/
def W5_015a : Prop :=
  ∀ (input : Json) (accepted : List Cycle.Decision × List Cycle.Return × Json), Cycle.collect input = .ok accepted →
    let decided (kinds : List String) := ((entries (get (get input "plan") "decisions")).filter
      fun (_, d) => kinds.contains (text (get d "kind"))).map Prod.fst
    let results := (rows (get (get input "checked") "executed") ++ rows (get (get input "checked") "failed")).map
      fun row => text (get row "id")
    results.Nodup ∧ (∀ key, key ∈ results ↔ key ∈ decided ["new", "send", "start"]) ∧
      ∀ key, key ∈ (entries (get input "work")).map Prod.fst ↔ key ∈ decided ["work"]

/-- In an accepted account no two lanes share a key. -/
def W5_086a : Prop :=
  ∀ (input : Json) (accepted : List Cycle.Decision × List Cycle.Return × Json), Cycle.collect input = .ok accepted →
    ((rows (get (get input "facts") "lanes")).map fun lane => text (get lane "key")).Nodup

end OpenMath.Goals
