import Std
import Wire

namespace OpenMath.Cycle

inductive Action where
  | send | start | new | recover | work | wait
  deriving Repr, DecidableEq

inductive Outcome where
  | delivered | unresolved | performed | obstacle | paused
  deriving Repr, DecidableEq

def Action.outcomes : Action → List Outcome
  | .send | .start | .new => [.delivered, .unresolved]
  | .recover => [.delivered, .paused]
  | .work => [.performed, .obstacle]
  | .wait => [.paused]

structure Decision where
  key : String
  repository : String
  unit : String
  action : Action
  deriving DecidableEq

structure Return where
  subject : Decision
  outcome : Outcome
  evidence : String
  owner : String
  deriving DecidableEq

def covers (d : Decision) (r : Return) : Bool :=
  decide (r.subject = d ∧ r.outcome ∈ d.action.outcomes) &&
    !r.evidence.trimAscii.isEmpty && !r.owner.trimAscii.isEmpty

def accounted (ds : List Decision) (rs : List Return) : Bool :=
  decide (ds.map Decision.key).Nodup && decide ((rs.map Return.subject).Perm ds) &&
  ds.all (fun d => rs.any (covers d))

theorem all_accounted {ds : List Decision} {rs : List Return} (ok : accounted ds rs) :
    (ds.map Decision.key).Nodup ∧ (rs.map Return.subject).Perm ds ∧
    ∀ d ∈ ds, ∃ r ∈ rs, r.subject = d ∧ r.outcome ∈ d.action.outcomes ∧
      r.evidence.trimAscii.isEmpty = false ∧ r.owner.trimAscii.isEmpty = false := by
  simpa [accounted,covers,and_assoc] using ok

theorem no_substitution {ds : List Decision} {rs : List Return} {d : Decision}
    (due : d ∈ ds) (absent : ∀ r ∈ rs, r.subject ≠ d) : accounted ds rs = false := by
  cases eq : accounted ds rs with
  | false => rfl
  | true =>
    obtain ⟨r,m,h,_⟩ := (all_accounted eq).2.2 d due
    exact False.elim (absent r m h)

theorem no_wait_delivery {d : Decision} {r : Return}
    (w : d.action = .wait) (ok : covers d r) : r.outcome = .paused := by
  simp [covers,w,Action.outcomes] at ok
  exact ok.1.1.2

def Action.name : Action → String
  | .send => "send" | .start => "start" | .new => "new"
  | .work => "work" | .recover => "recover" | .wait => "wait"

def Action.parse (name : String) : Option Action :=
  [Action.send, .start, .new, .recover, .work, .wait].find? (·.name == name)

def Outcome.name : Outcome → String
  | .delivered => "delivered" | .unresolved => "unresolved"
  | .performed => "performed" | .obstacle => "obstacle" | .paused => "paused"

open Lean Wire

def require (ok : Bool) (detail : String) : Except String Unit :=
  if ok then pure () else throw detail

def sameSet (a b : List String) : Bool := a.all b.contains && b.all a.contains

def supervision : String := "monitor"

/-- The decisions that take the turn of a repository: every one that is not a wait, except the
decision of the monitor. -/
def acting (decisions : List (String × Json)) : List (String × Json) :=
  decisions.filter fun (key, decision) => key != supervision && get decision "kind" != .str "wait"

def timer := "openmath-cycle.timer"

def ends (unit key : String) : Bool := !key.isEmpty && unit.endsWith (":" ++ key)

def live (run : Json) : Bool := get run "alive" == .bool true

def designs (hold run : Json) : Bool :=
  let unit := text (get run "work_unit")
  live run && get run "workflow" == .str "workflow-design" && unit.startsWith "design:"
    && (ends unit (text (get hold "run")) || (text (get hold "run")).isEmpty && ends unit (text (get hold "unit")))

def remedies (hold run : Json) : Bool :=
  let unit := text (get run "work_unit")
  live run && get run "workflow" == .str "systemic-investigation" && unit.startsWith "prerequisite:"
    && get run "run_id" != get hold "run" && get run "project" == get hold "project"
    && (ends unit (text (get hold "unit")) || unit == text (get hold "unit"))

def routed (runs : List Json) (hold : Json) : Bool :=
  runs.any (designs hold) && (get hold "property" == .str "stalled_cycle" || runs.any (remedies hold))

def unrouted (violations runs : List Json) : List Json := violations.filter fun hold => !routed runs hold

theorem routed_each {violations runs : List Json} (none : unrouted violations runs = []) :
    ∀ hold ∈ violations, (∃ run ∈ runs, designs hold run = true) ∧
      ((get hold "property" == .str "stalled_cycle") = false → ∃ run ∈ runs, remedies hold run = true) := by
  intro hold member
  have found : routed runs hold = true := by
    have := List.filter_eq_nil_iff.mp none hold member
    simpa using this
  simp only [routed, Bool.and_eq_true, Bool.or_eq_true, List.any_eq_true] at found
  refine ⟨found.1, fun held => found.2.resolve_left fun stalled => by simp [held] at stalled⟩

def reserved (decisions : List (String × Json)) (hold : Json) : Bool :=
  decisions.any fun (_, decision) => get decision "run_id" == get hold "run"
    && get (get decision "wait") "kind" == .str "owner_pause"

def settle (facts work returns runs : Json) (lanes results : List (String × Json))
    (key : String) (decision : Json) : Except String (Return × Json) := do
  let kind := text (get decision "kind")
  let some action := Action.parse kind | throw s!"Unknown action {kind}"
  let repo := get decision "repository"
  let lane := (lanes.lookup key).getD decision
  let owner := ([text (get decision "chat"), text (get lane "holder")].find? (!·.isEmpty)).getD timer
  let unit := if truthy (get lane "work_unit") then text (get lane "work_unit") else key
  let known := match (get facts "repositories").getObjVal? (text repo) with
    | .ok _ => true
    | .error _ => false
  require ((known || key == supervision) && get decision "key" == .str key && repo == get lane "repository")
    s!"Changed decision {key}"
  let (outcome, proof) ← match action with
    | .wait => do
      let proof := get decision "wait"
      require (truthy (get proof "kind") && truthy (get proof "evidence")) s!"Unexplained wait {key}"
      pure (Outcome.paused, proof)
    | .work => do
      let proof := get work key
      let done := get proof "outcome" == .str "done"
      require ((done || get proof "outcome" == .str "obstacle") && !blank (text (get proof "evidence")))
        s!"Invalid host result {key}"
      if key == supervision && done then
        let missing := unrouted (rows (get facts "monitor")) (rows runs)
        require (truthy (get facts "monitor") && missing.isEmpty)
          ("Name the state.json of the native runs that answer each violation. Unanswered: "
            ++ ", ".intercalate (missing.map fun hold => s!"{text (get hold "property")} {text (get hold "run")}"))
        pure (.performed, (proof.setObjVal! "runs" runs).setObjVal! "moved"
          (.bool ((rows runs).any fun run => get run "moved" == .bool true)))
      else pure (if done then .performed else .obstacle, proof)
    | .recover => do
      let proof := get returns (text (get lane "run_id"))
      let same := fun k => match proof.getObjVal? k, lane.getObjVal? k with
        | .ok x, .ok y => x == y
        | _, _ => false
      require (["repository", "checkout", "work_unit", "step", "updated"].all same
        && get proof "holder" == .str owner) s!"Stale recovery {key}"
      let wait := get proof "wait"
      let delivery := truthy (get proof "delivery")
      require (delivery != truthy wait) s!"Ambiguous recovery {key}"
      require (!truthy wait || ["operation", "evidence"].all fun k => !blank (text (get wait k)))
        s!"Missing recovery evidence {key}"
      pure (if delivery then .delivered else .paused, proof)
    | .send | .start | .new => do
      let proof := (results.lookup key).getD .null
      let result := get proof "outcome"
      let zero := match (get proof "exit").getInt? with
        | .ok 0 => true
        | _ => false
      if truthy (get proof "message_id") then
        require (zero && !truthy result) s!"Invalid command return {key}"
        pure (.delivered, proof)
      else
        require ([Json.str "skipped", .str "refused", .str "unconfirmed"].contains result) s!"Invalid command return {key}"
        pure (.unresolved, proof)
  let subject : Decision := { key, repository := text repo, unit, action }
  let result : Return := { subject, outcome, evidence := proof.compress, owner }
  require (covers subject result && !blank unit) s!"Unbound return {key}"
  return (result, Json.mkObj [
    ("step", get lane "step"), ("updated", get lane "updated"), ("repository", repo),
    ("work_unit", unit), ("run_id", get lane "run_id"), ("owner", owner), ("action", kind),
    ("outcome", outcome.name), ("evidence", proof), ("resume", timer),
    ("check", "reconcile original native work and consumer")])

def collect (input : Json) : Except String (List Decision × List Return × Json) := do
  let facts := get input "facts"
  let decisions := entries (get (get input "plan") "decisions")
  let lanes := (rows (get facts "lanes")).map fun lane => (text (get lane "key"), lane)
  require (decide (lanes.map Prod.fst).Nodup) "Ambiguous obligation"
  let assigned := decisions.map fun (_, d) => get d "repository"
  for (name, repo) in entries (get facts "repositories") do
    if truthy (get repo "issue") || truthy (get repo "repair") || truthy (get repo "head")
        || get repo "allocation" != .str "not_ready" then
      require (assigned.contains (.str name)) s!"Unaccounted repository {name}"
  let active : List String := (acting decisions).map fun (_, d) => (get d "repository").compress
  require (decide active.Nodup) "Multiple active decisions for one repository"
  require (lanes.all fun (key, _) => (decisions.lookup key).isSome) "A run has no current disposition"
  require (!decisions.isEmpty) "No governed work or evidenced pause"
  let of := fun (kinds : List String) =>
    (decisions.filter fun (_, d) => kinds.contains (text (get d "kind"))).map Prod.fst
  let checked := get input "checked"
  let results := (rows (get checked "executed") ++ rows (get checked "failed")).map
    fun row => (text (get row "id"), row)
  require (decide (results.map Prod.fst).Nodup) "Conflicting command outcomes"
  require (sameSet (results.map Prod.fst) (of ["new", "send", "start"])) "Command coverage"
  require (sameSet ((entries (get input "work")).map Prod.fst) (of ["work"])) "Host operation coverage"
  let recoveries ← (of ["recover"]).mapM fun key => match lanes.lookup key with
    | some lane => pure (text (get lane "run_id"))
    | none => throw s!"Changed decision {key}"
  let returned := (entries (get input "returns")).map Prod.fst
  require (returned.length == recoveries.length && sameSet returned recoveries) "Recovery coverage"
  let mut messages : List String := []
  let mut subjects : List Decision := []
  let mut returns : List Return := []
  let mut account : List (String × Json) := []
  let facts := facts.setObjVal! "monitor" (.arr ((rows (get facts "monitor")).filter (!reserved decisions ·)).toArray)
  for (key, decision) in decisions do
    let (result, record) ← settle facts (get input "work") (get input "returns") (get input "runs") lanes results key decision
    if result.outcome = .delivered then
      let proof := get record "evidence"
      let message := [text (get proof "message_id"), text (get proof "delivery")].find? (!·.isEmpty)
      require (message.any fun m => !blank m && !messages.contains m) s!"Reused delivery {key}"
      messages := messages ++ message.toList
    subjects := subjects ++ [result.subject]
    returns := returns ++ [result]
    account := account ++ [(key, record)]
  return (subjects, returns, Json.mkObj account)

def account (input : Json) : Except String Json := do
  let (subjects, returns, record) ← collect input
  if accounted subjects returns then return record else throw "Unbound return"

def moves (record : Json) : Bool :=
  let proof := get record "evidence"
  let wait := if truthy (get proof "wait") then get proof "wait" else proof
  ([Json.str "delivered", .str "performed"].contains (get record "outcome") && get proof "moved" != .bool false)
    || (get record "outcome" == .str "paused" && [Json.str "owner_pause", .str "pause"].contains (get wait "kind"))

def progressed (advanced : Bool) (record : Json) : Bool :=
  advanced || (entries record).any fun (_, row) => moves row

def conclude (advanced : Bool) (input : Json) : Except String Json := do
  let record ← account input
  if progressed advanced record then return record
  else throw "Stalled cycle: no lane advanced, no remedy was commissioned and no owner decision is recorded"

theorem concluded_progress {advanced : Bool} {input record : Json}
    (ok : conclude advanced input = .ok record) :
    account input = .ok record ∧ progressed advanced record = true := by
  unfold conclude at ok
  cases found : account input with
  | error message => simp [found, bind, Except.bind] at ok
  | ok value =>
    simp only [found, bind, Except.bind] at ok
    split at ok
    · rename_i holds
      simp only [pure, Except.pure, Except.ok.injEq] at ok
      exact ⟨by rw [ok], by rw [← ok]; exact holds⟩
    · simp [throw, throwThe, MonadExceptOf.throw] at ok

theorem account_accounted {input record : Json} (ok : account input = .ok record) :
    ∃ subjects returns, collect input = .ok (subjects, returns, record) ∧
      accounted subjects returns = true := by
  unfold account at ok
  cases found : collect input with
  | error message => simp [found, bind, Except.bind] at ok
  | ok value =>
    obtain ⟨subjects, returns, written⟩ := value
    simp only [found, bind, Except.bind] at ok
    split at ok
    · rename_i holds
      simp only [pure, Except.pure, Except.ok.injEq] at ok
      exact ⟨subjects, returns, by rw [ok], holds⟩
    · simp [throw, throwThe, MonadExceptOf.throw] at ok

end OpenMath.Cycle
