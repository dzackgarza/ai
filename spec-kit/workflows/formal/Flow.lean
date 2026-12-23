import Lean.Data.Json
import Ordered
import Recovery
import Supervision

open Lean

namespace OpenMath.Flow

def orderedHead (input : Json) : Except String Json := do
  let rows ← fromJson? (α := List (String × Bool)) input
  return toJson (← Ordered.orderedHead rows)

structure Authorization where
  head : String
  subject : String
  busy : Bool
  queued : Bool
  limited : Bool
  priorAction : Bool
  deriving FromJson

def authorized (input : Json) : Except String Json := do
  let a ← fromJson? (α := Authorization) input
  return toJson (Recovery.authorized a.head a.subject a.busy a.queued a.limited a.priorAction)

structure Delivery where
  eligible : Bool
  success : Bool
  exactHolder : Bool
  received : Bool
  message : Bool
  deriving FromJson

def delivered (input : Json) : Except String Json := do
  let d ← fromJson? (α := Delivery) input
  return toJson (Recovery.delivered d.eligible d.success d.exactHolder d.received d.message)

structure Resumption where
  assigned : Bool
  ownInput : Bool
  external : Bool
  unresolved : Bool
  deriving FromJson

def canResume (input : Json) : Except String Json := do
  let r ← fromJson? (α := Resumption) input
  return toJson (Recovery.canResume r.assigned r.ownInput r.external r.unresolved)

def projection (record : Json) : Supervision.Projection := fun field =>
  match record.getObjVal? field.key with
  | .ok .null => some none
  | .ok (.str value) => some (some value)
  | _ => none

def matchesEpoch (input : Json) : Except String Json := do
  let expected ← input.getObjVal? "expected"
  let actual ← input.getObjVal? "actual"
  return toJson (Supervision.matchesEpoch (projection expected) (projection actual))

def decisions : List (String × (Json → Except String Json)) :=
  [("ordered-head", orderedHead), ("authorized", authorized), ("delivered", delivered),
   ("can-resume", canResume), ("matches-epoch", matchesEpoch)]

end OpenMath.Flow

def main : List String → IO UInt32
  | ["decide", name] => do
    match OpenMath.Flow.decisions.lookup name with
    | none =>
      IO.eprintln s!"Unknown decision {name}"
      return 2
    | some decision =>
      let line ← (← IO.getStdin).getLine
      let result := match Json.parse line >>= decision with
        | .ok value => Json.mkObj [("ok", value)]
        | .error message => Json.mkObj [("error", message)]
      IO.println result.compress
      return 0
  | _ => do
    IO.eprintln "usage: flow decide NAME"
    return 2
