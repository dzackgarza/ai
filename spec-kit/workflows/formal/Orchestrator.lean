import Recovery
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

def named (ref : Json) : Bool :=
  ["team", "project", "session"].all fun key => located (get ref key)

def exact (need ref : Json) : Bool :=
  named ref && if get need "kind" == .str "new" then
      ["team", "project"].all (fun key => get ref key == get (get need "ref") key)
        && !(rows (get need "sessions")).contains (get ref "session")
    else ref == get need "ref"

def confirms (need : Json) (status : String) (receipt : Json) : Bool :=
  Recovery.delivered
    ([Json.str "send", .str "recover", .str "start", .str "new"].contains (get need "kind"))
    (status == "0") (exact need (get receipt "chat"))
    (get receipt "outcome" == .str "delivered") (located (get receipt "message_id"))

def confirmedReceipt (need : Json) (status output : String) : Json :=
  match Json.parse output with
  | .ok receipt => if confirms need status receipt then receipt else .null
  | .error _ => .null

def evident : Json → Bool
  | .str evidence => !blank evidence
  | .null => false
  | _ => true

def reconciled (pending result : Json) : Bool :=
  get result "outcome" == .str "done" && evident (get result "evidence")
    && ["cycle", "key", "repository", "command_sha256"].all
      (fun key => get pending key == get (get result "provider_result") key)
    && (!truthy (get pending "message_id")
      || get pending "message_id" == get (get result "provider_result") "message_id")
    && confirms pending "0" (get result "provider_result")

def message (result : Json) : Json := get (get result "provider_result") "message_id"

def marked (kind : String) (result : Json) (log : List Json) : List Json :=
  log.filter fun row => get row "id" == message result && get row "kind" == .str kind

def before (first second : Json) : Bool :=
  match first.getInt?, second.getInt? with
  | .ok a, .ok b => decide (a < b)
  | _, _ => false

def confirmedLog (ticket result : Json) (log : List Json) (digest : String) : Bool :=
  match marked "user" result log, marked "delivered" result log with
  | [sent], [arrived] =>
    reconciled ticket result && before (get sent "seq") (get arrived "seq")
      && if truthy (get ticket "payload_sha256") then get ticket "payload_sha256" == .str digest
        else get ticket "message_id" == message result
  | _, _ => false

theorem logged {ticket result : Json} {log : List Json} {digest : String}
    (ok : confirmedLog ticket result log digest = true) :
    reconciled ticket result = true ∧ (marked "user" result log).length = 1
      ∧ (marked "delivered" result log).length = 1 := by
  unfold confirmedLog at ok
  split at ok
  · rename_i sent arrived one other
    simp only [Bool.and_eq_true] at ok
    exact ⟨ok.1.1, by simp [one], by simp [other]⟩
  · cases ok

theorem confirmed {need : Json} {status : String} {receipt : Json}
    (ok : confirms need status receipt = true) :
    status = "0" ∧ exact need (get receipt "chat") = true
      ∧ (get receipt "outcome" == .str "delivered") = true
      ∧ located (get receipt "message_id") = true := by
  obtain ⟨_, success, holder, received, message⟩ := Recovery.delivery_iff.mp ok
  exact ⟨by simpa using success, holder, received, message⟩

theorem exact_named {need ref : Json} (ok : exact need ref = true) : named ref = true := by
  simp only [exact, Bool.and_eq_true] at ok
  exact ok.1

theorem reconciled_confirmed {pending result : Json} (ok : reconciled pending result = true) :
    confirms pending "0" (get result "provider_result") = true
      ∧ (get result "outcome" == .str "done") = true := by
  simp only [reconciled, Bool.and_eq_true] at ok
  exact ⟨ok.2, ok.1.1.1.1⟩

def provider (args : Array String) : IO String := do
  let out ← IO.Process.output { cmd := "openmath-status", args }
  if out.exitCode != 0 then
    throw (IO.userError s!"openmath-status {" ".intercalate args.toList} exited {out.exitCode}: {out.stderr.trimAscii}")
  return out.stdout

def timed (seconds : Nat) (args : Array String) : IO String := do
  let out ← IO.Process.output { cmd := "timeout", args := #[toString seconds, "openmath-status"] ++ args }
  if out.exitCode != 0 then
    throw (IO.userError s!"openmath-status {" ".intercalate args.toList} exited {out.exitCode}")
  return out.stdout

def load (path : System.FilePath) : IO Json := do
  IO.ofExcept (Json.parse (← IO.FS.readFile path))

def strip (value : String) : String :=
  String.ofList ((value.toList.dropWhile space).reverse.dropWhile space).reverse

def sha256 (value : String) : IO String := do
  let child ← IO.Process.spawn { cmd := "sha256sum", stdin := .piped, stdout := .piped }
  let (input, child) ← child.takeStdin
  input.putStr value
  input.flush
  let digest ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  if (← child.wait) != 0 then throw (IO.userError "sha256sum failed")
  return ((← IO.ofExcept digest.get).splitOn " ").headD ""

def fileDigest (path : System.FilePath) : IO String := do
  let out ← IO.Process.output { cmd := "sha256sum", args := #[path.toString] }
  if out.exitCode != 0 then throw (IO.userError s!"sha256sum {path} failed")
  return (out.stdout.splitOn " ").headD ""

def receiptFile (run : System.FilePath) (key : String) : String :=
  (run / "receipts" / ((key.replace "/" "_").replace ":" "_" ++ ".json")).toString

def readReceipt (run : System.FilePath) (key : String) (decision : Json) : IO Json := do
  try
    let status := strip (← IO.FS.readFile (receiptFile run key ++ ".exit"))
    return confirmedReceipt decision status (← IO.FS.readFile (receiptFile run key ++ ".out"))
  catch _ => return .null

def verified (ticket result : Json) : IO Bool := do
  if !reconciled ticket result then return false
  try
    let ref := get (get result "provider_result") "chat"
    let repository := text (get ticket "repository")
    let holders := (rows (← IO.ofExcept (Json.parse (← timed 60 #["status", "--json"])))).filter fun row =>
      get row "ref" == ref && get (get row "repository") "repository" == .str repository
    if holders.length != 1 then return false
    let target := s!"{"/".intercalate ((repository.splitOn "/").drop 1)}/{text (get ref "session")}"
    let lines := ((← timed 120 #["log", target, "--all", "--json"]).splitOn "\n").filter (!blank ·)
    let log ← lines.mapM fun line => IO.ofExcept (Json.parse line)
    let sent := ((marked "user" result log).map fun row => text (get row "text")).headD ""
    return confirmedLog ticket result log (← sha256 sent)
  catch _ => return false

def lossy (bytes : ByteArray) : String :=
  match String.fromUTF8? bytes with
  | some value => value
  | none => String.ofList (bytes.toList.map fun byte =>
      if byte < 128 then Char.ofNat byte.toNat else '\uFFFD')

/-- The exit statuses of a command that sent nothing: the provider answers 3 for a busy chat, and the check before
the command answers 75, a temporary failure. Another status leaves open whether the message went out. -/
def unsent : List (String × String) := [("3", "skipped"), ("75", "refused")]

def receipts (run : System.FilePath) (withWork : Bool) : IO Unit := do
  let plan ← load (run / "plan.json")
  let decisions := get plan "decisions"
  let mut errors : Array String := #[]
  let mut sent : Array Json := #[]
  let mut failed : Array Json := #[]
  for row in rows (get plan "commands") do
    let id := text (get row "id")
    let base := receiptFile run id
    unless ← System.FilePath.pathExists (base ++ ".exit") do
      errors := errors.push s!"{id} has no recorded exit status; run actions.sh"
      continue
    let status := strip (← IO.FS.readFile (base ++ ".exit"))
    let receipt ← readReceipt run id (get decisions id)
    if receipt == .null then
      let error ← if ← System.FilePath.pathExists (base ++ ".err") then
          pure (strip (lossy (← IO.FS.readBinFile (base ++ ".err")))) else pure ""
      let code := if !status.isEmpty && status.all Char.isDigit then toJson status.toNat! else .null
      failed := failed.push (Json.mkObj [("id", id), ("exit", code),
        ("outcome", (unsent.lookup status).getD "unconfirmed"), ("error", error)])
    else
      sent := sent.push (Json.mkObj [("id", id), ("exit", (0 : Nat)), ("message_id", get receipt "message_id")])
  let work := if withWork then rows (get plan "work") else []
  let done ← if !work.isEmpty && (← (run / "work.json").pathExists) then load (run / "work.json")
    else pure .null
  let mut checked : Array (String × Json) := #[]
  for row in work do
    let id := text (get row "id")
    let result := get done id
    let ticket := get (get decisions id) "pending"
    if truthy ticket && get result "outcome" == .str "done" then
      if ← verified ticket result then checked := checked.push (id, result)
      else errors := errors.push s!"{id} lacks a verified provider delivery; record obstacle if unresolved"
    unless [Json.str "done", .str "obstacle"].contains (get result "outcome")
        && evident (get result "evidence") do
      errors := errors.push s!"{id} needs work.json with outcome done or obstacle and its evidence"
  unless errors.isEmpty do throw (IO.userError ("\n".intercalate errors.toList))
  unless checked.isEmpty do
    IO.FS.writeFile (run / "verified-deliveries.json") (Json.mkObj checked.toList).pretty
  IO.println (Json.mkObj [("executed", Json.arr sent), ("failed", Json.arr failed),
    ("work", work.length)]).compress

def stop : IO Unit := do
  let chats := archived (rows (← IO.ofExcept (Json.parse (← provider #["vm", "agents", "--json"]))))
  for chat in chats do
    discard <| provider #["stop", chat]
  IO.println (Json.mkObj [("stopped", Json.arr (chats.map Json.str).toArray)]).compress

/-- The answers of several files in the order of the files. An ID that an earlier file answered already is refused. -/
def gathered : List (String × Json) → List (String × List (String × Json)) → Except String (List (String × Json))
  | given, [] => .ok given
  | given, (name, batch) :: rest =>
    let repeated := (batch.map Prod.fst).filter fun key => given.any (·.1 == key)
    if repeated.isEmpty then gathered (given ++ batch) rest
    else .error s!"{name} repeats answers for {quoted repeated}"

def answers (run : System.FilePath) (stem : String) : IO Unit := do
  let questions ← load (run / s!"{stem}questions.json")
  let target := run / s!"{stem}answers.json"
  let parts := run / s!"{stem}answers.d"
  let split ← parts.isDir
  let paths ← if split then
      pure (((← parts.readDir).toList.map (·.path)).filter (·.extension == some "json")
        |>.mergeSort fun a b => !decide (b.toString < a.toString))
    else if ← target.pathExists then pure [target] else pure []
  let batches ← paths.mapM fun path => do
    let name := path.fileName.getD ""
    let .obj batch ← load path | throw (IO.userError s!"{name} needs an object keyed by question ID")
    return (name, batch.toList)
  let given ← IO.ofExcept (gathered [] batches)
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
  | ["receipts", run] => guarded (receipts run true)
  | ["command-receipts", run] => guarded (receipts run false)
  | _ => do
    IO.eprintln "usage: flow orchestrator stop | answers RUN [STEM] | receipts RUN | command-receipts RUN"
    return 2

end OpenMath.Orchestrator
