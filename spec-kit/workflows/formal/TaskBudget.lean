import Wire

open Lean OpenMath.Wire
namespace OpenMath.Worker

structure Meter where
  generated : Nat
  pending : Option Nat := none
  deriving ToJson, BEq, Repr

instance : FromJson Meter where
  fromJson? raw := do
    unless (entries raw).all (fun (key,_) => ["generated","pending"].contains key) do
      throw "Unrecognized token ledger fields"
    let generated ← raw.getObjValAs? Nat "generated"
    let pending ← fromJson? (α := Option Nat) (get raw "pending")
    if pending == some 0 then throw "A pending token reservation must be positive"
    return ⟨generated,pending⟩

def Meter.available (s : Meter) (limit : Nat) : Bool :=
  s.pending.isNone && s.generated < limit

/-- The relay must remain available to settle a pending reservation, even
    while the ledger correctly rules out any further reservation. -/
def Meter.listening (s : Meter) (limit : Nat) : Bool :=
  s.pending.isSome || s.available limit

def Meter.reserve (s : Meter) (limit requested : Nat) : Option Meter :=
  if s.available limit then
    let left := limit - s.generated
    some { s with pending := some (if requested == 0 then left else min requested left) }
  else none

def Meter.settle (s : Meter) (used : Nat) : Option Meter := do
  let cap ← s.pending
  if 0 < used && used ≤ cap then some ⟨s.generated + used, none⟩ else none

def Meter.reject (s : Meter) (code : Nat) : Option Meter :=
  if s.pending.isSome && [400,401,403,404,422,429].contains code then
    some { s with pending := none }
  else none

theorem no_double_reservation (s : Meter) (n limit request : Nat) (held : s.pending = some n) :
    s.reserve limit request = none := by simp [Meter.reserve, Meter.available, held]

theorem reservation_bound {s t : Meter} {limit request : Nat} (ok : s.reserve limit request = some t) :
    t.generated = s.generated ∧ ∃ cap, t.pending = some cap ∧ 0 < cap ∧ t.generated + cap ≤ limit ∧
      (request ≠ 0 → cap ≤ request) := by
  unfold Meter.reserve at ok
  split at ok
  · rename_i usable
    simp only [Meter.available, Bool.and_eq_true, decide_eq_true_eq] at usable
    cases ok
    refine ⟨rfl, _, rfl, ?_⟩
    split <;> simp_all <;> omega
  · contradiction

theorem awaiting_settlement {s t : Meter} {limit request : Nat}
    (reserved : s.reserve limit request = some t) :
    t.listening limit = true ∧ t.available limit = false ∧ t.reserve limit request = none := by
  obtain ⟨_,cap,held,_⟩ := reservation_bound reserved
  exact ⟨by simp [Meter.listening,held], by simp [Meter.available,held],
    no_double_reservation t cap limit request held⟩

theorem charged_once {s t : Meter} {used : Nat} (ok : s.settle used = some t) :
    t.pending = none ∧ t.generated = s.generated + used ∧ 0 < used ∧
    ∃ cap, s.pending = some cap ∧ used ≤ cap := by
  cases h : s.pending with
  | none => simp [Meter.settle,h] at ok
  | some cap =>
    simp [Meter.settle, h] at ok
    obtain ⟨⟨positive,bound⟩,rfl⟩ := ok
    exact ⟨rfl,rfl,positive,cap,rfl,bound⟩

theorem within_budget {s t u : Meter} {limit request used : Nat}
    (reserve : s.reserve limit request = some t) (settle : t.settle used = some u) :
    u.generated ≤ limit ∧ u.generated > s.generated := by
  obtain ⟨same, cap, held, _, bound, _⟩ := reservation_bound reserve
  obtain ⟨_, increase, positive, cap', actual, usedLe⟩ := charged_once settle
  have : cap = cap' := Option.some.inj (held.symm.trans actual)
  omega

theorem confirmed_refusal {s t : Meter} {code : Nat} (ok : s.reject code = some t) :
    code ∈ [400,401,403,404,422,429] ∧ t.generated = s.generated ∧ t.pending = none := by
  unfold Meter.reject at ok
  split at ok
  · rename_i guard
    cases ok
    simpa using (Bool.and_eq_true_iff.mp guard).2
  · contradiction

def update (s : Meter) (limit : Nat) (event : Json) : Except String (Meter × Json × Option Nat) := do
  match entries event with
  | [("request",wanted)] =>
    let requested ← if wanted == .null then pure 0 else wanted.getNat?
    let some next := s.reserve limit requested | throw "Generation unavailable"
    return (next,toJson next.pending,none)
  | [("generated",used)] =>
    let some next := s.settle (← used.getNat?) | throw "Inconsistent generation count"
    return (next,.bool true,none)
  | [("refused",status)] =>
    let code ← status.getNat?
    let some next := s.reject code | throw "Uncertain generation"
    return (next,.bool false,some code)
  | _ => throw "Unknown metering event"

end OpenMath.Worker
