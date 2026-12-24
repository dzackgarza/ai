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
  deriving BEq, ToJson

def held : List String := ["blocked", "stalled", "failed", "exhausted", "refused", "retired_workflow"]

def moving : List String := ["running", "paused", "review_pending", "review_running", "review_issued"]

def bound : Int := 86400

def remedy (hold lane : Lane) : Bool :=
  !hold.run.isEmpty && lane.run != hold.run && (lane.unit.splitOn ":").contains hold.run

def answered (lanes : List Lane) (hold : Lane) : Bool :=
  lanes.any fun lane => remedy hold lane && moving.contains lane.state

def dead (limit now : Int) (lanes : List Lane) (hold : Lane) : Bool :=
  held.contains hold.state && decide (hold.updated + limit < now) && !answered lanes hold

def violations (limit now : Int) (lanes : List Lane) : List Lane := lanes.filter (dead limit now lanes)

def stalled (before after : List Lane) : Bool := after.all before.contains

theorem held_still (state : String) (member : state ∈ held) : moving.contains state = false := by
  simp only [held, List.mem_cons, List.not_mem_nil, or_false] at member
  rcases member with rfl | rfl | rfl | rfl | rfl | rfl <;> decide

theorem fresh_passes (limit now : Int) (lanes : List Lane) (hold : Lane)
    (fresh : now ≤ hold.updated + limit) : dead limit now lanes hold = false := by
  have : ¬ hold.updated + limit < now := by omega
  simp [dead, this]

theorem first_violation (limit now : Int) (lanes : List Lane) (hold : Lane)
    (stopped : hold.state ∈ held) (alone : answered lanes hold = false) :
    dead limit now lanes hold = true ↔ hold.updated + limit < now := by
  simp [dead, stopped, alone]

theorem stays_dead (limit now later : Int) (lanes : List Lane) (hold : Lane)
    (found : dead limit now lanes hold = true) (order : now ≤ later) : dead limit later lanes hold = true := by
  simp only [dead, Bool.and_eq_true, decide_eq_true_eq] at found ⊢
  exact ⟨⟨found.1.1, by omega⟩, found.2⟩

theorem stopped_remedy_silent (lanes : List Lane) (hold : Lane)
    (stopped : ∀ lane ∈ lanes, remedy hold lane = true → lane.state ∈ held) : answered lanes hold = false := by
  simp only [answered, List.any_eq_false, Bool.and_eq_true, not_and, Bool.not_eq_true]
  intro lane member tied
  exact held_still lane.state (stopped lane member tied)

theorem moving_alive (limit now : Int) (lanes : List Lane) (lane : Lane)
    (active : lane.state ∈ moving) : dead limit now lanes lane = false := by
  have still : lane.state ∉ held := fun member =>
    absurd active (by simpa using held_still lane.state member)
  simp [dead, still]

def instant (value : String) : IO Int := do
  let out ← IO.Process.output { cmd := "date", args := #["-u", "-d", value, "+%s"] }
  match (Orchestrator.strip out.stdout).toInt? with
  | some seconds => if out.exitCode == 0 then return seconds else throw (IO.userError out.stderr)
  | none => throw (IO.userError s!"date -d {value}: {out.stderr}")

def read (fleet : Json) : IO (List Lane) := do
  let mut found : List Lane := []
  for (project, record) in entries fleet do
    for (checkout, listed) in entries (get record "lanes") do
      for lane in rows listed do
        let updated ← instant (text (get lane "updated"))
        found := found ++ [⟨project, checkout, text (get lane "run_id"), text (get lane "workflow"),
          text (get lane "state"), text (get lane "work_unit"), text (get lane "step"), updated⟩]
  return found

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
