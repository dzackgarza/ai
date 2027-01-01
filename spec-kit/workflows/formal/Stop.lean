import SocraticChecks
import StopRules

open Lean OpenMath.Wire Policy.Socratic
open System (FilePath)

namespace Stop

def strings (j : Json) (key : String) := (rows (get j key)).map text
def parsed (s : String) := (Json.parse s).toOption.getD .null
def clean (s : String) := s.trimAscii.toString

def render (r : Record) (token : String) : String := Id.run do
  let some form := r.question.form | return r.prompt
  let guide := match form.fields.head?.map (·.key) with
    | some "tasks" => "Use one line per task.\nTask: …"
    | some "actions" => "Use one line per action.\nAction: …"
    | some "needs" => "Repeat these three lines for each missing thing.\nItem: …\nKind: …\nNeed: …"
    | _ => "List the numbers separated by commas.\nItems: …"
  let empty := if r.question.allowNone then "\nIf none apply, write None." else ""
  return r.prompt ++ "\n\n" ++ guide ++ empty ++
    "\n\nPass the filled lines to this command on stdin. Read the full output and follow it now. " ++
    "Continue the same assignment. Do not announce submissions or end your turn between questions.\n" ++
    "~/.local/bin/submit-answer " ++ token

def number (s : String) : Except String Nat :=
  match (clean s).toNat? with
  | some n => .ok n
  | none => .error "Use the numbers beside the listed actions."

def labels := "Use the labels shown, with one answer per line."

def entry (q : Question) (input : String) : Except String Json := do
  let some form := q.form | throw "Follow the last instruction."
  let [spec] := form.fields | throw labels
  let wrap := fun (values : List Json) => Json.mkObj [(form.id, Json.mkObj [(spec.key, toJson values)])]
  if q.allowNone && (clean input).toLower == "none" then return wrap []
  let mut pairs := #[]
  for line in input.splitOn "\n" do
    if (clean line).isEmpty then continue
    let key :: rest := line.splitOn ":" | throw labels
    if rest.isEmpty then throw labels
    let value := clean (":".intercalate rest)
    if ["", "…", "..."].contains value then throw "Supply a concrete answer for each line."
    pairs := pairs.push ((clean key).toLower, value)
  if pairs.isEmpty then throw labels
  match spec.key with
  | "items" =>
    let [("items", list)] := pairs.toList | throw labels
    return wrap (← (list.splitOn ",").mapM fun s => return toJson (← number s))
  | "needs" =>
    let mut needs := #[]
    for i in [0:pairs.size:3] do
      let some ("item", n) := pairs[i]? | throw labels
      let some ("kind", k) := pairs[i+1]? | throw labels
      let some ("need", value) := pairs[i+2]? | throw labels
      let some kind := Input.ofNat? (← number k) | throw "Use a kind from 1 to 5."
      let _ := kind
      needs := needs.push (Json.mkObj [("item", toJson (← number n)), ("kind", toJson (← number k)),
        ("input", toJson value)])
    return wrap needs.toList
  | key =>
    unless pairs.all (fun p => p.1 ++ "s" == key) do throw labels
    return wrap (pairs.toList.map fun p => toJson p.2)

def sqlString (s : String) := "'" ++ s.replace "'" "''" ++ "'"

def query (db : FilePath) (sql : String) : IO (List Json) := do
  let proc ← IO.Process.spawn {
    cmd := "sqlite3", stdin := .piped, stdout := .piped, stderr := .null,
    args := #["-batch", "-bail", "-json", "-init", "/dev/null", "-cmd", ".timeout 5000", db.toString] }
  let (input, child) ← proc.takeStdin
  input.putStrLn (sql ++ ";")
  input.flush
  let out ← child.stdout.readToEnd
  unless (← child.wait) == 0 do throw (IO.userError "Session store unavailable")
  if out.isEmpty then return []
  return rows (← IO.ofExcept (Json.parse out))

def store : IO FilePath := do
  let state := (← IO.getEnv "XDG_STATE_HOME").getD ""
  let home := (← IO.getEnv "HOME").getD ""
  let root : FilePath := if state.isEmpty then home ++ "/.local/state" else state
  return root / "ai/stop/forms.sqlite"

def size (path : FilePath) : IO Nat := do
  if path.toString.isEmpty || !(← path.pathExists) then return 0
  return (← path.metadata).byteSize.toNat

def stale := "Use the command from the most recent question."

def start (db : FilePath) (event : Json) : IO String := do
  let some dir := db.parent | throw (IO.userError stale)
  unless ← dir.isDir do
    let _ ← IO.Process.run {cmd := "mkdir", args := #["-p", "-m", "700", "--", dir.toString]}
  let path := field event "transcript_path"
  let session := sqlString (field event "session_id")
  let offset ← size path
  let [row] ← query db ("CREATE TABLE IF NOT EXISTS exams (session TEXT PRIMARY KEY, token TEXT UNIQUE, " ++
    "transcript TEXT, offset INTEGER, history TEXT); INSERT OR REPLACE INTO exams VALUES (" ++
    s!"{session},lower(hex(randomblob(16))),{sqlString path},{offset},'[]') RETURNING token")
    | throw (IO.userError stale)
  return render {} (field row "token")

def history (row : Json) : IO (List Json) := do
  let value ← IO.ofExcept (Json.parse (field row "history"))
  return (← IO.ofExcept value.getArr?).toList

/-- The session token changes on every write. A late writer cannot update a newer question. -/
def advance (db : FilePath) (row : Json) (r : Record) (events : List Json) : IO String := do
  let offset ← if r.question == .execute && r.misses == 0 then size (field row "transcript")
    else pure ((get row "offset").getNat?.toOption.getD 0)
  let old := sqlString (field row "token")
  let data := sqlString (toJson events).compress
  let [next] ← query db ("UPDATE exams SET token=lower(hex(randomblob(16))), " ++
    s!"history={data}, offset={offset} WHERE token={old} RETURNING token")
    | throw (IO.userError stale)
  return render r (field next "token")

def retry (db : FilePath) (row : Json) (r : Record) (events : List Json) : IO String :=
  advance db row r.retry (events ++ [missed])

def submit (db : FilePath) (token input : String) : IO UInt32 := do
  let [row] ← query db s!"SELECT * FROM exams WHERE token={sqlString token}"
    | IO.eprintln stale; return 1
  let events ← history row
  let r ← IO.ofExcept (replay events)
  let answer := do
    let e ← entry r.question input
    let next ← r.add e
    pure (e, next)
  match answer with
  | .ok (e, next) =>
    IO.println (← advance db row next (events ++ [e]))
    return 0
  | .error reason =>
    let msg := if reason == "Select each listed number at most once" then
      "Use each listed number at most once." else reason
    IO.eprintln (msg ++ "\n\n" ++ (← retry db row r events))
    return 1


def content (v : Json) : String :=
  if let .str s := v then s else
    " ".intercalate ((rows v).filterMap fun part =>
      if ["text","input_text"].contains (field part "type") then some (field part "text") else none)

def human (s : String) : Bool :=
  let line := clean s
  !line.isEmpty && !(line.startsWith "<" || line.startsWith "# AGENTS.md instructions")

def transcript (path : String) (offset : Nat) : IO (List Json) := do
  if path.isEmpty || !(← FilePath.pathExists path) then return []
  let child ← IO.Process.spawn {
    cmd := "tail", args := #["-c", s!"+{offset+1}", "--", path],
    stdout := .piped, stderr := .null }
  let mut events := #[]
  repeat
    let line ← child.stdout.getLine
    if line.isEmpty then break
    let .ok e := Json.parse line | continue
    if !(flag e "isMeta" || flag e "isCompactSummary") then events := events.push e
  let _ ← child.wait
  return events.toList

/-- The owner's last request in the current turn, from the events of a transcript in their order.
    In a turn that a handler continued, the record of that handler lies inside the turn. -/
def request (events : List Json) (continued : Bool := false) : Text := Id.run do
  for e in events.reverse do
    let p := get e "payload"
    let t := field e "type"
    if (!continued && field e "subtype" == "stop_hook_summary") ||
        (t == "event_msg" && ["task_started","task_complete","turn_aborted"].contains (field p "type")) then break
    let item := if t == "response_item" then p else get e "message"
    let value := if t == "event_msg" && field p "type" == "user_message" then field p "message"
      else if field item "role" == "user" then content (get item "content") else ""
    if human value then return value.toList
  return []

def recent (path : String) : IO (List Json) := do
  transcript path ((← size path) - 262144)

def interruption := "[Request interrupted by user"

/-- The owner spoke into running work, and the turn that answers them calls no tool: the reply ends
    the turn with talk alone while the work that was running is still owed. Codex marks the
    interrupted turn with `turn_aborted`. Claude Code writes a line of its own before the request. -/
def resumes (events : List Json) : Bool := Id.run do
  let mut started := false
  for e in events.reverse do
    let t := field e "type"
    let kind := field (get e "payload") "type"
    let message := get (get e "message") "content"
    if !started then
      if t == "response_item" && ["function_call", "custom_tool_call"].contains kind then return false
      if t == "assistant" && (rows message).any (field · "type" == "tool_use") then return false
      if (t == "event_msg" && kind == "task_started") || (t == "user" && human (content message)) then
        started := true
    else if t == "event_msg" then
      if kind == "turn_aborted" then return true
      if ["task_complete", "task_started"].contains kind then return false
    else if t == "user" then return (clean (content message)).startsWith interruption
    else if t == "assistant" then return false
  return false

structure Activity where
  newRequest : Bool := false
  attempted : Bool := false
  calls : List String := []

def observe (a : Activity) (e : Json) : Activity :=
  let kind := field e "type"
  let id := field e "call_id"
  if kind == "message" && field e "role" == "user" && human (content (get e "content")) then
    { a with newRequest := true }
  else if ["function_call","custom_tool_call","tool_use"].contains kind then
    let name := if id.isEmpty then field e "id" else id
    if name.isEmpty || e.compress.contains "submit-answer" ||
        ["AskUserQuestion", "request_user_input", "request_user_input_async", "message_user"].contains (field e "name") then a
    else { a with calls := name :: a.calls }
  else if ["function_call_output","custom_tool_call_output","tool_result"].contains kind then
    { a with attempted := a.attempted || a.calls.contains (if id.isEmpty then field e "tool_use_id" else id) }
  else a

def activity (events : List Json) : Activity := events.foldl (fun a e =>
  match field e "type" with
  | "response_item" => observe a (get e "payload")
  | "user" | "assistant" =>
    let msg := get e "message"
    let first := observe a (msg.setObjVal! "type" "message")
    (rows (get msg "content")).foldl observe first
  | _ => a) {}

/-- The line of a reply that the phrase lists read as open work, as one action. -/
def openWork (rules : Rules) (reply : String) : String :=
  let lines := (reply.splitOn "\n").map clean |>.filter (!·.isEmpty)
  let line := (lines.find? fun l => (reading l.toList).any (·.starts rules false)).getD (lines.headD "")
  let kept := String.ofList ((line.toList.filter fun c => c.toNat ≥ 32 && c != '\u0085' && c != '\u2028' && c != '\u2029').take 300)
  "Finish what the reply reports as open: " ++ kept

def pending (db : FilePath) (rules : Rules) (event : Json) (receipt : Bool) : IO (Option String) := do
  unless ← db.pathExists do return none
  let session := sqlString (field event "session_id")
  let [row] ← query db s!"SELECT * FROM exams WHERE session={session}" | return none
  let token := field row "token"
  let active := flag event "stop_hook_active"
  if token.isEmpty then
    if active then return some ""
    discard (query db s!"DELETE FROM exams WHERE session={session}")
    return none
  let clear := query db s!"DELETE FROM exams WHERE token={sqlString token}"
  let events ← history row
  let path := field row "transcript"
  let valid := !path.isEmpty && path == field event "transcript_path" && (← FilePath.pathExists path)
  if !active && !valid then
    discard clear
    return none
  let r ← IO.ofExcept (replay events)
  let mut seen : Activity := {}
  if valid && (!active || r.question == .execute) then
    seen := activity (← transcript path ((get row "offset").getNat?.toOption.getD 0))
  if !active && seen.newRequest then
    discard clear
    return none
  match disposition r.question receipt seen.attempted with
  | .repeatPrompt => return some (← retry db row r events)
  | .reassess =>
    let e := json% {"attempt": {}}
    return some (← advance db row (← IO.ofExcept (r.add e)) (events ++ [e]))
  | .deliver =>
    let reply := clean (field event "last_assistant_message")
    let tail ← if valid then recent path else pure []
    let asked := request tail true
    if verdict rules reply.toList false false asked == .fire then
      let e := json% {"dispute": {"actions": [$(openWork rules reply)]}}
      return some (← advance db row (← IO.ofExcept (r.add e)) (events ++ [e]))
    discard (query db s!"UPDATE exams SET token=NULL WHERE token={sqlString token}")
    return some ""
  | .askUser => return some ""

/-- A question that the agent puts to the user through a tool of the harness. The questions decide
    it as they decide a stop: the call passes once they end in the request to ask the user. The empty
    text lets the call pass. -/
def gate (db : FilePath) (event : Json) : IO String := do
  let session := sqlString (field event "session_id")
  let found ← if ← db.pathExists then query db s!"SELECT * FROM exams WHERE session={session}" else pure []
  let [row] := found | start db event
  let token := field row "token"
  if token.isEmpty then return ← start db event
  let path := field row "transcript"
  if path != field event "transcript_path" then return ← start db event
  let seen := activity (← transcript path ((get row "offset").getNat?.toOption.getD 0))
  if seen.newRequest then return ← start db event
  let events ← history row
  let r ← IO.ofExcept (replay events)
  match r.question with
  | .owner =>
    discard (query db s!"DELETE FROM exams WHERE token={sqlString token}")
    return ""
  | .execute =>
    unless seen.attempted do return ← retry db row r events
    let e := json% {"attempt": {}}
    advance db row (← IO.ofExcept (r.add e)) (events ++ [e])
  | _ => retry db row r events

def feedback (db : FilePath) (rules : Rules) (event : Json) (unfinished : Bool) : IO String := do
  let message := field event "last_assistant_message"
  let active := flag event "stop_hook_active"
  if unfinished then
    if let some result ← pending db rules event (receipt rules message.toList) then return result
  let reply := clean message
  let reply := if reply.endsWith "</oai-mem-citation>" then
    clean ("\n<oai-mem-citation>".intercalate (reply.splitOn "\n<oai-mem-citation>").dropLast) else reply
  if (reading reply.toList).isNone then return ""
  let session := field event "session_id"
  if session.isEmpty || session.contains '/' then return ""
  let tmp : FilePath := (← IO.getEnv "TMPDIR").getD "/tmp"
  let matched := tmp / s!"stop-feedback-{session}.txt"
  let mut repeated := false
  if active && !rules.repeatPrompt.isEmpty && (← matched.pathExists) then
    let prior ← IO.FS.readFile matched
    IO.FS.removeFile matched
    repeated := prior == message
  let continued := active && !unfinished
  let events ← if continued then pure [] else recent (field event "transcript_path")
  let asked := request events active
  if unfinished && resumes events then return ← start db event
  match verdict rules reply.toList continued repeated asked with
  | .silent => return ""
  | .again => return rules.repeatPrompt
  | .fire =>
    IO.FS.writeFile matched message
    if unfinished then return ← start db event
    return rules.prompt

/-- The refusal of a tool call, which Claude Code and Codex read in the same form. -/
def refusal (prompt : String) : Json :=
  json% {"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny",
    "permissionDecisionReason": $("The question was not put to the user. Answer this first.\n\n" ++ prompt)}}

/-- The reply to the harness: Codex takes a decision, Claude Code takes added context. -/
def envelope (codex : Bool) (prompt : String) : Json :=
  if codex then Json.mkObj [("decision", toJson "block"), ("reason", toJson prompt)]
  else Json.mkObj [("hookSpecificOutput", Json.mkObj [
    ("hookEventName", toJson "Stop"), ("additionalContext", toJson prompt)])]

def run (args : List String) : IO UInt32 := do
  let input ← (← IO.getStdin).readToEnd
  let db ← store
  let name := args.head?.getD ""
  if name.length == 32 && name.toList.all (fun c => c.isDigit || "abcdef".contains c) then
    try return ← submit db name input
    catch _ =>
      IO.eprintln "Could not record the answer. Retry the latest question."
      return 1
  let unfinished := name.endsWith "unfinished-work.json"
  unless unfinished || name.endsWith "process-narration.json" do IO.eprintln stale; return 1
  let rules := if unfinished then unfinishedWork else processNarration
  let event ← IO.ofExcept (Json.parse input)
  if unfinished && args.contains "--ask" then
    let prompt ← try gate db event catch _ =>
      pure "Which exact decision requires the user's input? Continue any work you can do independently before asking again."
    unless prompt.isEmpty do IO.println (refusal prompt).compress
    return 0
  let prompt ← try feedback db rules event unfinished catch _ => pure rules.prompt
  unless prompt.isEmpty do
    IO.println (envelope (args.contains "--codex") prompt).compress
  return 0

/-! Cases of the parts that read JSON or build text. The build evaluates them. -/

def token := "0123456789abcdef0123456789abcdef"

#guard taskOnly (render {} token).toList
#guard ((render {} token).splitOn ("submit-answer " ++ token)).length == 2
#guard [processNarration.prompt, processNarration.repeatPrompt].all (·.startsWith "In your final reply,")
#guard envelope true "x" == json% {"decision": "block", "reason": "x"}
#guard envelope false "x" == json% {"hookSpecificOutput": {"hookEventName": "Stop", "additionalContext": "x"}}

/-- A request, then one event of the given kind. -/
def before (boundary : String) : Text :=
  request [json% {"type": "event_msg", "payload": {"type": "user_message", "message": "Did you fix the import?"}},
    json% {"type": "event_msg", "payload": {"type": $boundary}}]

#guard before "agent_message" == "Did you fix the import?".toList
#guard ["task_started", "task_complete", "turn_aborted"].all fun boundary => before boundary == []

def event (kind : String) : Json := json% {"type": "event_msg", "payload": {"type": $kind}}
def wrote (role text : String) : Json :=
  json% {"type": "response_item", "payload": {"type": "message", "role": $role, "content": [{"type": "input_text", "text": $text}]}}
def called : Json := json% {"type": "response_item", "payload": {"type": "custom_tool_call", "call_id": "c1", "name": "exec"}}

/-- Session 20101 on 1 January 2027 at 10:06 UTC, with the owner's words replaced by "x": the agent
    announced a run, the owner interrupted it with a question, and the reply ended the turn. -/
def interrupted_20101 (between : String) (tool : Bool) : List Json :=
  [event "task_started", wrote "user" "x", wrote "assistant" "I’ll verify AC power first, then run the single Fretwork case through the actual harness and check where the audio workers land. I’ll stop the run if they escape.",
    wrote "developer" "<turn_aborted>", event between, event "thread_settings_applied", event "task_started",
    wrote "user" "x"] ++ (if tool then [called] else []) ++
    [wrote "assistant" "No. I believe you. Checking the power supply was unnecessary after you explicitly told me."]

#guard resumes (interrupted_20101 "turn_aborted" false)
#guard !resumes (interrupted_20101 "task_complete" false)
#guard !resumes (interrupted_20101 "turn_aborted" true)

/-- The same turn as Claude Code records it. -/
def interrupted_claude (marker : String) (tool : Bool) : List Json :=
  [json% {"type": "assistant", "message": {"role": "assistant", "content": [{"type": "tool_use", "id": "t1", "name": "Bash"}]}},
    json% {"type": "user", "message": {"role": "user", "content": [{"type": "text", "text": $marker}]}},
    json% {"type": "user", "message": {"role": "user", "content": "x"}}] ++
    (if tool then [json% {"type": "assistant", "message": {"role": "assistant", "content": [{"type": "tool_use", "id": "t2", "name": "Bash"}]}},
      json% {"type": "user", "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "t2", "content": "ok"}]}}] else []) ++
    [json% {"type": "assistant", "message": {"role": "assistant", "content": [{"type": "text", "text": "No."}]}}]

#guard resumes (interrupted_claude "[Request interrupted by user]" false)
#guard resumes (interrupted_claude "[Request interrupted by user for tool use]" false)
#guard !resumes (interrupted_claude "x" false)
#guard !resumes (interrupted_claude "[Request interrupted by user]" true)
#guard (refusal "x").compress == "{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\",\"permissionDecision\":\"deny\",\"permissionDecisionReason\":\"The question was not put to the user. Answer this first.\\n\\nx\"}}"
#guard (openWork unfinishedWork "Done.\n\nThe harness isolation issue remains unresolved.") ==
  "Finish what the reply reports as open: The harness isolation issue remains unresolved."

def said (text : String) : Json :=
  json% {"type": "response_item",
    "payload": {"type": "message", "role": "user", "content": [{"type": "input_text", "text": $text}]}}

#guard request [said "Have you fixed the export yet?", said "Has upstream fixed the export yet?",
    said "<hook_prompt hook_run_id=\"stop:1\">Check</hook_prompt>"] ==
  "Has upstream fixed the export yet?".toList

#guard request [json% {"type": "user", "message": {"role": "user", "content": "Did you finish the import?"}},
    json% {"type": "user", "message": {"role": "user", "content": [{"type": "tool_result", "content": "OK"}]}}] ==
  "Did you finish the import?".toList

end Stop

def main : List String → IO UInt32 := Stop.run

