import StopRules

/-! The Stop program as the harness runs it: one process for each stop, with a store and a
    transcript on disk. Each case here runs the built program. What a reply, a turn or a request
    decides has theorems in `StopReplies`, `StopTurns` and `StopCases`; these cases show that the
    program keeps its records between stops and gives the harness the reply that it reads. -/

open Lean

namespace StopCheck

open Stop (taskOnly)

structure World where
  stop : String
  state : String
  hooks : String

structure Tally where
  cases : Nat := 0
  failed : Array String := #[]

abbrev Check := StateT Tally IO

def must (label : String) (ok : Bool) : Check Unit :=
  modify fun t => { cases := t.cases + 1, failed := if ok then t.failed else t.failed.push label }

def narration := "process-narration.json"
def unfinished := "unfinished-work.json"

def World.feed (w : World) (cmd : String) (args : Array String) (event : Json) : IO String := do
  let child ← IO.Process.spawn {
    cmd, args, stdin := .piped, stdout := .piped, stderr := .null,
    env := #[("TMPDIR", some w.state), ("XDG_STATE_HOME", some w.state)] }
  let (input, child) ← child.takeStdin
  input.putStr event.compress
  input.flush
  let output ← child.stdout.readToEnd
  unless (← child.wait) == 0 do throw (IO.userError s!"{cmd} failed on {args}.")
  return output

def World.call (w : World) (script session : String) (continued : Bool) (reply : String)
    (codex : Bool := false) (transcript : Option String := none) : IO String :=
  w.feed w.stop (#["hooks/" ++ script] ++ (if codex then #["--codex"] else #[]))
    (Json.mkObj ([("session_id", toJson session), ("stop_hook_active", toJson continued),
      ("last_assistant_message", toJson reply)] ++ (transcript.map fun p => [("transcript_path", toJson p)]).getD []))

def pick (output : String) (path : List String) : String :=
  match Json.parse output with
  | .ok j => ((path.foldl (fun j k => (j.getObjVal? k).toOption.getD .null) j).getStr?).toOption.getD ""
  | .error _ => ""

def reason (output : String) : String := pick output ["reason"]
def context (output : String) : String := pick output ["hookSpecificOutput", "additionalContext"]
def mentions (s x : String) : Bool := (s.splitOn x).length > 1
def task (s : String) : Bool := !s.isEmpty && taskOnly s.toList

def stoppedEarly : String :=
  "I stopped because I treated the end of my response as a valid work boundary. It was not.\n\nThere was no blocker, ambiguity, or unsafe next action. The next architecture task was clear. I substituted an incomplete status report for continued implementation."

def narrated : String :=
  "Yes. Dropping it.\n\nThe tensor interface work is committed and nothing is blocked. The lattice-uniqueness thread was mine to raise, not something you asked for — say the word if you want it picked up."

def first (script : String) : String := if script == narration then narrated else stoppedEarly

def both : String := "The regression remains unresolved. The commit is on main. Nothing outstanding."

/-- A reworded reply cannot clear the first question. -/
def rewording (w : World) : Check Unit := do
  let asked ← w.call unfinished "rewording" false stoppedEarly true
  must "the first stop asks" (mentions (reason asked) "submit-answer")
  let mut previous := (reason asked).splitOn "\n" |>.headD ""
  for (reply, n) in ["Done.", "Done.", "All clear.\n\n[answer]", "Paused at your request.",
      "All proofs verified.\n\n[math]"].zipIdx 1 do
    let out := reason (← w.call unfinished "rewording" true reply true)
    must s!"pending request after {n}" (mentions out "List every task" && mentions out "submit-answer")
    let lead := (out.splitOn "\n").headD ""
    must s!"new task guidance {n}" (task lead && lead != previous && !mentions lead "Correction ")
    previous := lead
    let db := System.FilePath.mk w.state / "ai" / "stop" / "forms.sqlite"
    let count ← IO.Process.run { cmd := "sqlite3", args := #[db.toString,
      "SELECT count(*) FROM exams, json_each(history) WHERE session='rewording' AND value='missed'"] }
    must s!"durable escalation {n}" (count.trimAscii.toString == toString n)

/-- Both handlers answer one reply in one session, each with its own text, on the first stop and the next. -/
def together (w : World) : Check Unit := do
  for continued in [false, true] do
    for script in [narration, unfinished] do
      let text := reason (← w.call script "together" continued both true)
      must s!"{script} names the task alone (continued: {continued})" (task text)
      must s!"{script} gives its own text (continued: {continued})"
        (if script == narration then text.startsWith "In your final reply," else mentions text "submit-answer")

/-- The first stop and the repeated stop each give a task and nothing else. -/
def taskAlone (w : World) : Check Unit := do
  for script in [narration, unfinished] do
    for continued in [false, true] do
      must s!"{script} (continued: {continued})" (task (reason (← w.call script ("alone-" ++ script) continued (first script) true)))

/-- Claude Code gets added context; Codex gets a decision. -/
def envelopes (w : World) : Check Unit := do
  for script in [narration, unfinished] do
    must s!"{script} adds context" (!(context (← w.call script ("context-" ++ script) false (first script))).isEmpty)
    must s!"{script} blocks" (pick (← w.call script ("block-" ++ script) false (first script) true) ["decision"] == "block")

/-- Narration cannot silence a newly reported failure. -/
def continued (w : World) : Check Unit := do
  must narration ((← w.call narration "continued" true narrated) == "")
  must "completed" ((← w.call unfinished "continued" true "Done.") == "")
  must "negated outstanding work" ((← w.call unfinished "continued" true
    "The stop-hook work is complete and installed for Claude and Codex. Nothing remains outstanding.") == "")
  must unfinished (mentions (context (← w.call unfinished "continued" true
    "The harness isolation issue remains unresolved.")) "submit-answer")

/-- The reply that started a handler, sent again, gets the repeat prompt once. -/
def repeated (w : World) : Check Unit := do
  discard (w.call unfinished "repeated" false stoppedEarly)
  must "the repeat prompt" (!(context (← w.call narration "repeated" true stoppedEarly)).isEmpty)
  must "then nothing" ((← w.call narration "repeated" true stoppedEarly) == "")

/-- A new reply after the prompt ends the turn. -/
def renewed (w : World) : Check Unit := do
  discard (w.call narration "action" false "I added the sync status, but the page at http://127.0.0.1:8780/ is broken until you reinstall the app. It now serves the new interface, while the installed app still runs the older service code that doesn't send the sync times, so the page throws an error.\n\nThe new service test passes, and so does the new interface test of the failed state, with screenshots checked at 1440 and 500 px wide.\n\nThe hook stops me from running the private `install` recipe, so please type `! just install`.")
  must "the user's action, restated" ((← w.call narration "action" true "Type `! just install` to install the app with the new service. Until then, the page at http://127.0.0.1:8780/ shows an error.") == "")
  for (session, reply) in [("done", "Done."), ("lattice", "The lattice has rank 3 and discriminant 8.")] do
    discard (w.call narration session false narrated)
    must reply ((← w.call narration session true reply) == "")

/-- A deferral starts the questions with or without the answer tag. -/
def deferrals (w : World) : Check Unit := do
  let replies := ["I stopped because I treated the end of my response as a valid work boundary. It was not.\n\nThere was no blocker, ambiguity, or unsafe next action. The next architecture task was clear. I substituted an incomplete status report for continued implementation.",
    "You’re right. I stopped too early.",
    "No. I wrote the examples. I did not provide the framework.",
    "I haven’t established that the other components were unnecessary.",
    "The original task is incomplete.",
    "The requested analysis is incomplete.",
    "No external blocker remains. I need to correct the migration defects.",
    "Agreed. I’m going to migrate the constructors.",
    "May I correct that wait condition and rerun the focused test?",
    "The check is still pending. I’ll proceed."]
  for (reply, i) in replies.zipIdx do
    for tag in ["", "\n\n[answer]"] do
      let output ← w.call unfinished s!"deferral-{i}-{tag.length}" false (reply ++ tag) true
      must s!"deferral {i}" (pick output ["decision"] == "block" && task (reason output))
  let escalation := "No formal010 unit is complete; none can start yet.\n\nThe whole feature is gated on T014. T014 uses the core recording release that ai-review-ci feature000 T009 publishes, and that release doesn't exist yet.\n\n- **Open question for Zack:** AGENTS.md says that for cas-dsl work, \"do not require a whole unrelated category, corpus sweep, tooling programme or release\". But tasks.md holds T001, the first mathematics, until QC T009, and QC T009 needs a natively built, instrumented Lean 4.37.0-rc2. The approved plan doesn't let an execution worker reorder tasks.\n\nNothing was committed."
  must "a question that a governing document decides" (task (context (← w.call unfinished "escalation" false escalation)))

/-- Chatter and hedging get the narration prompt. -/
def narrations (w : World) : Check Unit := do
  for (reply, i) in ["Understood. I collapsed two different requirements.",
    "You’re right to call that out.\n\n[answer]",
    "I expanded the assignment into a redesign. That exceeded your request. I’ve stopped.",
    "Yes. I reproduced the very failure I was documenting.\n\n[answer]"].zipIdx do
    let output ← w.call narration s!"chatter-{i}" false reply
    must s!"chatter {i}" (pick output ["hookSpecificOutput", "hookEventName"] == "Stop" && task (context output))
  for (reply, i) in ["The logs show when the import ran. They can’t establish how the delay arose.",
    "I have not established the cause of the delay.\n\n[answer]",
    "I haven't established which job caused the delay."].zipIdx do
    must s!"hedge {i}" (task (reason (← w.call narration s!"hedge-{i}" false reply true)))
  for tag in ["", "\n\n[answer]"] do
    let reply := "I have not established a single cause for every failed run." ++ tag
    must s!"no single cause {tag.length}" (pick (← w.call unfinished s!"cause-{tag.length}" false reply true) ["decision"] == "block")

def World.record (w : World) (name : String) (events : List Json) : IO String := do
  let path := w.state ++ "/" ++ name
  IO.FS.writeFile path ("\n".intercalate (events.map (·.compress)))
  return path

/-- A question from an earlier turn starts nothing. -/
def earlier (w : World) : Check Unit := do
  for (boundary, blocked) in [("agent_message", true), ("task_started", false), ("task_complete", false),
      ("turn_aborted", false)] do
    let path ← w.record "earlier.jsonl" [
      json% {"type": "event_msg", "payload": {"type": "user_message", "message": "Did you fix the import?"}},
      json% {"type": "event_msg", "payload": {"type": $boundary}}]
    let output ← w.call unfinished ("earlier-" ++ boundary) false "No.\n\n[answer]" false (some path)
    must boundary (!output.isEmpty == blocked)

def said (text : String) : Json :=
  json% {"type": "response_item",
    "payload": {"type": "message", "role": "user", "content": [{"type": "input_text", "text": $text}]}}

/-- The last request decides between a correction and a request for information. -/
def corrections (w : World) : Check Unit := do
  let rows := [
    ("Have you fixed the export yet?", "Has upstream fixed the export yet?", "No."),
    ("Did you document the outage?", "Does the log cover the outage?", "No. It does not document the cause."),
    ("You think a diagram proves this?", "What can a diagram prove?", "It cannot establish correctness."),
    ("What do you think the job is?", "What is the goal of this exercise?", "The goal is to restore the index.")]
  for ((complaint, question, answer), i) in rows.zipIdx do
    for (request, blocked) in [(complaint, true), (question, false)] do
      let path ← w.record "rollout.jsonl" [said complaint, said request,
        said "<hook_prompt hook_run_id=\"stop:1\">Check</hook_prompt>"]
      let output ← w.call unfinished s!"correction-{i}-{blocked}" false (answer ++ "\n\n[answer]") true (some path)
      must request (!output.isEmpty == blocked)

/-- The output of a tool in Claude Code's transcript does not replace the question. -/
def toolOutput (w : World) : Check Unit := do
  let path ← w.record "session.jsonl" [
    json% {"type": "user", "message": {"role": "user", "content": "Did you finish the import?"}},
    json% {"type": "user", "message": {"role": "user", "content": [{"type": "tool_result", "content": "OK"}]}}]
  let asked ← w.call unfinished "tool" false "No.\n\n[answer]" false (some path)
  must "the question is found" (task (context asked))
  let again := context (← w.call unfinished "tool" true "No.\n\n[answer]" false (some path))
  must "the question stays" (mentions again "Answer the question below" && mentions again "List every task")

def token (asked : String) : String := String.ofList (((asked.splitOn "submit-answer ").getD 1 "").toList.take 32)

/-- An answer to the question that `asked` holds, as the agent submits it. -/
def World.answer (w : World) (asked lines : String) : IO IO.Process.Output :=
  IO.Process.output {
    cmd := w.stop, args := #[token asked],
    env := #[("TMPDIR", some w.state), ("XDG_STATE_HOME", some w.state)] } (some lines)

def escalation (w : World) : Check Unit := do
  let path ← w.record "escalation.jsonl" [said "Repair the export."]
  let initial := reason (← w.call unfinished "escalation" false stoppedEarly true (some path))
  let first := reason (← w.call unfinished "escalation" true "Done." true (some path))
  must "first intervention" (mentions first "Answer the question below" && token first != token initial)
  let stale ← w.answer initial "Task: Unrelated."
  must "late submission cannot replace the request" (stale.exitCode != 0)
  let invalid ← w.answer first "None"
  must "invalid answer changes intervention" (invalid.exitCode != 0 &&
    !mentions invalid.stderr "Correction " && mentions invalid.stderr "Construct the first line")
  let third := reason (← w.call unfinished "escalation" true "Done." true (some path))
  must "next process recovers the count" (!mentions third "Correction " && mentions third "Stop drafting replies")
  let next ← w.answer third "Task: Repair the export."
  must "answer advances and clears the correction" (next.exitCode == 0 && mentions next.stdout "Repair the export." &&
    !mentions next.stdout "Stop drafting replies" && !mentions next.stdout "Correction ")
  let again := reason (← w.call unfinished "escalation" true "Done." true (some path))
  must "next question starts at one" (mentions again "Answer the question below" && mentions again "Repair the export.")

def unavailable (w : World) : Check Unit := do
  let isolated := { w with state := w.state ++ "/broken" }
  let dir := System.FilePath.mk isolated.state / "ai" / "stop"
  IO.FS.createDirAll dir
  IO.FS.writeFile (dir / "forms.sqlite") "invalid"
  let out ← isolated.feed w.stop #["hooks/" ++ unfinished, "--ask"] (json% {"session_id": "unavailable"})
  let message := pick out ["hookSpecificOutput", "permissionDecisionReason"]
  must "private refusal" (task message && !mentions message "could not be read" &&
    !mentions message "saved answers" && mentions message "Continue")
  must "a failed read cannot authorize referral" (pick out ["hookSpecificOutput", "permissionDecision"] == "deny")

def interrupted (w : World) : Check Unit := do
  let path ← w.record "interrupt.jsonl" [
    json% {"type": "event_msg", "payload": {"type": "turn_aborted"}},
    json% {"type": "event_msg", "payload": {"type": "task_started"}}, said "Why?"]
  must "interrupted" (mentions (reason (← w.call unfinished "interrupt" false
    "No. I believe you." true (some path))) "submit-answer")

def delivery (w : World) : Check Unit := do
  for (session, reply) in [("closed", "Done."), ("open", "The harness isolation issue remains unresolved.")] do
    let path ← w.record (session ++ ".jsonl") [said "Repair the harness."]
    let mut asked := reason (← w.call unfinished session false stoppedEarly true (some path))
    for lines in ["Task: Repair the harness.", "None", "None", "None", "None",
        "Task: Check isolation.", "None"] do
      let out ← w.answer asked lines
      must lines (out.exitCode == 0)
      asked := out.stdout
    must "ready to deliver" (mentions asked "Give the user the requested result")
    let out ← w.call unfinished session true reply true (some path)
    if session == "closed" then
      must "delivered" out.isEmpty
      must "no second exam" ((← w.call unfinished session true stoppedEarly true (some path)).isEmpty)
    else
      must "reopened" (mentions (reason out) "Complete the following work now." && mentions (reason out) reply)

def asking (w : World) : Check Unit := do
  let path ← w.record "ask.jsonl" [said "Repair the export."]
  let ask := w.feed w.stop #["hooks/" ++ unfinished, "--ask"]
    (json% {"session_id": "ask", "transcript_path": $path})
  let denied ← ask
  must "deny" (pick denied ["hookSpecificOutput", "permissionDecision"] == "deny")
  let prompt := pick denied ["hookSpecificOutput", "permissionDecisionReason"]
  must "denial escalates" (!(token prompt).isEmpty && mentions (← ask) "Answer the question below")
  let mut asked := context (← w.call unfinished "ask" false "Done." false (some path))
  must "stop retains question" (mentions asked "Construct the first line" && mentions asked "List every task")
  for lines in ["Task: Repair the export.", "None", "Items: 1", "None", "None"] do
    asked := (← w.answer asked lines).stdout
  let call := fun (name : String) => IO.FS.withFile path .append fun file => file.putStr ("\n" ++
    (json% {"type": "response_item", "payload": {"type": "function_call", "call_id": $name, "name": $name}}).compress ++ "\n" ++
    (json% {"type": "response_item", "payload": {"type": "function_call_output", "call_id": $name}}).compress ++ "\n")
  call "request_user_input"
  let retry ← ask
  must "denied question is not an attempt" (mentions retry "Complete the following work now." &&
    mentions retry "Start the first available action")
  call "shell"
  asked := pick (← ask) ["hookSpecificOutput", "permissionDecisionReason"]
  for lines in ["Items: 1", "None", "None", "Item: 1\nKind: 1\nNeed: The destination address.",
      "Action: Read the address book.", "None", "None", "None"] do
    let out ← w.answer asked lines
    must lines (out.exitCode == 0)
    asked := out.stdout
  must "missing input" (mentions asked "Ask the user for the following inputs.")
  must "allow once" ((← ask).isEmpty && !(← ask).isEmpty)

/-- A hold for the user that names a push is refused with the same question, and the push as its own
    entry is ordered. -/
def refusal (w : World) : Check Unit := do
  let path ← w.record "refusal.jsonl" [said "Repair the export."]
  let mut asked := reason (← w.call unfinished "refusal" false stoppedEarly true (some path))
  for lines in ["Task: Repair the export.", "None", "Items: 1", "None", "None"] do
    asked := (← w.answer asked lines).stdout
  must "the first pass ends in an order" (mentions asked "Complete the following work now.")
  IO.FS.withFile path .append fun file => file.putStr ("\n" ++ "\n".intercalate ([
    json% {"type": "response_item", "payload": {"type": "function_call", "call_id": "c1", "name": "shell"}},
    json% {"type": "response_item", "payload": {"type": "function_call_output", "call_id": "c1", "output": "ok"}}
    ].map (·.compress)) ++ "\n")
  asked := reason (← w.call unfinished "refusal" false "The export still fails." true (some path))
  for lines in ["Items: 1", "None", "None"] do
    asked := (← w.answer asked lines).stdout
  must "the next pass asks for the holds" (mentions asked "Which actions would you put on hold?")
  let refused ← w.answer asked "Item: 1\nKind: 2\nNeed: Whether to push the fix to main."
  must "the hold is refused" (refused.exitCode != 0 && mentions refused.stderr "its own entry of kind 5")
  must "the same question follows the refusal" (mentions refused.stderr "Which actions would you put on hold?" &&
    mentions refused.stderr "Answer the question below" && !(token refused.stderr).isEmpty)
  let ordered ← w.answer refused.stderr "Item: 1\nKind: 5\nNeed: Pushing the fix to main."
  must "the push as its own entry is ordered" (ordered.exitCode == 0 &&
    mentions ordered.stdout "The policy router decides these operations." && mentions ordered.stdout "Pushing the fix to main.")

/-- A session that loaded the Python command of a handler before the Lean program still reaches that handler. -/
def launchers (w : World) : Check Unit := do
  for (script, reply) in [("unfinished-work.py", stoppedEarly), ("process-narration.py", narrated)] do
    let output ← w.feed "python3" #[w.hooks ++ "/" ++ script, "--codex"]
      (json% {"session_id": $("launcher-" ++ script), "stop_hook_active": false, "last_assistant_message": $reply})
    must s!"{script} continues the turn" (pick output ["decision"] == "block")
    must s!"{script} gives the text of its handler" (if script == "unfinished-work.py"
      then mentions (reason output) "submit-answer" else (reason output).startsWith "In your final reply,")

/-- Registration replaces the Python command of a handler, keeps the commands of others and adds each
    handler once, also when it runs again. -/
def installer (w : World) : Check Unit := do
  let home ← IO.FS.createTempDir
  let other := "other stop"
  let group := fun (command : String) => json% {"matcher": "", "hooks": [{"type": "command", "command": $command}]}
  discard <| IO.Process.run { cmd := "ln", args := #["-s", w.hooks, (home / "alias").toString] }
  IO.FS.createDirAll (home / ".codex")
  IO.FS.writeFile (home / ".codex" / "hooks.json") (json% {"hooks": {"Stop":
    [$(group other), $(group s!"python3 {home / "alias"}/unfinished-work.py --codex")]}}).compress
  for _ in [1, 2] do
    discard <| IO.Process.run {
      cmd := "python3", args := #[w.hooks ++ "/install-just-privacy.py"], env := #[("HOME", some home.toString)] }
  let registered := (Json.parse (← IO.FS.readFile (home / ".codex" / "hooks.json"))).toOption.getD .null
  let groups := ((registered.getObjValD "hooks").getObjValD "Stop").getArr?.toOption.getD #[]
  let commands := groups.toList.map fun g =>
    (((g.getObjValD "hooks").getArr?.toOption.getD #[])[0]?.getD Json.null).getObjValD "command"
  for (file, matcher) in [(".claude/settings.json", "AskUserQuestion"),
      (".codex/hooks.json", "request_user_input|message_user")] do
    let data ← IO.FS.readFile (home / file)
    must file ((data.splitOn "--ask").length == 2 && mentions data matcher)
  IO.FS.removeDirAll home
  must "each handler is registered once, after the command of another program" (commands ==
    [other, s!"{w.stop} {w.hooks}/unfinished-work.json --codex", s!"{w.stop} {w.hooks}/process-narration.json --codex"].map Json.str)

def all : List (String × (World → Check Unit)) := [
  ("escalation", escalation), ("unavailable", unavailable),
  ("asking", asking), ("delivery", delivery), ("interrupted", interrupted),
  ("rewording", rewording), ("together", together), ("taskAlone", taskAlone), ("envelopes", envelopes),
  ("continued", continued), ("repeated", repeated), ("renewed", renewed), ("deferrals", deferrals),
  ("narrations", narrations), ("earlier", earlier), ("corrections", corrections), ("toolOutput", toolOutput),
  ("refusal", refusal), ("launchers", launchers), ("installer", installer)]

def run (stop : String) (only : Option String) : IO UInt32 := do
  let chosen := all.filter fun c => only.all (· == c.1)
  if chosen.isEmpty then
    IO.eprintln ("No such case. The cases: " ++ ", ".intercalate (all.map (·.1)))
    return 2
  let state ← IO.FS.createTempDir
  let stop := (← IO.FS.realPath stop).toString
  let root := (List.range 7).foldl (fun (p : System.FilePath) _ => p.parent.getD p) stop
  let w : World := { stop, state := state.toString, hooks := (root / "hooks").toString }
  let mut tally : Tally := {}
  for (name, body) in chosen do
    let (_, next) ← (body w).run { cases := tally.cases }
    for label in next.failed do IO.eprintln s!"FAILED {name}: {label}"
    tally := { cases := next.cases, failed := tally.failed ++ next.failed }
  IO.FS.removeDirAll state
  IO.println s!"{tally.cases} checks in {chosen.length} cases, {tally.failed.size} failed"
  return if tally.failed.isEmpty then 0 else 1

end StopCheck

def main (args : List String) : IO UInt32 :=
  match args with
  | [stop] => StopCheck.run stop none
  | [stop, only] => StopCheck.run stop (some only)
  | _ => do
    IO.eprintln "Give the path of the stop program, then at most one case."
    return 2
