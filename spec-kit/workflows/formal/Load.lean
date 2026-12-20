import Machine
import Lean.Data.Json

namespace OpenMath
open Lean (Json)

private def field (row : Json) (key : String) : Except String String := do
  let value ← (← row.getObjVal? key).getStr?
  if value.trimAscii.isEmpty then throw s!"empty {key}"
  return value

private def children (row : Json) (key : String) : Except String (List Json) := do
  let rows ← (← row.getObjVal? key).getArr?
  if rows.isEmpty then throw s!"empty {key}"
  return rows.toList

private def inventory : Nat → List Json → Except String (List (String × Json))
  | 0, _ => throw "invalid source depth"
  | n+1, rows => do
    let mut result := []
    for row in rows do
      result := result ++ [(← field row "id", row)]
      for key in ["steps", "then", "else"] do
        if (← row.getObj?).contains key then
          result := result ++ (← inventory n (← children row key))
    return result

private def guardSource (inputs : List String) (nodes : List (String × Json))
    (row : Json) : Except String Guard := do
  let g ← parseGuard (← field row "condition")
  for (key, value) in g.atoms do
    match key.splitOn "." with
    | ["inputs", name] =>
      unless name ∈ inputs do throw s!"unknown input {key}"
    | "steps" :: name :: "output" :: path =>
      let some source := nodes.lookup name | throw s!"unknown producer {name}"
      match ← field source "type", path with
      | "gate", ["choice"] =>
        unless value ≠ "reject" ∧ (← children source "options").contains (.str value) do
          throw s!"unknown choice {value} at {key}"
      | "if", ["condition_result"] =>
        unless value ∈ ["true", "false"] do throw s!"non-Boolean result at {key}"
      | "shell", "data" :: _ :: _ => pure ()
      | _, _ => throw s!"unsupported output {key}"
    | _ => throw s!"unknown reference {key}"
  return g

private def decode (inputs : List String) (nodes : List (String × Json)) :
    Nat → List Json → Except String Code
  | 0, _ => throw "step count exceeded"
  | n+1, rows => do
    let parts ← rows.mapM fun row => do
      let name ← field row "id"
      let obj ← row.getObj?
      let block := fun key => do decode inputs nodes n (← children row key)
      match ← field row "type" with
      | "shell" =>
        let command ← field row "run"
        if command.startsWith "printf " && command.trimAscii.endsWith ">&2; exit 1" then
          return Code.halt name
        return Code.shell name (← (obj.get? "strict" |>.getD (.bool false)).getBool?)
      | "gate" =>
        let _ ← field row "message"
        unless (← field row "verdict_input") ∈ inputs do throw s!"unknown verdict input at {name}"
        let choices ← (← children row "options").mapM Json.getStr?
        unless (← field row "on_reject") == "retry" && choices.contains "reject" &&
            choices.eraseDups == choices && choices.all (!·.isEmpty) do
          throw s!"unsupported gate at {name}"
        let first :: rest := choices.erase "reject" | throw s!"no advancing choice at {name}"
        return Code.gate name first rest
      | "if" =>
        let no ← if obj.contains "else" then block "else" else pure .skip
        return Code.branch name (← guardSource inputs nodes row) (← block "then") no
      | "do-while" =>
        let .succ more := ← (← row.getObjVal? "max_iterations").getNat?
          | throw s!"nonpositive loop bound at {name}"
        return Code.loop name (← guardSource inputs nodes row) more (← block "steps")
      | other => throw s!"unsupported step {name} of type {other}"
    return parts.foldr .seq .skip

private def loadOne (doc : Json) : Except String (String × Code) := do
  let name ← field (← doc.getObjVal? "workflow") "id"
  let inputs := (← (← doc.getObjVal? "inputs").getObj?).keys
  let rows ← children doc "steps"
  let nodes ← inventory (doc.compress.length + 1) rows
  let ids := nodes.map Prod.fst
  unless ids.eraseDups == ids do throw s!"duplicate step in {name}"
  let code ← (decode inputs nodes nodes.length rows).mapError (fun msg => s!"{name}: {msg}")
  unless code.ids == ids do throw s!"step coverage mismatch in {name}"
  return (name, code)

def load (data : Json) : Except String (List (String × Code)) := do
  let all ← (← data.getArr?).toList.mapM loadOne
  let names := all.map Prod.fst
  unless !names.isEmpty && names.eraseDups == names do throw "no workflows or duplicate workflow"
  return all

end OpenMath

namespace OpenMath

def gateCalls (data : Lean.Json) : Except String (List (String × String × String)) := do
  let mut calls := []
  for doc in (← data.getArr?) do
    let workflow ← field (← doc.getObjVal? "workflow") "id"
    let nodes ← inventory (doc.compress.length + 1) (← children doc "steps")
    for (id, node) in nodes do
      if (← field node "type") != "gate" then continue
      let words := ((← field node "message").splitToList Char.isWhitespace).filter (!·.isEmpty)
      let mut count := 0
      for suffix in (String.intercalate " " words).splitOn "speckit-flow start --workflow " |>.drop 1 do
        let target := (suffix.takeWhile (fun c => c.isAlphanum || c == '-')).toString
        calls := (workflow, id, target) :: calls
        count := count + 1
      unless count == (words.filter (· == "--workflow")).length do
        throw s!"unrecognized child launch at {workflow}/{id}"
  return calls.reverse

end OpenMath
