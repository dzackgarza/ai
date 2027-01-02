import PlanGit

open Lean OpenMath.Wire

namespace OpenMath.Plan

abbrev Owner := String × String
abbrev Node := Owner × String
abbrev Providers := Std.HashMap (String × String) (Option Owner)

structure Snapshot where
  repo : String
  sha : String
  plan : PlanDocument

def Snapshot.owner (s : Snapshot) : Owner := (s.repo, s.plan.feature)
def Snapshot.key (s : Snapshot) (id : String) : Node := (s.owner, id)

def indexIds (index : Providers) (owner : Owner) (issue : String) (ids : List String) :
    Providers :=
  if issue.isEmpty then index else ids.foldl (fun m id =>
    let key := (issue.toLower, id)
    m.insert key (if m.contains key then none else some owner)) index

def providers (plans : List Snapshot) (others : Providers := {}) : Providers :=
  plans.foldl (fun m s => indexIds m s.owner (s.plan.issue.getD "") (s.plan.tasks.map (·.id))) others

def resolve (index : Providers) (owner : Owner) : Prereq → Option Node
  | .localTask id => some (owner,id)
  | .crossRepo ref => do
    let some to ← index[(ref.issue.toLower,ref.task)]? | none
    return (to,ref.task)

theorem ambiguous_missing (index : Providers) (owner : Owner) (ref : CrossRepoRef)
    (ambiguous : index[(ref.issue.toLower,ref.task)]? = some none) :
    resolve index owner (.crossRepo ref) = none := by simp [resolve, ambiguous]

def dependencies (s : Snapshot) (u : UnitDef) (ids : List String) : List Prereq :=
  (s.plan.tasks.filter (fun t => ids.contains t.id)).flatMap fun t =>
    t.prerequisites.filter fun
      | .localTask id => !u.task_ids.contains id
      | .crossRepo _ => true

inductive Decision where
  | accepted | pending | adverse | absent
  deriving BEq, DecidableEq, Repr

def Decision.label : Decision → String
  | .accepted => "accepted"
  | .pending => "pending"
  | .adverse => "adverse"
  | .absent => "no request"

def decideReview (outcomes : List String) : Decision :=
  if outcomes.all (· == "aligned") then
    if outcomes.length ≥ 2 then .accepted else .pending
  else .adverse

theorem review_acceptance (outcomes : List String) :
    decideReview outcomes = .accepted ↔
    2 ≤ outcomes.length ∧ ∀ v ∈ outcomes, v = "aligned" := by
  simp [decideReview]
  split <;> rename_i hall
  · split
    · exact iff_of_true rfl ⟨by assumption, hall⟩
    · exact iff_of_false (by decide) (fun h => absurd h.1 (by assumption))
  · simp [hall]

structure Review where
  holder : String
  decision : Decision
  request : Option Nat

def Review.permits (r : Review) (holder : Option String) (returned : Bool) : Bool :=
  holder == some r.holder || r.decision == .accepted || (returned && r.decision == .adverse)

theorem other_holder (r : Review) (holder : Option String) (other : holder ≠ some r.holder) :
    r.permits holder false = true ↔ r.decision = .accepted := by
  simp [Review.permits, other]
  cases r.decision <;> decide

structure Index where
  plans : List Snapshot
  issues : Providers
  states : Std.HashMap Node String := {}
  leased : Std.HashSet Node := {}
  reviews : Std.HashMap Node Review := {}

def Index.status (w : Index) (k : Node) := w.states.getD k "open"
def Index.done (w : Index) (k : Node) := w.status k == "completed"

def Index.admit (w : Index) (holder : Option String) (returned : Bool) (k : Node) : Bool :=
  w.done k && w.reviews[k]?.all (·.permits holder returned)

def Index.eligible (w : Index) (s : Snapshot) (u : UnitDef) (holder : Option String)
    (returned : Bool) : Bool :=
  !w.leased.contains (s.key u.id) &&
  u.task_ids.all (fun id => w.status (s.key id) == "open") &&
  (dependencies s u u.task_ids).all (fun ref =>
    (resolve w.issues s.owner ref).any (w.admit holder returned)) &&
  (s.plan.search.gaps u.paths u.task_ids []).isEmpty

theorem failed_task_not_eligible {w : Index} {s : Snapshot} {u : UnitDef} {id : String}
    (task : id ∈ u.task_ids) (failed : w.status (s.key id) = "failed")
    (holder : Option String) (returned : Bool) : w.eligible s u holder returned = false := by
  have closed : u.task_ids.all (fun t => w.status (s.key t) == "open") = false := by
    apply Bool.eq_false_iff.mpr
    intro opened
    have status := List.all_eq_true.mp opened id task
    simp [failed] at status
  simp [Index.eligible, closed]

theorem ready_requires_receipt {w : Index} {s : Snapshot} {u : UnitDef}
    {h : Option String} {r : Bool} (ok : w.eligible s u h r = true)
    {p : Prereq} (needed : p ∈ dependencies s u u.task_ids) :
    ∃ k, resolve w.issues s.owner p = some k ∧ w.status k = "completed" ∧
      w.reviews[k]?.all (·.permits h r) = true := by
  simp only [Index.eligible, Bool.and_eq_true, List.all_eq_true] at ok
  have dep := ok.1.2 p needed
  cases eq : resolve w.issues s.owner p with
  | none => simp [eq] at dep
  | some k =>
    refine ⟨k, rfl, ?_⟩
    simpa [eq, Index.admit, Index.done] using dep

theorem leased_excluded {w : Index} {s : Snapshot} {u : UnitDef} {h : Option String} {r : Bool}
    (busy : w.leased.contains (s.key u.id) = true) : w.eligible s u h r = false := by
  simp [Index.eligible, busy]

def offered (s : Snapshot) (u : UnitDef) : Json := Json.mkObj [
  ("repo",.str s.repo), ("feature",.str s.plan.feature), ("plan_sha",.str s.sha),
  ("unit_id",.str u.id), ("milestone_id",.str u.milestone_id), ("paths",toJson u.paths),
  ("budget_hours",toJson u.budget_hours), ("agent_class",.str u.agent_class),
  ("task_ids",toJson u.task_ids), ("formalization_search",toJson (s.plan.search.forTasks u.task_ids))]

def Index.awaited (w : Index) (s : Snapshot) (units : List UnitDef) (h : Option String := none)
    (returned := false) : List (Node × Review) :=
  let keys := units.flatMap fun u =>
    (dependencies s u u.task_ids).filterMap (resolve w.issues s.owner)
  (keys.eraseDups.mergeSort (fun a b => [a.1.1,a.1.2,a.2] ≤ [b.1.1,b.1.2,b.2])).filterMap fun k => do
    let r ← w.reviews[k]?
    guard (w.done k && !r.permits h returned)
    return (k,r)

def Index.statusRow (w : Index) (s : Snapshot) (runs verdicts : List Json) : Json :=
  let ids := s.plan.tasks.map (·.id)
  let counts := ["open","in_progress","completed","blocked","failed"].map fun label =>
    (label, toJson (ids.countP (fun id => w.status (s.key id) == label)))
  let milestones := s.plan.milestones.map fun m =>
    let tids := (s.plan.units.filter (·.milestone_id == m.id)).flatMap (·.task_ids)
    (m.id, Json.mkObj [("total",toJson tids.length),
      ("completed",toJson (tids.countP (fun id => w.done (s.key id))))])
  let unfinished := s.plan.units.filter fun u => u.task_ids.any fun id => !w.done (s.key id)
  let waiting := (w.awaited s unfinished).map fun (((repo,feature),id),r) =>
    Json.mkObj [("repo",.str repo), ("feature",.str feature), ("task_id",.str id),
      ("state",.str r.decision.label), ("request",toJson r.request)]
  let ready := s.plan.units.filter (w.eligible s · none false)
  Json.mkObj <| counts ++ [("repo",.str s.repo), ("feature",.str s.plan.feature),
    ("title",.str s.plan.title), ("issue",toJson s.plan.issue), ("plan_sha",.str s.sha),
    ("total",toJson ids.length), ("milestones",Json.mkObj milestones),
    ("ready_units",toJson (ready.map (·.id))), ("awaiting_review",toJson waiting),
    ("active_runs",toJson runs), ("latest_verdicts",toJson (verdicts.take 5))]

abbrev Waits := Std.HashMap Node (List (Node × Node))

/-- Each edge stores the named prerequisite, even when its milestone adds another task. -/
def waitGraph (w : Index) : Waits × Std.HashMap Node String := Id.run do
  let mut groups : Std.HashMap Node (List Node) := {}
  let mut milestones : Std.HashMap Node String := {}
  for s in w.plans do
    for m in s.plan.milestones do
      let members := ((s.plan.units.filter (·.milestone_id == m.id)).flatMap (·.task_ids)).map s.key
      for k in members do
        groups := groups.insert k members
        milestones := milestones.insert k m.id
  let mut graph := {}
  for s in w.plans do
    for t in s.plan.tasks do
      if w.done (s.key t.id) then continue
      let mut waits := []
      for p in t.prerequisites do
        let some k := resolve w.issues s.owner p | continue
        if w.done k then continue
        for to in (if k.1 == s.owner then [k] else groups.getD k [k]) do
          if !w.done to && !(waits.any (fun e : Node × Node => e.1 == to)) then
            waits := (to,k) :: waits
      graph := graph.insert (s.key t.id) waits.reverse
  return (graph,milestones)

private def shortest (graph : Waits) (start : Node) : Option (List (Node × Node)) := Id.run do
  let mut queue := #[(start, ([] : List (Node × Node)))]
  let mut seen : Std.HashSet Node := {start}
  for i in [:graph.size] do
    let some (k,path) := queue[i]? | break
    for (to,via) in graph.getD k [] do
      if to == start then return some (((to,via) :: path).reverse)
      if !seen.contains to then
        seen := seen.insert to
        queue := queue.push (to,(to,via) :: path)
  return none

def nodeName (k : Node) := s!"{k.1.1}/{k.1.2}:{k.2}"

def cycle (w : Index) (targets : List Owner) : Option String := Id.run do
  if !w.plans.any (fun s => s.plan.tasks.any fun t =>
      t.prerequisites.any fun p => match p with | .crossRepo _ => true | _ => false) then
    return none
  let (graph,milestones) := waitGraph w
  let mut best := []
  let mut first := ""
  for s in w.plans do
    if !targets.contains s.owner then continue
    for t in s.plan.tasks do
      let start := s.key t.id
      let some path := shortest graph start | continue
      if best.isEmpty || path.length < best.length then
        best := path
        first := nodeName start
  if best.isEmpty then return none
  let mut message := "Milestone cycle: " ++ first
  for (to,via) in best do
    message := message ++ " -> " ++ nodeName via
    if to != via then
      message := message ++ s!" (milestone {milestones.getD to ""} also holds {to.2}) -> {nodeName to}"
  return some (message ++ ". Move the waiting tasks to a later milestone")

end OpenMath.Plan
