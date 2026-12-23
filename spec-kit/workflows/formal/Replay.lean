import Author
import Management
import Evidence
import Expressions

namespace OpenMath

open Lean (Json toJson)
open Management Execution

private def onlyFields (j : Json) (allowed : List String) : Except String Unit := do
  for k in (← j.getObj?).keys do
    unless allowed.contains k do throw s!"unexpected field {k}"

private def textField (j : Json) (k : String) : Except String String := do
  (← j.getObjVal? k).getStr?

private def startingEnv (w : Workflow) (inputs : Json) : Except String Env := do
  onlyFields inputs (w.inputs.map Input.key)
  let obj ← inputs.getObj?
  let mut args := []
  for i in w.inputs do
    let key := i.key
    let val ← match i with
      | .optional _ initial => (obj.get? key |>.getD (.str initial)).getStr?
      | .required .. =>
        let val ← textField inputs key
        unless supplied val do throw s!"missing required input {key}"
        pure val
      | .choice _ values =>
        let val ← textField inputs key
        unless val ∈ values do throw s!"invalid choice for input {key}"
        pure val
    if key == "block_reason" && supplied val then throw "submit an explicit block at its occurrence"
    args := ("inputs." ++ key, val) :: args
  return fun k => (args.lookup k).getD ""

private def shellData (id : String) (data : Json) : Except String Env := do
  let _ ← data.getObj?
  let remaining ← if id == "count-attempt" then do
      let n ← (← data.getObjVal? "remaining").getNat?
      pure (Guard.remaining n)
    else pure ""
  return fun key => match key.splitOn "." with
    | ["steps","count-attempt","output","data","remaining"] => remaining
    | "steps" :: producer :: "output" :: "data" :: path =>
      if producer != id then "" else
        match path.foldlM Json.getObjVal? data with
        | .ok (.str s) => s
        | .ok (.bool b) => toString b
        | .ok (.num n) => toString n
        | _ => ""
    | _ => ""

private def externalOutput (prior : Env) (id : String) (out : Json) : Except String Env := do
  let _ ← out.getObj?
  let lookup := fun (k : String) => match k.splitOn "." with
    | "steps" :: producer :: "output" :: path =>
      if producer == id then (path.foldlM Json.getObjVal? out).toOption.getD Json.null
      else (Json.parse (prior (k ++ "#json"))).toOption.getD Json.null
    | _ => Json.null
  let fields : Expressions.Fields := fun k =>
    match lookup k with
    | .str s => .text s
    | .bool b => .flag b
    | .num n => match (Json.num n).getNat? with | .ok m => .count m | _ => .missing
    | _ => .missing
  return fun k => if k.endsWith "#json" then (lookup (k.dropEnd 5).toString).compress
    else Expressions.project fields k

private def decodeRequest (w : Workflow) (s : Session) (j : Json) : Except String Request := do
  let actor ← textField j "actor"
  let revision ← (← j.getObjVal? "revision").getNat?
  let action ← textField j "action"
  let administrative := ["claim","handoff","unclaim"].contains action
  let step ← if administrative then pure s.ticket.step else textField j "step"
  let expected := match action with
    | "handoff" => ["holder"]
    | "block" => ["reason"]
    | "unblock" => ["evidence"]
    | "choose" => ["value"]
    | "success" => if w.id.startsWith "mr-" then ["output"] else ["data"]
    | _ => []
  onlyFields j (["actor","revision","action"] ++ (if administrative then [] else ["step"]) ++ expected)
  let op ← match action with
    | "claim" => pure Operation.claim
    | "handoff" => pure (.handoff (← textField j "holder"))
    | "unclaim" => pure .unclaim
    | "block" =>
      if !w.inputs.any (·.key == "block_reason") then
        if let .active _ := s.cursor then throw "this workflow has no explicit gate blocker"
      pure (.block (← textField j "reason"))
    | "unblock" => pure (.unblock (← textField j "evidence"))
    | "choose" => pure (.record (.move (.choose step (← textField j "value"))))
    | "success" =>
      let output ← if w.id.startsWith "mr-" then
          externalOutput s.cursor.current.env step (← j.getObjVal? "output")
        else shellData step (((← j.getObj?).get? "data").getD (Json.mkObj []))
      pure (.record (.move (.success step) output))
    | "halt" => pure (.record (.move (.halt step)))
    | "reject" => if w.id == "speckit" then pure (.record (.move (.choose step "abort"))) else pure (.record (.suspend (.rejected step)))
    | "fail" => pure (.record (.suspend (.failed step)))
    | "retry" => pure (.record .release)
    | _ => throw s!"unknown action {action}"
  return ⟨{ s.ticket with revision, step }, actor, op⟩

private def snapshot (s : Session) : Json :=
  let c := s.cursor.current
  let status := match s.cursor with
    | .held _ => if s.blocked.isSome then "blocked" else "held"
    | .active ⟨[], env⟩ => if env "$failed" == "" then "completed" else "failed"
    | .active _ => "active"
  let choices := match c.stack with
    | .run (.gate _ x xs) :: _ => x :: xs
    | _ => []
  Json.mkObj [
    ("revision", toJson s.revision), ("holder", toJson s.holder),
    ("status", toJson status), ("step", toJson s.ticket.step),
    ("scope", toJson s.ticket.scope), ("choices", toJson choices),
    ("blocked", toJson s.blocked), ("failedAt", toJson (c.env "$failed")),
    ("remainingWeight", toJson (weight c.stack))]

def replayRequest (workflows : List Workflow) (j : Json) : Except String Json := do
  onlyFields j ["workflow", "version", "runId", "authority", "inputs", "events", "seal"]
  let workflow ← textField j "workflow"
  let version ← textField j "version"
  let [w] := workflows.filter (·.id == workflow) | throw s!"unknown or ambiguous workflow {workflow}"
  unless version == w.version do throw s!"expected version {w.version} of {workflow}"
  let inputs ← j.getObjVal? "inputs"
  let env ← startingEnv w inputs
  let runId ← textField j "runId"
  let authority ← textField j "authority"
  let unit := if workflow.startsWith "mr-" then env "inputs.campaign_dir" else env "inputs.work_unit"
  let key : Binding := ⟨runId, workflow, version, unit, authority⟩
  let some initial := admit key w.code env | throw "missing run identity, work unit or authority"
  let mut states := #[snapshot initial]
  let mut s := initial
  for raw in (← (← j.getObjVal? "events").getArr?) do
    let q ← (decodeRequest w s raw).mapError (fun msg => s!"revision {s.revision}: {msg}")
    let some updated := submit s q | throw s!"request refused at revision {s.revision}, step {s.ticket.step}"
    s := updated
    states := states.push (snapshot s)
  let verified ← match (← j.getObj?).get? "seal" with
    | none => pure []
    | some proof => do pure [("seal", ← Evidence.checkSessionJSON s proof)]
  return Json.mkObj (verified ++ [("workflow", toJson workflow), ("version", toJson version),
    ("runId", toJson runId), ("workUnit", toJson key.workUnit), ("authority", toJson authority),
    ("states", .arr states)])

def replayMain (workflows : List Workflow) (args : List String) : IO Unit := do
  unless args.isEmpty do throw (IO.userError "expected a JSON trace on standard input")
  let raw ← (← IO.getStdin).readToEnd
  let input ← IO.ofExcept (Json.parse raw)
  let result ← IO.ofExcept (if (input.getObjVal? "workflow").isOk then
    replayRequest workflows input else Evidence.checkJSON input)
  IO.println result.compress

end OpenMath
