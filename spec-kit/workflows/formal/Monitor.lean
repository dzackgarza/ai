import Cycle
import Orchestrator
import Wire

open Lean

namespace OpenMath.Monitor

open Wire

structure Lane where
  project : String
  checkout : String
  run : String
  workflow : String
  state : String
  unit : String
  step : String
  updated : Int
  deriving DecidableEq, ToJson

def held : List String := ["blocked", "stalled", "failed", "exhausted", "refused", "retired_workflow",
  "stuck", "unsettled", "review_failed"]

def moving : List String := ["running", "paused", "review_pending", "review_running", "review_issued"]

def bound : Int := 86400

def repeats : Nat := 12

def serves (unit scope : String) : Bool :=
  match scope.splitOn ":" with
  | "prerequisite" :: _ :: rest => !unit.isEmpty && ":".intercalate rest == unit
  | _ => false

def remedy (hold lane : Lane) : Bool :=
  lane.run != hold.run
    && ((!hold.run.isEmpty && (lane.unit.splitOn ":").contains hold.run)
      || (lane.project == hold.project && serves hold.unit lane.unit))

def answered (limit now : Int) (lanes : List Lane) (hold : Lane) : Bool :=
  lanes.any fun lane => remedy hold lane && moving.contains lane.state && decide (now ≤ lane.updated + limit)

def dead (limit now : Int) (lanes : List Lane) (hold : Lane) : Bool :=
  held.contains hold.state && decide (hold.updated + limit < now) && !answered limit now lanes hold

def advanced (before after : List Lane) (hold : Lane) : Bool :=
  after.any fun lane => remedy hold lane && moving.contains lane.state && !before.contains lane

def unchanged (count : Nat) (history : List (List Lane)) (lanes : List Lane) (hold : Lane) : Bool :=
  held.contains hold.state && decide (0 < count) && decide (count ≤ history.length)
    && (history.take count).all (·.contains hold)
    && !advanced ((history.take count).getLastD []) lanes hold

def violated (limit now : Int) (count : Nat) (history : List (List Lane)) (lanes : List Lane) (hold : Lane) :
    Option String :=
  if dead limit now lanes hold then some "dead_hold"
  else if unchanged count history lanes hold then some "unchanged_hold"
  else none

def violations (limit now : Int) (lanes : List Lane) : List Lane := lanes.filter (dead limit now lanes)

def stalled (before after : List Lane) : Bool := after.all before.contains && before.all after.contains

theorem held_still (state : String) (member : state ∈ held) : moving.contains state = false := by
  simp only [held, List.mem_cons, List.not_mem_nil, or_false] at member
  rcases member with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

theorem fresh_passes (limit now : Int) (lanes : List Lane) (hold : Lane)
    (fresh : now ≤ hold.updated + limit) : dead limit now lanes hold = false := by
  have : ¬ hold.updated + limit < now := by omega
  simp [dead, this]

theorem first_violation (limit now : Int) (lanes : List Lane) (hold : Lane)
    (stopped : hold.state ∈ held) (alone : answered limit now lanes hold = false) :
    dead limit now lanes hold = true ↔ hold.updated + limit < now := by
  simp [dead, stopped, alone]

theorem answered_moving {limit now : Int} {lanes : List Lane} {hold : Lane}
    (found : answered limit now lanes hold = true) :
    ∃ lane ∈ lanes, remedy hold lane = true ∧ lane.state ∈ moving ∧ now ≤ lane.updated + limit := by
  simpa [answered, and_assoc] using found

theorem answered_expires (limit now later : Int) (lanes : List Lane) (hold : Lane)
    (order : now ≤ later) (alone : answered limit now lanes hold = false) :
    answered limit later lanes hold = false := by
  cases found : answered limit later lanes hold with
  | false => rfl
  | true =>
    obtain ⟨lane, member, tied, moves, fresh⟩ := answered_moving found
    have : answered limit now lanes hold = true := by
      simp only [answered, List.any_eq_true, Bool.and_eq_true, decide_eq_true_eq]
      exact ⟨lane, member, ⟨tied, by simpa using moves⟩, by omega⟩
    simp [this] at alone

theorem stays_dead (limit now later : Int) (lanes : List Lane) (hold : Lane)
    (found : dead limit now lanes hold = true) (order : now ≤ later) : dead limit later lanes hold = true := by
  simp only [dead, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true'] at found ⊢
  exact ⟨⟨found.1.1, by omega⟩, answered_expires limit now later lanes hold order found.2⟩

theorem stopped_remedy_silent (limit now : Int) (lanes : List Lane) (hold : Lane)
    (stopped : ∀ lane ∈ lanes, remedy hold lane = true → lane.state ∈ held ∨ lane.updated + limit < now) :
    answered limit now lanes hold = false := by
  cases found : answered limit now lanes hold with
  | false => rfl
  | true =>
    obtain ⟨lane, member, tied, moves, fresh⟩ := answered_moving found
    rcases stopped lane member tied with still | old
    · exact absurd moves (by simpa using held_still lane.state still)
    · omega

theorem moving_alive (limit now : Int) (lanes : List Lane) (lane : Lane)
    (active : lane.state ∈ moving) : dead limit now lanes lane = false := by
  have still : lane.state ∉ held := fun member =>
    absurd active (by simpa using held_still lane.state member)
  simp [dead, still]

theorem unchanged_reported (limit now : Int) (count : Nat) (history : List (List Lane)) (lanes : List Lane)
    (hold : Lane) (stopped : hold.state ∈ held) (positive : 0 < count) (long : count ≤ history.length)
    (same : ∀ record ∈ history.take count, hold ∈ record)
    (idle : advanced ((history.take count).getLastD []) lanes hold = false) :
    (violated limit now count history lanes hold).isSome = true := by
  have found : unchanged count history lanes hold = true := by
    simp only [unchanged, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', List.all_eq_true]
    exact ⟨⟨⟨⟨by simpa using stopped, positive⟩, long⟩, fun record member => by simpa using same record member⟩, idle⟩
  unfold violated
  split
  · rfl
  · simp

def instants (values : List String) : IO (List Int) := do
  if values.isEmpty then return []
  let arguments := #["-u", "-f", "-", "+%s"]
  let child ← IO.Process.spawn { cmd := "date", args := arguments, stdin := .piped, stdout := .piped, stderr := .piped }
  let (input, child) ← child.takeStdin
  input.putStr ("\n".intercalate values ++ "\n")
  input.flush
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let problem ← child.stderr.readToEnd
  let code ← child.wait
  let seconds := ((← IO.ofExcept out.get).splitOn "\n").filterMap String.toInt?
  if code != 0 || seconds.length != values.length then throw (IO.userError s!"date: {problem}")
  return seconds

def instant (value : String) : IO Int := do
  match ← instants [value] with
  | [seconds] => return seconds
  | _ => throw (IO.userError s!"No time in {value}")

def read (fleet : Json) : IO (List Lane) := do
  let mut found : List (String × String × Json) := []
  for (project, record) in entries fleet do
    for (checkout, listed) in entries (get record "lanes") do
      found := found ++ (rows listed).map fun lane => (project, checkout, lane)
  let times ← instants (found.map fun (_, _, lane) => text (get lane "updated"))
  return (found.zip times).map fun ((project, checkout, lane), updated) =>
    ⟨project, checkout, text (get lane "run_id"), text (get lane "workflow"),
      text (get lane "state"), text (get lane "work_unit"), text (get lane "step"), updated⟩

/-- The projects whose runs both snapshots hold. A query that failed left no list, and that is no change. -/
def readTwice (before after : Json) : List String :=
  (entries before).filterMap fun (project, record) =>
    if get record "lanes" != .null && get (get after project) "lanes" != .null then some project else none

def row (property : String) (lane : Lane) : Json := (toJson lane).setObjVal! "property" (.str property)

def cycleStall (cycle : String) (before after : List Lane) (account : Json) : List Json :=
  if stalled before after && !Cycle.progressed false account then
    [Json.mkObj [("property", "stalled_cycle"), ("project", "dzackgarza/openmath-status"), ("checkout", "."),
      ("run", .str cycle), ("workflow", "openmath-orchestrator"), ("state", "stalled"), ("unit", .str cycle),
      ("step", "cycle-action-evidence")]]
  else []

def findings (limit now : Int) (count : Nat) (history : List (List Lane)) (lanes : List Lane) : List Json :=
  lanes.filterMap fun hold => (violated limit now count history lanes hold).map (row · hold)

def report (limit now : Int) (lanes : List Lane) : Json :=
  Json.mkObj [("bound_seconds", toJson limit), ("now", toJson now),
    ("violations", toJson (violations limit now lanes))]

def main : List String → IO UInt32
  | ["holds", snapshot, now] => judged snapshot now
  | ["holds", snapshot] => judged snapshot "now"
  | ["stall", before, after] => do
    let earlier ← read (← Orchestrator.load before)
    let later ← read (← Orchestrator.load after)
    IO.println (Json.mkObj [("stalled", stalled earlier later)]).compress
    return if stalled earlier later then 1 else 0
  | _ => do
    IO.eprintln "usage: flow monitor holds SNAPSHOT [TIME] | stall BEFORE AFTER"
    return 2
where
  judged (snapshot time : String) : IO UInt32 := do
    let lanes ← read (← Orchestrator.load snapshot)
    let found := report bound (← instant time) lanes
    IO.println found.compress
    return if (violations bound (← instant time) lanes).isEmpty then 0 else 1

end OpenMath.Monitor
