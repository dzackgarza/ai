import WorkflowFile

open Lean OpenMath.Wire

namespace OpenMath.Native

abbrev Inputs := List (String × String)

def resolve (graph : Json) (previous : Json) (assigned : Inputs) : Except String Json := do
  let bound := previous.mergeObj (Json.mkObj (assigned.map fun (name,value) => (name,.str value)))
  let mut inputs := Json.mkObj []
  for (name, spec) in entries (get graph "inputs") do
    if get spec "type" != .str "string" then throw s!"Unsupported input type at {name}"
    let value := (bound.getObjVal? name).toOption.getD (get spec "default")
    if value == .null then
      if get spec "required" == .bool true then throw s!"Required input '{name}' not provided."
      continue
    unless value.getStr?.isOk do throw s!"Input '{name}' expected a string."
    let allowed := get spec "enum"
    if allowed != .null && !(rows allowed).contains value then
      throw s!"Input '{name}' is not one of {allowed.compress}"
    inputs := inputs.setObjVal! name value
  return inputs

/-- Resume replays the recorded prefix into a fresh view. A later loop can
    replace the local alias without losing the qualified result. -/
structure View where
  file : RunFile
  seen : Json
  deriving Inhabited

def aliases (results : Json) (name qualified : String) (result : StepResult) : Json :=
  let data := toJson result
  let values := results.setObjVal! name data
  if name == qualified then values else values.setObjVal! qualified data

def View.record (ctx : View) (pos : Position) (name : String) (result : StepResult) : View :=
  let qualified := pos.qualify name
  let file := {ctx.file with step_results := aliases ctx.file.step_results name qualified result}
  ⟨file, aliases ctx.seen name qualified result⟩

def View.value (ctx : View) (key : String) : Json :=
  match key.splitOn "." with
  | ["inputs",name] => get ctx.file.inputs name
  | ["context","run_id"] => .str ctx.file.run_id
  | "steps" :: path => path.foldl get ctx.seen
  | _ => .null

def View.env (ctx : View) : Env := fun key =>
  let value := ctx.value key
  if key == "steps.count-attempt.output.data.remaining" then
    Guard.remaining (value.getNat?.toOption.getD 0)
  else match value with
    | .str s => s
    | .bool b => toString b
    | .num n => toString n
    | _ => ""

/-- Interpolate a declared message or environment value exactly once.
    The command itself is fixed by the workflow. -/
def View.render (ctx : View) (template : String) (binding := false) : Except String String := do
  let first :: more := template.splitOn "{{" | return template
  let mut result := first
  for token in more do
    let [key, tail] := token.splitOn "}}" | throw "Invalid workflow reference"
    let key := key.trimAscii.toString
    match ctx.value key with
    | .str value => result := result ++ value ++ tail
    | other =>
      if binding then throw s!"Expected a string for environment reference {key}"
      result := result ++ (if other == .null then "" else other.compress) ++ tail
  return result

def View.clear (ctx : View) (key : String) : View :=
  {ctx with file := {ctx.file with inputs := ctx.file.inputs.setObjVal! key (.str "")}}

def choose (first : String) (rest : List String) (value : String) : Option String :=
  (first :: rest).find? fun option => option.toLower == value.toLower

theorem choice_enabled {first value picked : String} {rest : List String}
    (h : choose first rest value = some picked) (name : String) (env : Env) :
    ∃ rule ∈ (Frame.run (.gate name first rest)).rules,
      Execution.accepts env (.choose name picked) rule := by
  have member : picked ∈ first :: rest := List.mem_of_find?_eq_some h
  exact ⟨(.choose name picked, []), by simpa [Frame.rules] using member,
    by simp [Execution.accepts, Effect.enabled, Execution.expected]⟩

def gateResult (ctx : View) (step : Json) (name first : String) (rest : List String) :
    Except String (StepResult × View) := do
  let input := text (get step "verdict_input")
  let given := text (get ctx.file.inputs input)
  let message ← ctx.render (← step.getObjValAs? String "message")
  let options := get step "options"
  let output := json% {"message":$message,"options":$options,"on_reject":"retry",
    "choice":null,"show_file":null}
  let wait : StepResult := { type := "gate", status := .paused, output, options }
  if given.isEmpty then return (wait,ctx)
  if given.toLower == "reject" then
    return ({wait with output := output.setObjVal! "choice" (.str "reject")}, ctx.clear input)
  let some choice := choose first rest given
    | do
      let error := some s!"Gate step '{name}': verdict input '{input}' does not match any configured option."
      return ({wait with status := .failed, error}, ctx)
  return ({wait with status := .completed, output := output.setObjVal! "choice" (.str choice)},ctx)

def shellResult (step : Json) (name : String) (code : UInt32) (stdout stderr : String) : StepResult :=
  let output := json% {"exit_code":$(code.toNat), "stdout":$stdout, "stderr":$stderr}
  let error := fun e => {type := "shell", status := Status.failed, output, error := some e : StepResult}
  if code != 0 then error s!"Shell command exited with code {code}."
  else if get step "output_format" == .str "json" then
    match Json.parse stdout with
    | .ok data => {type := "shell", status := .completed, output := output.setObjVal! "data" data}
    | .error why => error s!"Shell step '{name}' declared output_format: json but stdout is not valid JSON: {why}"
  else {type := "shell", status := .completed, output}

theorem failed_command {step : Json} {name out err : String} {code : UInt32} (failed : code ≠ 0) :
    (shellResult step name code out err).status = .failed := by
  simp [shellResult, failed]

def shell (ctx : View) (step : Json) (name : String) : IO StepResult := do
  let fail := fun (message reason : String) =>
    {type := "shell", status := Status.failed, error := some message,
      output := json% {"exit_code":-1, "stdout":"", "stderr":$reason} : StepResult}
  let cmd ← IO.ofExcept (step.getObjValAs? String "run")
  let seconds := (get step "timeout").getNat?.toOption.getD 300
  if seconds == 0 || cmd.contains "{{" then throw (IO.userError s!"Invalid command in {name}")
  let mut env := #[]
  for (key, template) in entries (get step "env") do
    let value ← IO.ofExcept (template.getStr? >>= (ctx.render · true))
    if key.isEmpty || key.contains '=' || value.contains '\x00' then
      throw (IO.userError s!"Invalid shell binding {key}")
    env := env.push (key,some value)
  env := env.push ("SPECKIT_WORKFLOW_DIR",some ctx.file.workflow_dir)
  if (← IO.getEnv "SPECIFY_INIT_DIR").any (· != "") then
    env := env.push ("SPECIFY_INIT_DIR",some (← IO.currentDir).toString)
  try
    let out ← IO.Process.output {
      cmd := "timeout", env, args := #["--kill-after=5",toString seconds,"/bin/sh","-c",cmd]}
    if out.exitCode == 124 then
      return fail s!"Shell command timed out after {seconds} seconds." "timeout"
    return shellResult step name out.exitCode out.stdout out.stderr
  catch e => return fail s!"Shell command failed: {e}" e.toString

def stepResult (ctx : View) (step : Json) (action : Code) : IO (StepResult × View) := do
  match action with
  | .gate name first rest => IO.ofExcept (gateResult ctx step name first rest)
  | .shell name _ | .halt name => return (← shell ctx step name, ctx)
  | .branch _ guard .. =>
    let data := json% {"condition_result":$(guard.eval ctx.env)}
    return ({type := "if", status := .completed, output := data}, ctx)
  | .loop _ _ more _ =>
    let data := json% {"condition":$(get step "condition"),"max_iterations":$(more+1),"loop_type":"do-while"}
    return ({type := "do-while", status := .completed, output := data},ctx)
  | _ => throw (IO.userError "Expected a workflow step")

end OpenMath.Native
