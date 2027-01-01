import SpeckitMain
import UnitLifeProof
import Cycle
import Orchestrator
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
import Shell
import Definitions.CoordinateWorkstream
import Definitions.HourlyGithubImplementation
import Definitions.MathematicalMonograph
import Definitions.OwnerSdd
import Definitions.SourceTransfer
import Definitions.SystemicInvestigation
import Definitions.WorkflowDesign
import Definitions.Writing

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
        "Start another design run and record its ID under `design` in work.json") ∧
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

/-- Each holding finding of an earlier review of the same work is put to the next review, and to each later one until
the reviewers of one later request all answer that it is settled. A review passes only when it settles each finding
that was put to it. -/
def L8_02a : Prop :=
  (∀ (register : List Json) (asked entry finding : Json), entry ∈ register → get entry "form" = .str "review" →
    (rows (get asked "earlier")).contains (get entry "request") = true →
      finding ∈ rows (get (get entry "answer") "findings") → get finding "holding" = .bool true →
        Clerk.settledSince register asked
            ⟨get entry "request", Clerk.natural (get entry "number"), text (get finding "id"), finding⟩ = false →
          (Clerk.natural (get entry "number"), text (get finding "id")) ∈ Clerk.held register asked) ∧
  (∀ (register : List Json) (asked : Json) (found : Clerk.Raised),
    (∀ request ∈ rows (get asked "earlier"), Clerk.natural request ≤ Clerk.natural found.request) →
      Clerk.settledSince register asked found = false) ∧
  ∀ answer : Clerk.Answer, Clerk.judge answer = .aligned → ∀ settled ∈ answer.earlier, settled = true

/-- When the newest finished review of the documents of a run refused them, each request for that kind of document is
among the earlier ones of the contribution, and those for the design, the specification and the plan are also among the
earlier ones of the analysis. So L8-02a puts their holding findings to a later reviewer. -/
def L12_02 : Prop :=
  ∀ (register : List Json) (subject newest entry : Json) (phase : String),
    (get subject "phase" = .str "contribution" ∧ phase ∈ ["design", "spec", "plan", "analysis", "decomposition"]
      ∨ get subject "phase" = .str "analysis" ∧ phase ∈ ["design", "spec", "plan"]) →
      ((register.filter fun e => get e "form" == .str "request" && get (get e "subject") "phase" == .str phase
        && Clerk.ofRuns subject e).reverse.findSome? (Clerk.reviewOf register)) = some newest →
      get newest "outcome" = .str "adverse" →
        entry ∈ register → get entry "form" = .str "request" → get (get entry "subject") "phase" = .str phase →
          Clerk.ofRuns subject entry = true → entry ∈ Clerk.precedingFor register subject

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

/-- A merge sets each listed field, the last value of a repeated field wins, and every other field stays. -/
def R_001 : Prop :=
  ∀ (fields new : List (String × Json)) (key : String),
    get (merge (Json.mkObj fields) new) key =
      ((new.reverse.lookup key).getD (get (Json.mkObj fields) key))

/-- A character that the planner leaves unquoted is an ASCII letter, an ASCII digit or one of `_ @ % + = : , . / -`. So no
character that the shell reads as a sign is left unquoted. -/
def R_006 : Prop :=
  ∀ c : Char, plain c = true ↔
    ('a' ≤ c ∧ c ≤ 'z') ∨ ('A' ≤ c ∧ c ≤ 'Z') ∨ ('0' ≤ c ∧ c ≤ '9') ∨ c ∈ "_@%+=:,./-".toList

/-- The list of the fields that name the subject of a need holds no field twice. -/
def R_012 : Prop :=
  identifiers.Nodup

/-- The subject of a need holds exactly the identifying fields that the need has, in their fixed order, with their values. -/
def R_013 : Prop :=
  ∀ need : Json, (subject need).map Prod.fst = identifiers.filter (Collect.has need) ∧
    ∀ pair ∈ subject need, get need pair.1 = pair.2

/-- A wait keeps every identifying field of its need, states its kind and its evidence, and holds no command. -/
def R_014 : Prop :=
  ∀ (need : Json) (kind detail : String),
    (∀ field ∈ identifiers, get (waiting need kind detail) field = get need field) ∧
    get (waiting need kind detail) "kind" = .str "wait" ∧
    get (get (waiting need kind detail) "wait") "kind" = .str kind ∧
    get (get (waiting need kind detail) "wait") "evidence" = .str detail ∧
    get (waiting need kind detail) "command" = .null

/-- A reconciliation is a decision of kind `work` whose text holds the reason; every other field of the need stays. -/
def R_015 : Prop :=
  ∀ (fields : List (String × Json)) (reason : String),
    let decision := reconciliation (Json.mkObj fields) reason
    get decision "kind" = .str "work" ∧
    (∃ before after, get decision "work" = .str (before ++ reason ++ after)) ∧
    ∀ key, key ≠ "kind" → key ≠ "work" → get decision key = get (Json.mkObj fields) key

/-- Whatever the answers say, the decision about a lane names the key and the repository of that lane. -/
def R_016 : Prop :=
  ∀ (lane answers repository : Json) (cycle : String) (free : Bool),
    let decision := laneNeed lane answers repository cycle free
    get decision "key" = .str (text (get lane "key")) ∧
      get decision "repository" = get lane "repository"

/-- A need of an unknown kind becomes a wait. -/
def R_020 : Prop :=
  ∀ (observed need : Json) (expected : List (String × String)) (used : List String),
    (∀ kind ∈ ["wait", "work", "new", "send", "start", "recover"], get need "kind" ≠ .str kind) →
    ∃ kind detail, (settle observed expected used need).1 = waiting need kind detail

/-- A need for a new session becomes a wait or a reconciliation while the repository has no chat, or a chat that is not
bound to an agent. -/
def R_021 : Prop :=
  ∀ (observed need : Json) (expected : List (String × String)) (used : List String),
    get need "kind" = .str "new" →
    (let chats := rows (get (get (get observed "repositories") (text (get need "repository"))) "chats")
     chats = [] ∨ ∃ chat ∈ chats, bound chat = false) →
    (∃ kind detail, (settle observed expected used need).1 = waiting need kind detail) ∨
      ∃ reason, (settle observed expected used need).1 = reconciliation (Json.mkObj (subject need)) reason

/-- The last need with a key decides what is done for that key. -/
def R_022 : Prop :=
  ∀ (before after : List Json) (need observed : Json) (expected : List (String × String)),
    (∀ later ∈ after, text (get later "key") ≠ text (get need "key")) →
    ∃ used, (assign (before ++ need :: after) observed expected).lookup (text (get need "key"))
      = some (settle observed expected used need).1

/-- The maintenance candidates that stay are those that replace no paused run, in their order. -/
def R_023 : Prop :=
  ∀ (observed answers : Json) (candidate : Json), (admissible observed answers).Sublist
      (rows (get (get observed "maintenance") "candidates")) ∧
    (candidate ∈ admissible observed answers ↔ candidate ∈ rows (get (get observed "maintenance") "candidates") ∧
      ¬ ∃ lane ∈ rows (get observed "lanes"), truthy (get candidate "supersedes") = true ∧
        (get lane "run_id" == get candidate "supersedes") = true ∧
        truthy (get (get answers s!"{shown (get lane "key")}:pause") "value") = true)

/-- The maintenance need goes to the chat that the resumed lane or an admissible candidate names, and only when exactly one
observed repository has the project that this target names. -/
def R_024 : Prop :=
  ∀ observed answers need : Json, maintenanceNeed observed answers = some need →
    ∃ target name : String,
      ((∃ lane ∈ rows (get observed "lanes"),
          target = s!"{project (shown (get lane "repository"))}/{shown (get lane "holder")}") ∨
        ∃ candidate ∈ admissible observed answers, target = shown (get candidate "target")) ∧
      ((entries (get observed "repositories")).map Prod.fst).filter
        (fun name => project name == (target.splitOn "/").headD "") = [name] ∧
      get need "repository" = .str name ∧ get need "kind" = .str "send" ∧
      get need "chat" = .str ("/".intercalate ((target.splitOn "/").drop 1))

/-- Placing a need replaces the one with the same key where it stands, or adds it at the end, and changes nothing else. -/
def R_026 : Prop :=
  ∀ (order : Decide.Ordering) (need : Json),
    let key := text (get need "key")
    let after := place order need
    (∀ name, after.needs.lookup name = if name = key then some need else order.needs.lookup name) ∧
      after.needs.map Prod.fst = (if key ∈ order.needs.map Prod.fst then order.needs.map Prod.fst
        else order.needs.map Prod.fst ++ [key]) ∧
      after.expected = order.expected ∧ after.dependencies = order.dependencies

/-- A repository goes without a wait for an agent only when it has none and each of its lanes repairs the disk. -/
def R_027 : Prop :=
  ∀ (repository base : Json) (lanes : List Json),
    (unassigned repository base lanes = none ↔ truthy (get repository "agent") = false ∧
      ∀ lane ∈ lanes, get lane "workflow" = .str "disk-repair") ∧
    ∀ decision, unassigned repository base lanes = some decision →
      (∃ detail, decision = waiting base "agent" detail) ∨ ∃ reason, decision = reconciliation base reason

/-- `absent` gives the stored value of a field that is there, and the empty text for a field that is not. -/
def R_034 : Prop :=
  ∀ (record : Json) (field : String),
    (Collect.has record field = true → record.getObjVal? field = .ok (absent record field)) ∧
    (Collect.has record field = false → absent record field = .str "")

/-- A value that counts as false adds no characters to a command, and any other value adds its shown text. -/
def R_005 : Prop :=
  Decide.word .null = "" ∧ Decide.word (.bool false) = "" ∧ Decide.word (.str "") = "" ∧ Decide.word (.arr #[]) = "" ∧
    (∀ held, held.isEmpty = true → Decide.word (.obj held) = "") ∧ (∀ held, held.mantissa = 0 → Decide.word (.num held) = "") ∧
    ∀ value : Json, truthy value = true → Decide.word value = Decide.shown value

/-- With no stopped run, the decisions stay as they are: no monitor decision is added and none is removed. -/
def R_031 : Prop :=
  ∀ decisions : List (String × Json), Decide.supervised [] decisions = decisions

/-- A chat counts as bound to an agent exactly when its reference names a team, a project and a session, each as text that is
not blank, and the session is that chat. -/
def R_018 : Prop :=
  ∀ row : Json, Decide.bound row = true ↔
    (∀ field ∈ ["team", "project", "session"], ∃ name : String, get (get row "ref") field = .str name ∧ Orchestrator.located (.str name) = true) ∧
      (get (get row "ref") "session" == get row "chat") = true

/-- A session name is not empty and holds only ASCII letters, ASCII digits, `_`, `.` and `-`. -/
def R_019 : Prop :=
  ∀ chat : String, Decide.sessionName chat = true ↔ chat ≠ "" ∧ ∀ c ∈ chat.toList,
    ('a' ≤ c ∧ c ≤ 'z') ∨ ('A' ≤ c ∧ c ≤ 'Z') ∨ ('0' ≤ c ∧ c ≤ '9') ∨ c = '_' ∨ c = '.' ∨ c = '-'

/-- A new producer is sent with a number one above the count of the deliveries that the record holds for its key. -/
def R_025 : Prop :=
  ∀ (need repository answers attempts : Json) (lanes : List Json) (cycle : String),
    (∀ lane ∈ lanes, (get lane "work_unit" == get (get need "claim") "identity") = false) →
    truthy (get (get need "claim") "recursive") = false →
    (∀ lane ∈ lanes, truthy (get lane "holder") = true → get lane "presence" = .str "idle") →
    let decision := Decide.producer need lanes repository answers attempts cycle
    get decision "kind" = .str "send" ∧
    get decision "attempt" = toJson
      ((rows (get attempts s!"{shown (get need "repository")}:{shown (get (get need "claim") "identity")}")).length + 1)

/-- The text of a monitor decision names every stopped run with its property, project, workflow, unit, state and step, and the
decision goes to the repository that holds the workflows. -/
def R_030 : Prop :=
  ∀ stopped : List Json,
    get (Decide.monitorNeed stopped) "key" = .str Cycle.supervision ∧ get (Decide.monitorNeed stopped) "kind" = .str "work" ∧
    get (Decide.monitorNeed stopped) "repository" = .str "dzackgarza/ai" ∧ get (Decide.monitorNeed stopped) "checkout" = .str "." ∧
    ∀ hold ∈ stopped, ∃ before after, get (Decide.monitorNeed stopped) "work" = .str (before ++
      s!"{shown (get hold "property")}: {shown (get hold "project")} run {shown (get hold "run")} ({shown (get hold "workflow")}, {shown (get hold "unit")}, {shown (get hold "state")} at {shown (get hold "step")})" ++ after)

/-- The watched part of a record tells a field that is `null` from one that is text and from one that is absent or neither. -/
def R_033 : Prop :=
  ∀ (record : Json) (field : Supervision.Field),
    (Decide.projection record field = some none ↔ record.getObjVal? field.key = .ok .null) ∧
    ∀ value : String, Decide.projection record field = some (some value) ↔ record.getObjVal? field.key = .ok (.str value)

/-- An act that the fresh look at the provider lets through has the chats that the plan was made for: the same sessions for a new
one, and for every other act exactly one chat with the reference of the need. -/
def R_035 : Prop :=
  ∀ (need observed native : Json) (fleet : List Json) (limited : Bool) (expected : String),
    Decide.effectEnabled need observed fleet native limited expected = true →
    let chats := fleet.filter fun row => get (get row "repository") "repository" == get need "repository"
    let sessions := chats.map fun row => get (get row "ref") "session"
    (get need "kind" = .str "new" →
      (∀ session ∈ sessions, (rows (get need "sessions")).contains session = true) ∧
        ∀ session ∈ rows (get need "sessions"), sessions.contains session = true) ∧
    (get need "kind" ≠ .str "new" →
      truthy (get need "ref") = true ∧ (get (get need "ref") "session" == get need "chat") = true ∧
        ∃ chat, (chats.filter fun row => get row "ref" == get need "ref") = [chat])

/-- Whatever the facts say, each need that a repository adds to the order names that repository. The hypothesis on the lanes
holds for every record that the JSON reader makes. -/
def R_028 : Prop :=
  ∀ (observed answers attempts : Json) (run : System.FilePath) (maintained chosen : Bool) (order : Decide.Ordering)
      (name : String) (repository : Json),
    (∀ lane ∈ rows (get observed "lanes"), ∀ held, lane = .obj held → held.WF) →
    ∃ placed : List Json, (∀ need ∈ placed, get need "repository" = .str name) ∧
      (Decide.orderRepository observed answers attempts run maintained chosen order name repository).needs =
        (placed.foldl Decide.place order).needs

/-- A value that a command carries is one argument of `sh`, character for character. -/
def R_007 : Prop := ∀ value : String, Shell.reads (Decide.quote value) value

/-- A joined command gives `sh` exactly its words: none is split, joined, dropped or changed. -/
def R_008 : Prop := ∀ command : List String, Shell.words (Decide.join command) = some command

/-- The line for a worker holds the update of the workflows, one `cd` into the checkout and the command, in this order, and
`sh` reads the checkout and each word of the command as they are. The checkout may begin with `..`, as that of a sibling
worktree does. -/
def R_011 : Prop :=
  ∀ (checkout : String) (command : List String), ∃ place line : String,
    Decide.worker checkout command =
      "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/" ++ place ++ " && " ++ line ∧
    Shell.reads place checkout ∧ Shell.words line = some command

/-- The command that allocates work to a repository holds the path of the lanes, the name of the repository and its project each
as one argument, whatever signs they contain. -/
def R_017 : Prop :=
  ∀ (name : String) (repository answers : Json) (run : System.FilePath) (order : Nat) (need : Json),
    Decide.repositoryNeed name repository answers run order = some need → get need "kind" = .str "start" →
    ∃ lanes repo project : String,
      get need "command" = .str ("line=\"$(speckit-flow allocate --lanes " ++ lanes ++ " " ++ repo ++
        " --holder @CHAT@)\" && openmath-status say --if-idle --json " ++ project ++ "/@CHAT@ \"$line\"") ∧
      Shell.reads lanes (run / "openmath-lanes.json").toString ∧ Shell.reads repo name ∧
      Shell.reads project (Decide.project name)

/-- A text is shown as it is, without quotes, so `shown` protects nothing from the shell; any other value is shown as `repr`
writes it. -/
def R_004 : Prop :=
  (∀ value : String, Decide.shown (.str value) = value) ∧
    ∀ value : Json, (∀ held, value ≠ .str held) → Decide.shown value = Decide.repr value

/-- Every monitor decision goes to the repository that holds the workflows. -/
def R_029 : Prop :=
  Decide.graphOwner = "dzackgarza/ai" ∧
    ∀ stopped : List Json, get (Decide.monitorNeed stopped) "repository" = .str Decide.graphOwner

/-- Every call that is not one of the four commands of the planner goes to the collector with its arguments unchanged. -/
def R_043 : Prop :=
  ∀ arguments : List String,
    (∀ run, arguments ≠ ["decide", run]) → (∀ run, arguments ≠ ["attempts", run]) →
      (∀ run key, arguments ≠ ["confirm-effect", run, key]) → (∀ run key, arguments ≠ ["check-effect", run, key]) →
        Decide.main arguments = Collect.main arguments

/-- By the log of a run, the step `a` took place, and the step `b` has not taken place after it. -/
def later (log : List Json) (a b : String) : Prop :=
  a ∈ (log.filterMap Concluded.passed).reverse.takeWhile (· != b)

/-- The last answer at a gate, as the record of the run holds it. -/
def answer (state : Json) (gate : String) : String := Concluded.recorded state ("steps." ++ gate ++ ".output.choice")

/-- The last value that a program printed under a name, as the record of the run holds it. -/
def output (state : Json) (step name : String) : String :=
  Concluded.recorded state ("steps." ++ step ++ ".output.data." ++ name)

/-- A coordination run ends only when the outcome was verified, checked and entered in the portfolio after the last look at the
capacity. The last step of the workflow refuses every other record. -/
def W6_021 : Prop :=
  ∀ (promises : List Concluded.Said) (state : Json) (log : List Json),
    Concluded.parsed (Concluded.carried Definitions.CoordinateWorkstream.workflow.guarantees) = .ok promises →
      Concluded.judged promises state log = .ok () →
        answer state "verify" = "fulfilled" ∧ output state "check-fulfilled" "established" = "true" ∧
          later log "verify" "check-capacity" ∧ later log "check-fulfilled" "verify" ∧
          later log "portfolio-exit" "check-fulfilled"

/-- An hourly run ends only when the issue selected last was bound, prepared, executed, verified and cleaned up, in this order. -/
def W6_039 : Prop :=
  ∀ (promises : List Concluded.Said) (state : Json) (log : List Json),
    Concluded.parsed (Concluded.carried Definitions.HourlyGithubImplementation.workflow.guarantees) = .ok promises →
      Concluded.judged promises state log = .ok () →
        output state "verify-publication" "verified" = "true" ∧ later log "bind" "select" ∧ later log "prepare" "bind" ∧ later log "execute" "prepare" ∧
          later log "verify-publication" "execute" ∧ later log "cleanup" "verify-publication"

/-- An investigation ends only when its last pass, which begins with `authority`, delivered a diagnosis that was asked for, or
sealed a repair, verified it and checked its delivery. -/
def W6_001 : Prop :=
  ∀ (promises : List Concluded.Said) (state : Json) (log : List Json),
    Concluded.parsed (Concluded.carried Definitions.SystemicInvestigation.workflow.guarantees) = .ok promises →
      Concluded.judged promises state log = .ok () →
        (answer state "isolate-root-cause" = "diagnosis-only" ∧ later log "diagnosis-delivery" "authority") ∨
          (answer state "verify-enforcement" = "verified" ∧ later log "seal-commission" "authority" ∧
            later log "verify-enforcement" "seal-commission" ∧ later log "check-delivery" "verify-enforcement")

/-- A design run ends only with the answer `complete` at the evaluation, given after the last diagnosis and the last change. -/
def W6_011 : Prop :=
  ∀ (promises : List Concluded.Said) (state : Json) (log : List Json),
    Concluded.parsed (Concluded.carried Definitions.WorkflowDesign.workflow.guarantees) = .ok promises →
      Concluded.judged promises state log = .ok () →
        answer state "evaluate" = "complete" ∧ later log "evaluate" "diagnose" ∧ later log "evaluate" "implement" ∧
          later log "evaluate" "bind"

/-- The last step refuses a design run whose last evaluation is not `complete`, however many passes it took. -/
def W6_012 : Prop :=
  ∀ (promises : List Concluded.Said) (state : Json) (log : List Json),
    Concluded.parsed (Concluded.carried Definitions.WorkflowDesign.workflow.guarantees) = .ok promises →
      answer state "evaluate" ≠ "complete" →
        ∃ why, Concluded.judged promises state log = .error why

/-- A run of `owner-sdd` that was not a plan only ends only when the work converged after the last task, the audit then took
`aligned`, the delivery then took `delivered`, and the program then found the delivery. -/
def W1_093 : Prop :=
  ∀ (promises : List Concluded.Said) (state : Json) (log : List Json),
    Concluded.parsed (Concluded.carried Definitions.OwnerSdd.workflow.guarantees) = .ok promises →
      Concluded.judged promises state log = .ok () →
        answer state "authorization" = "plan_only" ∨
          (answer state "converge" = "converged" ∧ answer state "audit-contribution" = "aligned" ∧
            answer state "deliver" = "delivered" ∧ later log "converge" "execute" ∧
            later log "audit-contribution" "converge" ∧ later log "deliver" "audit-contribution" ∧
              later log "observe-delivery" "deliver")

/-- A run of the workflow whose text is written by the step `write` and compared by the step `compare` ends only when the last
text converged, the review of it took `aligned`, and the delivery after it took `delivered`. -/
def W4_087 : Prop :=
  ∀ row ∈ [(Definitions.MathematicalMonograph.workflow, "develop-subject", "check-monograph"),
      (Definitions.SourceTransfer.workflow, "transfer", "compare-source"), (Definitions.Writing.workflow, "write", "compare")],
    ∀ (promises : List Concluded.Said) (state : Json) (log : List Json),
      Concluded.parsed (Concluded.carried row.1.guarantees) = .ok promises →
        Concluded.judged promises state log = .ok () →
          answer state row.2.2 = "converged" ∧ answer state "independent-review" = "aligned" ∧
            answer state "deliver" = "delivered" ∧ later log row.2.2 row.2.1 ∧
              later log "independent-review" row.2.2 ∧ later log "deliver" "independent-review" ∧
                later log "observe-delivery" "deliver"

/-- A wake goes on only when the allocations name exactly the repositories of the fleet and there is at least one; otherwise
it fails with this message. A repository whose lanes were not observed, or whose allocation is held, counts as open work. -/
def W5_063 : Prop :=
  ∀ snapshot allocations : Json,
    ((entries snapshot = [] ∨ (entries snapshot).map Prod.fst ≠ (entries allocations).map Prod.fst) →
      Driver.actionable snapshot allocations = .error "incomplete fleet snapshot or allocation coverage") ∧
    ∀ verdict, Driver.actionable snapshot allocations = .ok verdict →
      ∀ entry ∈ entries allocations,
        (get (get snapshot entry.1) "lanes" = .null ∨ truthy (get entry.2 "held_by") = true) → verdict = true

/-- The account of a cycle is accepted only when each command, each piece of host work and each recovery of the plan came back
exactly once, and nothing else came back. -/
def W5_015 : Prop :=
  ∀ input record : Json, Cycle.account input = .ok record →
    let decisions := entries (get (get input "plan") "decisions")
    let of := fun kinds : List String => (decisions.filter fun decision => kinds.contains (text (get decision.2 "kind"))).map Prod.fst
    let results := (rows (get (get input "checked") "executed") ++ rows (get (get input "checked") "failed")).map
      fun row => text (get row "id")
    let lanes := (rows (get (get input "facts") "lanes")).map fun lane => (text (get lane "key"), lane)
    results.Nodup ∧ (∀ key, key ∈ results ↔ key ∈ of ["new", "send", "start"]) ∧
      (∀ key, key ∈ (entries (get input "work")).map Prod.fst ↔ key ∈ of ["work"]) ∧
      (entries (get input "returns")).length = (of ["recover"]).length ∧
      ∀ run, run ∈ (entries (get input "returns")).map Prod.fst ↔
        ∃ key ∈ of ["recover"], ∃ lane, lanes.lookup key = some lane ∧ run = text (get lane "run_id")

/-- In the account deliveries carry the same message, and every delivery carries one that is not blank. -/
def message (record : Json) : Option String :=
  [text (get (get record "evidence") "message_id"), text (get (get record "evidence") "delivery")].find? (!·.isEmpty)

/-- The monitor may always answer that something stands in its way: the reason alone is enough, whatever violations are
open and whichever runs it names. -/
def W5_022 : Prop :=
  ∀ (facts work returns runs decision lane : Json) (lanes results : List (String × Json)),
    lanes.lookup Cycle.supervision = some lane → text (get decision "kind") = "work" →
      get decision "key" = .str Cycle.supervision → (get decision "repository" == get lane "repository") = true →
      blank (text (get lane "work_unit")) = false →
      get (get work Cycle.supervision) "outcome" = .str "obstacle" →
      blank (text (get (get work Cycle.supervision) "evidence")) = false →
      (get work Cycle.supervision).compress.trimAscii.isEmpty = false →
      (([text (get decision "chat"), text (get lane "holder")].find? (!·.isEmpty)).getD Cycle.timer).trimAscii.isEmpty = false →
        ∃ result record, Cycle.settle facts work returns runs lanes results Cycle.supervision decision = .ok (result, record) ∧
          get record "outcome" = .str "obstacle"

def W5_086 : Prop :=
  ∀ input record : Json, Cycle.account input = .ok record →
    ((rows (get (get input "facts") "lanes")).map fun lane => text (get lane "key")).Nodup ∧
      (∀ key, get (get record key) "outcome" = .str "delivered" → ∃ sent, message (get record key) = some sent ∧ blank sent = false) ∧
      ∀ one other, one ≠ other → get (get record one) "outcome" = .str "delivered" →
        get (get record other) "outcome" = .str "delivered" → message (get record one) ≠ message (get record other)

/-- What Python reads between two marks: `none` where a mark stands without a backslash or a backslash ends the text. -/
def python (mark : Char) : List Char → Option (List Char)
  | [] => some []
  | '\\' :: c :: rest => (python mark rest).map
      ((if c == 'n' then '\n' else if c == 'r' then '\r' else if c == 't' then '\t' else c) :: ·)
  | c :: rest => if c == mark || c == '\\' then none else (python mark rest).map (c :: ·)

/-- A text that the planner writes as a Python literal is read back as the same text: nothing in it ends the literal early or
changes its meaning. -/
def R_002 : Prop :=
  ∀ value : String, ∃ mark ∈ ['\'', '"'], ∃ body, (Decide.literal value).toList = mark :: body ++ [mark] ∧
    python mark body = some value.toList

/-- Every scope that a workflow composes from permitted characters names a place, however long it is. -/
def W4_029 : Prop :=
  ∀ (name digest : String), (∀ c ∈ name.toList, (c.isAlphanum || c == '_' || c == '.' || c == '-') = true) →
    (∃ first rest, name.toList = first :: rest ∧ first.isAlphanum = true) →
      digest.length = 64 → (∀ c ∈ digest.toList, c.isAlphanum = true) →
        Research.scopeId (Research.bounded name digest) = true

/-- The recorded allowance of a stage lets one more iteration start exactly when fewer were used than the limit, and then
the rest that it records is not zero. -/
def W3_076 : Prop :=
  ∀ used limit : Nat, (Research.grants (Research.granted used limit) = true ↔ used < limit) ∧
    get (Research.granted used limit) "remaining" = toJson (limit - used) ∧
      (limit - used = 0 ↔ Research.grants (Research.granted used limit) = false)

/-- The name of a repository is what stands after the owner and the first slash; without a slash there is none. -/
def R_010 : Prop :=
  (∀ owner name : String, '/' ∉ owner.toList → Decide.project (owner ++ "/" ++ name) = name) ∧
    ∀ repository : String, '/' ∉ repository.toList → Decide.project repository = ""

/-- The answers of a run are those of its files, one after the other, and are accepted only when no two files answer the same
question. -/
def W5_092 : Prop :=
  ∀ (batches : List (String × List (String × Json))) (given : List (String × Json)),
    Orchestrator.gathered [] batches = .ok given ↔
      given = batches.flatMap Prod.snd ∧
        batches.Pairwise fun one other => ∀ key ∈ one.2.map Prod.fst, key ∉ other.2.map Prod.fst

/-- The unit of the run is still planned as it was bound, or with another budget only, and no commit has checked
its tasks. -/
def workable (s : UnitLife.State) : Bool :=
  s.gate != .past && !s.released &&
    s.held.any fun held => held.landing == .absent && (held.plan == .listed || held.plan == .revised)

/-- The unit that a run holds leaves it without a commit of this run: another commit checked its tasks, or the
planner changed the list; or no unit is held and the last one landed and was reported. -/
def releasable (s : UnitLife.State) : Bool :=
  match s.held with
  | some held => held.landing == .foreign || (held.landing == .absent && held.plan != .listed)
  | none => s.landed && !s.unreported

/-- The commit step finds something to finish: the run's own commit, a recorded release, prepared files of a unit
that is still planned, a commit that was not yet reported, or a task list with nothing left. -/
def landable (s : UnitLife.State) : Bool :=
  match s.held with
  | some held => held.landing == .own || (held.landing != .spoiled && s.released && s.prepared == .nothing)
      || (workable s && s.prepared == .ready)
  | none => s.unreported || s.released || s.rest == .done

/-- A unit is bound exactly before the push step, when none is held, one is ready and the last commit was
reported, or when a decomposition split the held one. Only the binding is written. -/
def W1_190 : Prop :=
  ∀ (s : UnitLife.State) (step : UnitLife.Step), UnitLife.decide .bind s = .ok step ↔
    (s.gate ≠ .past ∧ ((s.held = none ∧ s.rest = .ready ∧ s.unreported = false) ∨
        (s.held = some ⟨.split, .absent⟩ ∧ s.released = false))) ∧
      step = ⟨.bind, [.binding], { s with held := some ⟨.listed, .absent⟩, released := false }⟩

/-- Files are prepared for a commit exactly while the held unit is still planned and nobody landed it. No record
of the run is written. -/
def W1_191 : Prop :=
  ∀ (s : UnitLife.State) (step : UnitLife.Step), UnitLife.decide .stage s = .ok step ↔
    workable s = true ∧ step = ⟨.stage, [], { s with prepared := .ready }⟩

/-- When the commit step passes, and that it makes a commit exactly for prepared files of a unit that is still
planned and that no commit checked. After it no unit is held. -/
def W1_192 : Prop :=
  ∀ s : UnitLife.State,
    ((∃ step, UnitLife.decide .land s = .ok step) ↔ s.gate ≠ .past ∧ landable s = true) ∧
      ∀ step, UnitLife.decide .land s = .ok step →
        (.commit ∈ step.writes ↔ workable s = true ∧ s.prepared = .ready) ∧
          step.next.gate = .past ∧ step.next.held = none

/-- The commit step and the release can stop after any of their writes. The commit step then passes, reaches the
state of the run that was not interrupted, and makes no second commit. -/
def W1_193 : Prop :=
  ∀ (s : UnitLife.State) (step : UnitLife.Step) (count : Nat),
    (UnitLife.decide .land s = .ok step →
      ∃ again, UnitLife.decide .land (UnitLife.written (step.writes.take count) s) = .ok again ∧
        again.next = step.next ∧ (0 < count → .commit ∉ again.writes)) ∧
    (UnitLife.decide .release s = .ok step →
      ∃ again, UnitLife.decide .land (UnitLife.written (step.writes.take (count + 1)) s) = .ok again ∧
        again.next = { step.next with gate := .past } ∧ .commit ∉ again.writes)

/-- Every refusal names an act that the program permits in the same state, and from every state at most five acts,
each the one that the program names, end the commit step. -/
def W1_194 : Prop :=
  (∀ (act : UnitLife.Act) (s : UnitLife.State) (refusal : UnitLife.Refusal),
    UnitLife.decide act s = .error refusal → ∃ step, UnitLife.decide refusal.next s = .ok step) ∧
  ∀ s : UnitLife.State, (UnitLife.follow 5 s).gate = .past

/-- A unit is released exactly when it left the plan, waits, or was landed by another, nothing of it is prepared,
and no release is recorded. -/
def W1_195 : Prop :=
  ∀ (s : UnitLife.State) (step : UnitLife.Step), UnitLife.decide .release s = .ok step ↔
    (s.gate ≠ .past ∧ s.prepared = .nothing ∧ s.released = false ∧ releasable s = true) ∧
      step = ⟨.release, [.event, .unbind, .clear], { s with held := none, released := true }⟩

/-- When the push step pushes, and when it holds the commits back. -/
def W1_196 : Prop :=
  ∀ s : Publish.State,
    (Publish.next s = .push ↔ s.held = false ∧ s.replacing = .no ∧ s.question = .none ∧ s.correction = false ∧
      s.remote = .contained) ∧
    (Publish.next s = .hold ↔ s.held = true)

/-- The state of the push step after a number of its moves, where `found` is what each look at the branch and the
remote main finds. -/
def moved (found : Nat → Publish.State) (start : Publish.State) : Nat → Publish.State
  | 0 => start
  | count + 1 => Publish.after (Publish.next (moved found start count)) (moved found start count) (found count)

/-- Whatever other writers do between the moves of the push step, at most three moves lead to the push, to a held
commit or to a question for the author. -/
def W1_197 : Prop :=
  ∀ (found : Nat → Publish.State) (start : Publish.State),
    ∃ count ≤ 3, Publish.last (Publish.next (moved found start count)) = true

/-- A staged correction of a refused push becomes a commit before the branch moves otherwise: in the unit commit
when nobody committed above it, else in a commit of its own. A commit of another writer is never taken off. -/
def W1_198 : Prop :=
  ∀ s : Publish.State,
    (s.held = false → s.replacing = .no → s.question = .none → s.correction = true →
      Publish.next s = if s.others then .follow else .replace) ∧
    (Publish.next s = .replace → s.others = false)

/-- A push step that stopped is taken up where it stopped: a replacement of the unit commit is finished or taken
back first, a recorded question is not asked again, and its staged answer is used. -/
def W1_199 : Prop :=
  ∀ s : Publish.State, s.held = false →
    (s.replacing = .begun → Publish.next s = .restore) ∧ (s.replacing = .made → Publish.next s = .record) ∧
    (s.replacing = .no → s.question ≠ .none →
      Publish.next s = if s.answered then (if s.question = .present then .resolve else .settle) else .wait)

end OpenMath.Goals
