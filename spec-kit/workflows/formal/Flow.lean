import Lean.Data.Json
import Ordered

open Lean

namespace OpenMath.Flow

def orderedHead (input : Json) : Except String Json := do
  let rows ← fromJson? (α := List (String × Bool)) input
  return toJson (← Ordered.orderedHead rows)

def decisions : List (String × (Json → Except String Json)) :=
  [("ordered-head", orderedHead)]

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
