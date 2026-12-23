import Wire

open Lean

namespace OpenMath.Orchestrator

open Wire

def archived (agents : List Json) : List String :=
  (agents.filter fun agent => truthy (get agent "archived")).map fun agent => text (get agent "chat")

theorem archived_only {agents : List Json} {chat : String} (member : chat ∈ archived agents) :
    ∃ agent ∈ agents, truthy (get agent "archived") = true ∧ text (get agent "chat") = chat := by
  simp only [archived, List.mem_map, List.mem_filter] at member
  obtain ⟨agent, ⟨inside, flag⟩, name⟩ := member
  exact ⟨agent, inside, flag, name⟩

theorem archived_all {agents : List Json} {agent : Json} (inside : agent ∈ agents)
    (flag : truthy (get agent "archived") = true) : text (get agent "chat") ∈ archived agents := by
  simp only [archived, List.mem_map, List.mem_filter]
  exact ⟨agent, ⟨inside, flag⟩, rfl⟩

def applies (question : Json) (answers : List (String × Json)) : Bool :=
  let condition := get question "when"
  !truthy condition || match answers.lookup (text (get condition "question")) with
    | none | some .null => false
    | some prior =>
      match condition.getObjVal? "in" with
      | .ok allowed => (rows allowed).contains (get prior "value")
      | .error _ => get prior "value" == get condition "value"

def condition (clause : Json) : String :=
  let wanted := match clause.getObjVal? "in" with
    | .ok allowed => s!"one of {dumps allowed}"
    | .error _ => dumps (get clause "value")
  s!"{text (get clause "question")} is {wanted}"

def shape : Json → Option (Json × Json)
  | .obj fields =>
    if fields.toList.map Prod.fst == ["evidence", "value"] then
      some (get (.obj fields) "value", get (.obj fields) "evidence")
    else none
  | _ => none

def located : Json → Bool
  | .str evidence => !blank evidence
  | _ => false

def fits (question value : Json) : Bool :=
  match get question "type", value with
  | .str "bool", .bool _ => true
  | .str "bool", _ => false
  | .str "enum", chosen => (rows (get question "options")).contains chosen
  | .str "locator", chosen | .str "text", chosen => located chosen
  | _, _ => true

def misfit (question : Json) : String :=
  let id := text (get question "id")
  match get question "type" with
  | .str "bool" => s!"{id} needs true or false"
  | .str "enum" => s!"{id} needs one of {quoted ((rows (get question "options")).map text)}"
  | kind => s!"{id} needs a nonempty {text kind}"

def judge (answers : List (String × Json)) (question : Json) : List String :=
  let id := text (get question "id")
  let answer := (answers.lookup id).getD .null
  if !applies question answers then
    if answer == .null then [] else [s!"{id} applies only when {condition (get question "when")}"]
  else match shape answer with
    | none => [s!"{id} needs an object with value and evidence"]
    | some (value, evidence) =>
      (if located evidence then [] else [s!"{id} needs an evidence locator"])
        ++ if fits question value then [] else [misfit question]

def validate (questions : List Json) (answers : List (String × Json)) : List String :=
  ((answers.map Prod.fst).filter fun name =>
      !questions.any fun question => get question "id" == .str name).map
    (fun name => s!"{name} answers no question of this cycle")
  ++ questions.flatMap (judge answers)

theorem judged {questions : List Json} {answers : List (String × Json)}
    (ok : validate questions answers = []) {question : Json} (member : question ∈ questions) :
    judge answers question = [] := by
  simp only [validate, List.append_eq_nil_iff, List.flatMap_eq_nil_iff] at ok
  exact ok.2 question member

theorem known {questions : List Json} {answers : List (String × Json)}
    (ok : validate questions answers = []) {name : String} (member : name ∈ answers.map Prod.fst) :
    ∃ question ∈ questions, (get question "id" == .str name) = true := by
  simp only [validate, List.append_eq_nil_iff, List.map_eq_nil_iff, List.filter_eq_nil_iff] at ok
  have found := ok.1 name member
  simpa using found

theorem answered {answers : List (String × Json)} {question : Json}
    (ok : judge answers question = []) (due : applies question answers = true) :
    ∃ value evidence, shape ((answers.lookup (text (get question "id"))).getD .null) = some (value, evidence)
      ∧ located evidence = true ∧ fits question value = true := by
  simp only [judge, due, Bool.not_true, Bool.false_eq_true, ite_false] at ok
  split at ok
  · cases ok
  · rename_i value evidence found
    refine ⟨value, evidence, found, ?_, ?_⟩
    · by_cases held : located evidence = true
      · exact held
      · simp [held] at ok
    · by_cases held : fits question value = true
      · exact held
      · simp [held] at ok

theorem silent {answers : List (String × Json)} {question : Json}
    (ok : judge answers question = []) (idle : applies question answers = false) :
    ((answers.lookup (text (get question "id"))).getD .null == .null) = true := by
  simp only [judge, idle, Bool.not_false, ite_true] at ok
  by_cases none : ((answers.lookup (text (get question "id"))).getD .null == .null) = true
  · exact none
  · simp [none] at ok

def provider (args : Array String) : IO String := do
  let out ← IO.Process.output { cmd := "openmath-status", args }
  if out.exitCode != 0 then
    throw (IO.userError s!"openmath-status {" ".intercalate args.toList} exited {out.exitCode}: {out.stderr.trimAscii}")
  return out.stdout

def stop : IO Unit := do
  let chats := archived (rows (← IO.ofExcept (Json.parse (← provider #["vm", "agents", "--json"]))))
  for chat in chats do
    discard <| provider #["stop", chat]
  IO.println (Json.mkObj [("stopped", Json.arr (chats.map Json.str).toArray)]).compress

def answers (run : System.FilePath) (stem : String) : IO Unit := do
  let load (path : System.FilePath) : IO Json := do IO.ofExcept (Json.parse (← IO.FS.readFile path))
  let questions ← load (run / s!"{stem}questions.json")
  let target := run / s!"{stem}answers.json"
  let parts := run / s!"{stem}answers.d"
  let split ← parts.isDir
  let paths ← if split then
      pure (((← parts.readDir).toList.map (·.path)).filter (·.extension == some "json")
        |>.mergeSort fun a b => !decide (b.toString < a.toString))
    else if ← target.pathExists then pure [target] else pure []
  let mut given : List (String × Json) := []
  for path in paths do
    let name := (path.fileName.getD "")
    let .obj batch ← load path | throw (IO.userError s!"{name} needs an object keyed by question ID")
    let repeated := (batch.toList.map Prod.fst).filter fun key => given.any (·.1 == key)
    unless repeated.isEmpty do
      throw (IO.userError s!"{name} repeats answers for {quoted repeated}")
    given := given ++ batch.toList
  let errors := validate (rows questions) given
  unless errors.isEmpty do throw (IO.userError ("\n".intercalate errors))
  if split then IO.FS.writeFile target (Json.mkObj given).pretty
  IO.println (Json.mkObj [("answered", given.length)]).compress

def guarded (action : IO Unit) : IO UInt32 := do
  try
    action
    return 0
  catch error =>
    IO.eprintln error
    return 1

def main : List String → IO UInt32
  | ["stop"] => guarded stop
  | ["answers", run] => guarded (answers run "")
  | ["answers", run, stem] => guarded (answers run stem)
  | _ => do
    IO.eprintln "usage: flow orchestrator stop | answers RUN [STEM]"
    return 2

end OpenMath.Orchestrator
