import Author
import Completion

namespace OpenMath
open Lean (Json)
open Execution

namespace Upstream

private def fields (j : Json) (allowed : List String) : Except String Unit := do
  for key in (← j.getObj?).keys do
    unless key ∈ allowed do throw s!"unsupported upstream field {key}"

private def string (j : Json) (field : String) : Except String String := do
  let value ← (← j.getObjVal? field).getStr?
  if value.trimAscii.isEmpty then throw s!"empty upstream field {field}"
  return value

private def input (name : String) (row : Json) : Except String Input := do
  fields row ["type","required","default","prompt"]
  unless (← string row "type") == "string" do throw s!"unsupported input {name}"
  let obj ← row.getObj?
  let prompt ← ((obj.get? "prompt").getD (.str "")).getStr?
  if obj.contains "required" then
    unless (← (← row.getObjVal? "required").getBool?) && !obj.contains "default" do
      throw s!"unsupported input contract {name}"
    return .required name prompt
  return .optional name (← (← row.getObjVal? "default").getStr?)

def rejected (id : String) : Instruction :=
  .branch (id ++ "-rejected")
    ⟨"{{ steps." ++ id ++ ".output.choice == 'abort' }}",
      .eq ("steps." ++ id ++ ".output.choice") "abort"⟩
    [.halt (id ++ "-abort") "Review rejected"] []

def gate (id verdict message : String) : Instruction :=
  .gate id {
    verdict, first := "approve", alternatives := ["abort"], brief := .text message,
    conduct := { outcomes := [.approved "approve", .setback "abort"] } }

def rejection (id : String) : List Receipt :=
  [.move (.choose id "abort"), internal, internal, internal, .move (.halt (id ++ "-abort"))]

theorem reject_stops (id verdict message : String) (tail : List Instruction)
    (frames : List Frame) (env : Env) :
    ∃ out, replay (.active ⟨.run (gate id verdict message).code ::
      .run (Instruction.block (rejected id :: tail)) :: frames, env⟩) (rejection id) =
      some (.active ⟨[],out⟩) ∧ out "$failed" = id ++ "-abort" := by
  simp [gate,rejected,Instruction.block,Instruction.code,rejection,replay,internal,
    consume,advance,Frame.rules,accepts,Effect.enabled,expected,successor,Effect.apply,Guard.eval]

private theorem forced {s t u : Run} {r : Receipt} (one : consume s internal = some t)
    (other : consume s r = some u) : u = t := by
  cases h : visible r with
  | false => rw [invisible_internal h, one] at other; exact (Option.some.inj other).symm
  | true => rw [visible_quiet other h] at one; contradiction

private theorem controls {n : Nat} {s t u : Run} {rs : List Receipt}
    (fixed : replay s (List.replicate n internal) = some t)
    (path : replay s rs = some u) (endState : u.current.stack = []) :
    ∃ suffix, replay t suffix = some u := by
  induction n generalizing s rs with
  | zero => cases fixed; exact ⟨_,path⟩
  | succ n ih =>
    cases h : consume s internal with
    | none => simp [List.replicate_succ,replay,h] at fixed
    | some v =>
      cases rs with
      | nil =>
        cases path
        have lt := decrease (move_step h)
        simp [endState,weight] at lt
      | cons r rs =>
        cases h' : consume s r with
        | none => simp [replay,h'] at path
        | some w =>
          cases forced h h'
          exact ih (s := v) (rs := rs)
            (by simpa [List.replicate_succ,replay,h] using fixed)
            (by simpa [replay,h'] using path)

private theorem terminal {env : Env} {rs : List Receipt} {t : Run}
    (ok : replay (.active ⟨[],env⟩) rs = some t) : t = .active ⟨[],env⟩ := by
  induction rs with
  | nil => cases ok; rfl
  | cons r rs ih =>
    cases r <;> try contradiction
    exact ih ok

private theorem forcedHalt {id : String} {tail : List Frame} {env : Env} {rs : List Receipt} {t : Run}
    (ok : replay (.active ⟨.run (.halt id) :: tail,env⟩) rs = some t)
    (done : t.current.stack = []) : t.current.env "$failed" = id := by
  cases rs with
  | nil => cases ok; contradiction
  | cons r rs =>
    cases first : consume (.active ⟨.run (.halt id) :: tail,env⟩) r with
    | none => simp [replay,first] at ok
    | some x =>
      have rest : replay x rs = some t := by simpa [replay,first] using ok
      cases sound first with
      | suspend wait => cases wait
      | advance step =>
        cases step with
        | take _ _ _ _ rule member _ =>
          simp [Frame.rules] at member
          subst rule
          rw [terminal rest]
          simp [Run.current]

theorem reject_cannot_succeed (id verdict message : String) (tail : List Instruction)
    (frames : List Frame) (env : Env) (rs : List Receipt) (t : Run)
    (path : replay (.active ⟨.run (gate id verdict message).code ::
      .run (Instruction.block (rejected id :: tail)) :: frames, env⟩)
      (.move (.choose id "abort") :: rs) = some t)
    (done : t.current.stack = []) : t.current.env "$failed" = id ++ "-abort" := by
  let start := Run.active ⟨.run (gate id verdict message).code ::
      .run (Instruction.block (rejected id :: tail)) :: frames, env⟩
  have fixed : ∃ rest out, replay start (.move (.choose id "abort") :: List.replicate 3 internal) =
      some (.active ⟨.run (.halt (id ++ "-abort")) :: rest,out⟩) := by
    simp [start,gate,rejected,Instruction.block,Instruction.code,List.replicate_succ,
      replay,internal,consume,advance,Frame.rules,accepts,Effect.enabled,expected,successor,Effect.apply,Guard.eval]
  obtain ⟨rest,out,p⟩ := fixed
  change replay start _ = some t at path
  cases h : consume start (.move (.choose id "abort")) with
  | none => simp [replay,h] at p
  | some x =>
    simp only [replay,h,Option.bind_some] at p path
    obtain ⟨_,h⟩ := controls p path done
    exact forcedHalt h done

private def lower (row : Json) : Except String (List Instruction) := do
  let id ← string row "id"
  if (← row.getObj?).contains "command" then
    fields row ["id","command","integration","input"]
    let command ← string row "command"
    let supplied ← row.getObjVal? "input"
    fields supplied ["args"]
    let integration ← string row "integration"
    let args ← string supplied "args"
    unless command.startsWith "speckit." && command.length > 8 &&
        integration == "{{ inputs.integration }}" && args == "{{ inputs.spec }}" do
      throw s!"unsupported command binding at {id}"
    return [.shell id { run := command, env := [("INTEGRATION",integration),("ARGS",args)] }]
  fields row ["id","type","message","verdict_input","options","on_reject"]
  let options ← (← (← row.getObjVal? "options").getArr?).toList.mapM Json.getStr?
  unless (← string row "type") == "gate" && options == ["approve","reject"] &&
      (← string row "on_reject") == "abort" do throw s!"unsupported verdict at {id}"
  return [gate id (← string row "verdict_input") (← string row "message"), rejected id]

end Upstream

open Upstream in
def upstream (j : Json) : Except String Workflow := do
  fields j ["schema_version","workflow","requires","inputs","steps"]
  let header ← j.getObjVal? "workflow"
  fields header ["id","name","version","author","description"]
  let req ← j.getObjVal? "requires"
  fields req ["speckit_version","integrations"]
  let integrations ← req.getObjVal? "integrations"
  fields integrations ["any"]
  let names ← (← (← integrations.getObjVal? "any").getArr?).toList.mapM Json.getStr?
  unless (← string j "schema_version") == "1.0" && (← string header "author") == "GitHub" &&
      (← string header "id") == "speckit" && !names.isEmpty &&
      (← string req "speckit_version").startsWith ">=" do throw "unsupported upstream dialect"
  let parameters ← (← j.getObjVal? "inputs").getObj?
  let inputs ← parameters.toList.mapM fun (name,row) => input name row
  unless inputs.any (fun i => match i with | .required "spec" _ => true | _ => false) &&
      inputs.any (fun i => i.key == "integration") do throw "missing upstream command input"
  let rows ← (← j.getObjVal? "steps").getArr?
  let ids ← rows.toList.mapM (string · "id")
  let w : Workflow := {
    id := ← string header "id"
    name := ← string header "name"
    version := ← string header "version"
    description := ← string header "description"
    inputs := .required "work_unit" :: inputs
    steps := (← rows.toList.mapM lower).flatten
    required := [("", ids)] }
  w.validate
  unless (Completion.find? w).isSome do throw "no successful upstream control path"
  return w

end OpenMath
