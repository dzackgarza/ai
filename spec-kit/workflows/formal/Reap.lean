import Occurrence

open Lean

namespace OpenMath.Reap

open Wire Orchestrator Contract

def governing : List String :=
  ["AGENTS.md", "README.md", "CONTRIBUTING.md", "justfile", ".specify/memory/constitution.md"]

def unknownGap : String := "holder, run or persisted operation contract is unknown"

def legacyRoots : List String := ["ses_d87057280ffeX3NysMA50wKsMM", "ses_d86ada621ffeaIEjkiTTj5JilP"]

def model : String := "openmathos/moonshotai/kimi-k3.1-pro"

def sessionRecord : Schema :=
  .record "SessionRecord" false [need "id" session, preset "parentID" (.optional session) .null,
    preset "title" (.optional string) .null, preset "agent" (.optional string) .null,
    preset "location" (.optional (.record "SessionLocation" false [need "directory" string])) .null,
    need "time" (.record "SessionTime" false [need "created" whole, need "updated" whole,
      preset "busy" (.optional whole) .null, preset "idle" (.optional whole) .null,
      preset "archived" (.optional whole) .null])]

def activeTurns : Schema :=
  .refine (.map (.record "ActiveTurn" false [need "type" (among ["running"])])) fun turns =>
    match turns with
    | .obj fields =>
      if fields.toList.all fun (key, _) => (check session (.str key)).toOption.isSome then none
      else some "An active turn needs a session identifier"
    | _ => none

def automationRecord : Schema :=
  .record "AutomationRecord" false [need "id" string, need "sessionID" session, need "status" string]

def mutationRecord : Schema :=
  .record "MutationReceipt" false [preset "interrupted" (.optional .flag) .null, preset "id" (.optional string) .null]

def messageRecord : Schema :=
  .record "SessionMessage" false [need "id" string,
    need "content" (.list (.record "MessagePart" false [need "type" string, preset "name" (.optional string) .null,
      preset "state" (.optional (.record "ToolPartState" false [preset "status" (.optional string) .null,
        preset "input" (.optional (.record "ToolPartInput" false [preset "command" (.optional string) .null,
          preset "path" (.optional string) .null])) .null,
        preset "metadata" (.optional (.record "ToolPartMetadata" false [preset "shellID" (.optional string) .null])) .null])) .null])),
    preset "time" (.optional (.record "MessageTime" false [need "created" whole])) .null]

def assignRecord : Schema :=
  .record "AssignResult" false [need "command" (.optional string), need "base_sha" string,
    need "skipped" (.map (.list string))]

def lineageRecord : Schema :=
  .record "LegacyLineage" true [need "root" session, need "descendants" (.list session),
    need "unfinished_automations" (.list string),
    need "assignments" (.list (.record "LegacyAssignment" true [need "session_id" session, need "run" string,
      need "checkout" string]))]

def inventoryRecord : Schema :=
  .refine (.record "LegacyInventory" true [need "roots" (.list session), need "lineages" (.list lineageRecord),
    need "unowned_edits" (.list string), need "preserved_sessions" (.list session),
    need "preserved_active_sessions" (.list session),
    preset "absent_roots" (.list (.record "AbsentLegacyRoot" true [need "root" session,
      preset "disposition" (among ["already-absent"]) "already-absent",
      preset "evidence" (among ["absent-from-session-list"]) "absent-from-session-list"])) (.arr #[])]) fun record =>
    if (rows (get record "roots")).length != 2 || (rows (get record "lineages")).length != 2 then
      some "A legacy inventory needs two roots and two lineages"
    else none

def has (record : Json) (key : String) : Bool := (record.getObjVal? key).toOption.isSome

def names (values : Json) : List String := (rows values).map text

def nibble (c : Char) : Option Nat :=
  if c.isDigit then some (c.toNat - 48)
  else if 'a' ≤ c && c ≤ 'f' then some (c.toNat - 87)
  else if 'A' ≤ c && c ≤ 'F' then some (c.toNat - 55)
  else none

partial def unquote (chars : List Char) (out : ByteArray) : ByteArray :=
  match chars with
  | '%' :: high :: low :: rest =>
    match nibble high, nibble low with
    | some left, some right => unquote rest (out.push (UInt8.ofNat (16 * left + right)))
    | _, _ => unquote (high :: low :: rest) (out.push 37)
  | c :: rest => unquote rest (out ++ c.toString.toUTF8)
  | [] => out

def decoded (value : String) : String := String.fromUTF8! (unquote value.toList .empty)

def quote (value : String) : String :=
  value.toUTF8.foldl (fun out byte =>
    let c := Char.ofNat byte.toNat
    if byte < 128 && (c.isAlphanum || "_.-~".contains c) then out.push c
    else ((out.push '%').push ("0123456789ABCDEF".toList.getD (byte.toNat / 16) '0')).push
      ("0123456789ABCDEF".toList.getD (byte.toNat % 16) '0')) ""

structure Address where
  scheme : String
  host : String
  port : Option Nat
  user : Option String
  secret : Option String
  path : String

def address (url : String) : Option Address := do
  let parts := url.splitOn "://"
  guard (parts.length ≥ 2)
  let tail := "://".intercalate (parts.drop 1)
  let authority := String.ofList (tail.toList.takeWhile fun c => c != '/' && c != '?' && c != '#')
  let path := String.ofList ((tail.toList.drop authority.length).takeWhile fun c => c != '?' && c != '#')
  let pieces := authority.splitOn "@"
  let place := pieces.getLastD ""
  let login := if pieces.length > 1 then ("@".intercalate pieces.dropLast).splitOn ":" else []
  let inner := String.ofList ((place.toList.drop 1).takeWhile (· != ']'))
  let cut := place.splitOn ":"
  let host := if place.startsWith "[" then inner else cut.headD ""
  let rest := if place.startsWith "[" then String.ofList (place.toList.drop (inner.length + 3))
    else ":".intercalate (cut.drop 1)
  let port ← if rest.isEmpty then pure none else rest.toNat?.map some
  guard (!host.isEmpty)
  return { scheme := (parts.headD "").toLower, host := host.toLower, port, path,
           user := (login.head?.filter (!·.isEmpty)).map decoded,
           secret := if login.length > 1 then
             (some (decoded (":".intercalate (login.drop 1)))).filter (!·.isEmpty) else none }

structure Client where
  base : String
  login : Option String

def serviceRecord : IO (Option String × Option String) := do
  let file : System.FilePath := ((← IO.getEnv "HOME").getD "") ++ "/.local/state/opencode/service.json"
  if !(← file.pathExists) then return (none, none)
  let record ← (load file).toBaseIO
  match record with
  | .ok (.obj fields) =>
    let pick := fun (key : String) =>
      match get (.obj fields) key with
      | .str value => if value.isEmpty then none else some value
      | _ => none
    return (pick "url", pick "password")
  | .ok _ => throw (IO.userError s!"OpenCode service record at {file} does not have the expected shape")
  | .error error => throw (IO.userError s!"Cannot read OpenCode service record at {file}: {error}")

def connect (url : String) : IO Client := do
  let some place := address url | throw (IO.userError s!"Invalid server URL: {(Json.str url).compress}")
  if !["http", "https"].contains place.scheme then
    throw (IO.userError s!"Invalid server URL: {(Json.str url).compress}")
  let origin := fun (a : Address) => (a.scheme, a.host, a.port)
  let netloc := (if place.host.contains ':' then "[" ++ place.host ++ "]" else place.host)
    ++ (match place.port with
      | some port => s!":{port}"
      | none => "")
  let base := place.scheme ++ "://" ++ netloc
    ++ String.ofList (place.path.toList.reverse.dropWhile (· == '/')).reverse
  let mut secret := place.secret
  if secret.isNone then
    secret := (← IO.getEnv "OPENCODE_SERVER_PASSWORD").filter (!·.isEmpty)
  if secret.isNone then
    let (serviceUrl, servicePassword) ← serviceRecord
    if let (some other, some word) := (serviceUrl.bind address, servicePassword) then
      if origin other == origin place then secret := some word
  return { base, login := secret.map fun word => place.user.getD "opencode" ++ ":" ++ word }

def request (client : Client) (method path : String) (body : Option String := none) : IO String := do
  let sent := match body with
    | some content => #["-H", "Content-Type: application/json", "--data-binary", content]
    | none => #[]
  let args := #["-sS", "-m", "30", "-K", "-", "-X", method, "-H", "Accept: application/json", "-o", "-",
    "-w", "\n%{http_code}"] ++ sent ++ #[client.base ++ path]
  let child ← IO.Process.spawn { cmd := "curl", args, stdin := .piped, stdout := .piped, stderr := .piped }
  let (input, child) ← child.takeStdin
  if let some login := client.login then
    input.putStr ("user = \"" ++ (login.replace "\\" "\\\\").replace "\"" "\\\"" ++ "\"\n")
  input.flush
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let problem ← child.stderr.readToEnd
  let code ← child.wait
  let reply ← IO.ofExcept out.get
  if code != 0 then throw (IO.userError s!"{method} {path} failed: {strip problem}")
  let lines := reply.splitOn "\n"
  let status := (lines.getLastD "").toNat?.getD 0
  if status < 200 || status ≥ 300 then throw (IO.userError s!"{method} {path} failed with HTTP {status}")
  return "\n".intercalate lines.dropLast

def fetch (client : Client) (schema : Schema) (method path : String) (body : Option String := none) :
    IO Json := do
  let reply ← request client method path body
  match (Json.parse reply).bind (check (.record "Envelope" false [need "data" schema])) with
  | .ok value => return get value "data"
  | .error _ => throw (IO.userError s!"{method} {path} returned malformed data")

def sessionList (client : Client) : IO (List Json) := do
  return rows (← fetch client (.list sessionRecord) "GET" "/api/session")

def sessionOf (client : Client) (id : String) : IO Json := do
  let path := "/api/session/" ++ quote id
  let record ← fetch client sessionRecord "GET" path
  if get record "id" != .str id then throw (IO.userError s!"GET {path} returned a different session")
  return record

def activeNow (client : Client) : IO Json := fetch client activeTurns "GET" "/api/session/active"

def automationsNow (client : Client) : IO (List Json) := do
  return rows (← fetch client (.list automationRecord) "GET" "/api/experimental/automation")

def deleteAutomation (client : Client) (id : String) : IO Unit := do
  discard <| fetch client mutationRecord "DELETE" ("/api/experimental/automation/" ++ quote id)

def archive (client : Client) (id : String) : IO Unit := do
  let path := "/api/session/" ++ quote id
  discard <| request client "PATCH" path (some "{\"archived\": true}")
  if get (get (← sessionOf client id) "time") "archived" == .null then
    throw (IO.userError s!"PATCH {path} did not confirm archival")

def interrupt (client : Client) (id : String) : IO Unit := do
  let path := "/api/session/" ++ quote id ++ "/interrupt"
  if get (← fetch client mutationRecord "POST" path) "interrupted" != .bool true then
    throw (IO.userError s!"POST {path} did not confirm interruption")

partial def descends (find : String → Option Json) (roots : List String) (parent : Json) (seen : List String) :
    Bool :=
  match parent with
  | .str id =>
    if roots.contains id then true
    else if seen.contains id then false
    else match find id with
      | some record => descends find roots (get record "parentID") (id :: seen)
      | none => false
  | _ => false

def finder (records : List Json) (id : String) : Option Json :=
  records.find? fun record => get record "id" == .str id

def holders (checkout : String) : IO (List (String × System.FilePath)) := do
  let root : System.FilePath := checkout ++ "/.specify/workflows/runs"
  if !(← root.isDir) then return []
  let entries := (← root.readDir).toList.map (·.path)
  let ordered := (entries.toArray.qsort fun left right => left.toString < right.toString).toList
  let mut found := []
  for directory in ordered do
    let mark := directory / "holder"
    if !(← directory.isDir) || !(← mark.pathExists) || (← mark.isDir) then continue
    let holder := strip (← IO.FS.readFile mark)
    if (check session (.str holder)).toOption.isSome then found := found ++ [(holder, directory)]
  return found

def under (path stem : String) : Bool :=
  let base := String.ofList (stem.toList.reverse.dropWhile (· == '/')).reverse
  path == base || path.startsWith (base ++ "/")

def assignedTo (path : String) (assigned : List String) : Bool :=
  assigned.any fun candidate =>
    let whole := if candidate.endsWith "/**" then String.ofList (candidate.toList.take (candidate.length - 3))
      else String.ofList (((candidate.splitOn "*").headD "").toList.reverse.dropWhile (· == '/')).reverse
    !whole.isEmpty && under path whole

partial def split (chars : List Char) (mode : Char) (word : Option String) (out : List String) :
    Option (List String) :=
  let grown := fun (c : Char) => some ((word.getD "").push c)
  let closed := match word with
    | some finished => out ++ [finished]
    | none => out
  match chars with
  | [] => if mode == ' ' then some closed else none
  | c :: rest =>
    if mode == '\'' then
      if c == '\'' then split rest ' ' word out else split rest mode (grown c) out
    else if mode == '"' then
      if c == '"' then split rest ' ' word out
      else if c == '\\' then
        match rest with
        | next :: more =>
          if next == '"' || next == '\\' then split more mode (grown next) out
          else split rest mode (grown c) out
        | [] => none
      else split rest mode (grown c) out
    else if c == '\\' then
      match rest with
      | next :: more => split more mode (grown next) out
      | [] => none
    else if c == '\'' || c == '"' then split rest c (some (word.getD "")) out
    else if " \t\r\n".contains c then split rest mode none closed
    else split rest mode (grown c) out

def shown (value : String) : String :=
  let double := value.contains '\'' && !value.contains '"'
  let inner := ((value.replace "\\" "\\\\").replace "\n" "\\n").replace "\t" "\\t"
  if double then "\"" ++ inner ++ "\"" else "'" ++ inner.replace "'" "\\'" ++ "'"

def words (command : String) : Except String (List String) :=
  match split command.toList ' ' none [] with
  | some parts => .ok parts
  | none => .error s!"Malformed shell command in session messages: {shown command}"

def watch (messages : List Json) (order : Json) (holder state : String) :
    Except String (Json × Json × Option String) := do
  let surface := text (get order "owner_surface")
  let assigned := names (get order "assigned_paths")
  let advance := get order "advance"
  let mut tree := false
  let mut read := false
  let mut inspected := false
  let mut writes : Nat := 0
  let mut repeated := false
  let mut written := false
  let mut attempted := Json.null
  let mut link : Option String := none
  let mut result := Json.null
  for message in messages do
    for part in rows (get message "content") do
      if get part "type" != .str "tool" then continue
      let progress := get part "state"
      if progress == .null then throw "A tool message part has no state"
      let argv ← match get (get progress "input") "command" with
        | .str command => pure ((words command).toOption.getD [])
        | _ => pure []
      let tool := text (get part "name")
      let moves := tool == "shell" && argv.length ≥ 2 && argv.head? == some "speckit-flow"
        && ["advance", "resume"].contains (argv.getD 1 "")
      if written && !moves then repeated := true
      if tool == "shell" && argv.head? == some "tree" then tree := true
      if let .str path := get (get progress "input") "path" then
        if tool == "read" then
          if governing.contains path then read := true
          if under path surface then inspected := true
        if tool == "edit" || tool == "write" then
          if assignedTo path assigned then writes := writes + 1 else repeated := true
          written := true
      if moves then
        let forward := argv.getD 1 "" == "advance"
        if forward && argv.length < 4 then throw "An advance attempt is missing its run or occurrence"
        if argv.length < 3 then throw "A resume attempt is missing its run"
        let run ← check runId (.str (argv.getD 2 ""))
        let place ← if forward then check occurrence (.str (argv.getD 3 "")) else pure (get order "occurrence")
        let operation ← check command (Json.mkObj [("argv", toJson argv),
          ("expected_result", get advance "expected_result"), ("result_log", get advance "result_log"),
          ("bound", get advance "bound")])
        attempted := Json.mkObj [("session_id", .str holder), ("run", run), ("occurrence", place),
          ("operation", operation)]
        link := match get (get progress "metadata") "shellID" with
          | .str shell => some shell
          | _ => none
        if get progress "status" == .str "completed" then result := get advance "result_log"
  let turn := Json.mkObj [("state", .str state), ("orientation_complete", tree && read),
    ("owner_surface_inspected", inspected), ("scoped_writes_used", writes),
    ("advance_attempted", attempted != .null), ("repeated_or_unrelated_activity", repeated), ("result", result)]
  return (turn, attempted, link)

def gap (id reason : String) : Json :=
  Json.mkObj [("kind", "investigate"), ("session_id", .str id), ("ownership_gap", .str reason)]

/-- The job that runs the attempt: the one whose id the attempt names. Another job of the session, such as a
watcher, says nothing about the time that the attempt has used. -/
def running (link : Option String) (jobs : List Json) : Option Json :=
  link.bind fun shell => jobs.find? fun job => get job "id" == .str shell

def judge (client : Client) (checkout : String) (active : Json) (jobs : List Json) (now : Int)
    (record : Json) (directories : List System.FilePath) : IO Json := do
  let id := text (get record "id")
  let [directory] := directories | return gap id unknownGap
  let holder ← sessionOf client id
  if get (get holder "location") "directory" != .str checkout then return gap id unknownGap
  let .ok saved ← (Occurrence.kept (directory / "operation-contract.json")).toBaseIO
    | return gap id unknownGap
  let order := get saved "contract"
  if get order "holder" != .str id || get order "run" != .str (directory.fileName.getD "")
      || get order "checkout" != .str checkout then
    return gap id "persisted operation contract differs from the holder, run or checkout"
  let messages := rows (← fetch client (.list messageRecord) "GET" ("/api/session/" ++ quote id ++ "/message"))
  let state := if has active id then "running"
    else if get (get record "time") "idle" != .null then "idle" else "ended"
  let (turn, attempted, link) ← IO.ofExcept (watch messages order id state)
  let candidates := jobs.filter fun job => get job "sessionID" == .str id || get job "childSessionID" == .str id
  let chosen := running link candidates
  let elapsed : Json := match chosen.map fun job => get (get job "time") "started" with
    | some (.num started) => toJson ((now - started.mantissa).fdiv 1000)
    | _ => .null
  let seen ← IO.ofExcept (check persistedObservation (Json.mkObj [("persisted", saved), ("holder", .str id),
    ("parent", get record "parentID"), ("turn", turn), ("attempted", attempted), ("job", chosen.getD .null),
    ("elapsed_seconds", elapsed)]))
  let decision := Occurrence.persistedDecision seen
  if get decision "kind" == .str "preserve-unknown-owner" then return gap id (text (get decision "ownership_gap"))
  if get decision "kind" == .str "reclaim-exhausted" then
    return Json.mkObj [("kind", "recovered"), ("session_id", .str id), ("decision", decision)]
  return Json.mkObj [("kind", "preserved"), ("session_id", .str id), ("decision", decision)]

/-- The time that `date +%s%3N` printed, in milliseconds. -/
def stamp (output : String) : Except String Int :=
  match (strip output).toInt? with
  | some milliseconds => .ok milliseconds
  | none => .error s!"date +%s%3N printed {repr output}. The time in milliseconds is needed, as GNU date prints it."

def clock : IO Int := do
  let out ← IO.Process.output { cmd := "date", args := #["+%s%3N"] }
  return (← IO.ofExcept (stamp out.stdout))

def reap (client : Client) (repository checkout : String) : IO Json := do
  let known ← sessionList client
  let active ← activeNow client
  let jobs := rows (← fetch client (.list jobRecord) "GET" "/api/experimental/job")
  let automations ← automationsNow client
  let now ← clock
  let title := s!"Repository issue cycle: {repository}"
  let roots := (known.filter fun record => get record "title" == .str title
    && get record "agent" == .str "orchestrator"
    && get (get record "location") "directory" == .str checkout).map fun record => text (get record "id")
  let bindings ← holders checkout
  let mut results : List Json := []
  for record in known do
    let id := text (get record "id")
    if roots.contains id || !descends (finder known) roots (get record "parentID") [] then continue
    results := results ++ [← judge client checkout active jobs now record
      ((bindings.filter (·.1 == id)).map (·.2))]
  let mut final : List Json := []
  for result in results do
    if get result "kind" != .str "recovered" then
      final := final ++ [result]
      continue
    let id := text (get result "session_id")
    let decision := get result "decision"
    let mut deleted : Array Json := #[]
    for automation in automations do
      if get automation "sessionID" == .str id && get automation "status" != .str "done" then
        deleteAutomation client (text (get automation "id"))
        deleted := deleted.push (get automation "id")
    let live ← activeNow client
    let stop := get decision "interrupt_live_turn" == .bool true && get (get live id) "type" == .str "running"
    if stop then interrupt client id
    let run := text (get (get decision "recovery") "run")
    let again := if get (get decision "recovery") "kind" == .str "next" then
      ["speckit-flow", "next", run, "--holder", "<NEW_CHILD_ID>"] else ["speckit-flow", "resume", run]
    final := final ++ [Json.mkObj [("kind", "recovered"), ("session_id", .str id), ("decision", decision),
      ("deleted_automations", .arr deleted), ("interrupted", stop), ("recovery_command", toJson again)]]
  return Json.mkObj [("results", .arr final.toArray)]

def run (argv : List String) (cwd : String) (limit : Option Nat := some 300) : IO String := do
  let full := match limit with
    | some seconds => ["timeout", toString seconds] ++ argv
    | none => argv
  let out ← IO.Process.output { cmd := full.headD "", args := (full.drop 1).toArray, cwd := some cwd, env := #[("GIT_INDEX_FILE", none), ("SPECKIT_GIT_RUN", none), ("SPECKIT_GIT_STEP", none), ("SPECKIT_COMMIT_MESSAGE_FILE", none)] }
  if limit.isSome && out.exitCode == 124 then throw (IO.userError s!"{argv.headD ""} timed out")
  if out.exitCode != 0 then
    throw (IO.userError s!"{argv.headD ""} failed with exit {out.exitCode}: {strip out.stderr}")
  return out.stdout

def spawnRoot (opencode repository checkout prompt : String) : IO Unit := do
  discard <| run [opencode, "run", "--agent", "orchestrator", "--model", model, "--archived", "--title",
    s!"Repository issue cycle: {repository}", prompt] checkout none

def actionable (reasons : List String) : Bool :=
  !(reasons.head? == some "Feature has an active writer")
    && !(!reasons.isEmpty && reasons.all fun reason => reason == "No unfinished unit" || reason.endsWith " unavailable")

def paused (reasons : List String) : Bool :=
  !(reasons.head? == some "Feature has an active writer")
    && !reasons.isEmpty && reasons.all fun reason => reason == "No unfinished unit" || reason.endsWith " unavailable"

theorem paused_not_actionable {reasons : List String} (held : paused reasons = true) :
    actionable reasons = false := by
  simp only [paused, Bool.and_eq_true] at held
  simp [actionable, held.1.2, held.2]

def wakeReport (kind repository : String) (selected : Json) (argv : List String) (skipped : List Json)
    (action preserved : List String) (created : Bool) : Json :=
  Json.mkObj [("kind", .str kind), ("repository", .str repository), ("assignment_command", selected),
    ("assignment_argv", toJson argv), ("skipped", .arr skipped.toArray), ("native_action", toJson action),
    ("preserved_sessions", toJson preserved), ("created_session", created), ("created_native_run", false),
    ("successful_empty", false)]

def wakeLocked (client : Client) (repository checkout flow opencode : String) : IO Json := do
  let report ← reap client repository checkout
  let reply ← run [flow, "assign", repository] checkout
  let assign ← match (Json.parse reply).bind (check assignRecord) with
    | .ok value => pure value
    | .error _ => throw (IO.userError "speckit-flow assign returned malformed data")
  let waiting : List (String × List String) := match get assign "skipped" with
    | .obj fields => fields.toList.map fun (key, reasons) => (key, names reasons)
    | _ => []
  let skipped ← waiting.mapM fun (key, reasons) => do
    return Json.mkObj [("issue", ← IO.ofExcept (check issue (.str key))), ("reasons", toJson reasons)]
  let results := rows (get report "results")
  let preserved := (results.filter fun result => get result "kind" == .str "preserved").map fun result =>
    text (get result "session_id")
  let recovered := results.filter fun result => get result "kind" == .str "recovered"
  let recoveries := recovered.map fun result => " ".intercalate (names (get result "recovery_command"))
  if let .str given := get assign "command" then
    let argv ← IO.ofExcept (words given)
    if argv.isEmpty then throw (IO.userError "speckit-flow assign returned an empty command")
    spawnRoot opencode repository checkout (s!"Advance the exact native assignment returned by speckit-flow assign for {repository}. "
      ++ "Work and run CLI commands from the initialized owner checkout. "
      ++ "Read AGENTS.md in full before acting. "
      ++ "Execute exactly this returned argument vector without changing it, "
      ++ s!"adding only --holder CHILD_SESSION_ID where the returned delegation uses a holder: {given}")
    return wakeReport "selected" repository (.str given) argv skipped [] preserved true
  if !preserved.isEmpty then
    return wakeReport "active-in-bound-inventory" repository .null [] skipped [] preserved false
  let open' := waiting.filter fun (_, reasons) => actionable reasons
  if !open'.isEmpty || !recovered.isEmpty then
    let action := (open'.map fun (key, reasons) => reasons.map fun reason => s!"{key}: {reason}").flatten ++ recoveries
    let prompt := s!"Advance the exact actionable skipped obligations returned by speckit-flow assign for {repository}. "
      ++ "Work and run CLI commands from the initialized owner checkout. "
      ++ "Read AGENTS.md in full before acting. "
      ++ "Take the concrete existing native recovery, prerequisite or dependency action for each recorded obligation "
      ++ s!"without inventing a task: {dumps (get assign "skipped")}"
      ++ (if recoveries.isEmpty then "" else " Recovery commands from reaping: " ++ "; ".intercalate recoveries)
    spawnRoot opencode repository checkout prompt
    return wakeReport "actionable-skipped" repository .null [] skipped action preserved true
  if waiting.any fun (_, reasons) => reasons.head? == some "Feature has an active writer" then
    return wakeReport "active-in-bound-inventory" repository .null [] skipped [] preserved false
  if waiting.any fun (_, reasons) => paused reasons then
    return wakeReport "owner-paused-inventory" repository .null [] skipped [] preserved false
  return wakeReport "empty-inventory" repository .null [] skipped [] preserved false

def wake (client : Client) (repository checkout : String) (lock : Option String) (flow opencode : String) :
    IO Json := do
  let some path := lock | wakeLocked client repository checkout flow opencode
  let handle ← (IO.FS.Handle.mk path .append).toBaseIO
  let .ok handle := handle | throw (IO.userError s!"Cannot lock {path}")
  if !(← handle.tryLock) then return wakeReport "flock-busy" repository .null [] [] [] [] false
  let report ← wakeLocked client repository checkout flow opencode
  handle.unlock
  return report

def inventoryAt (path : String) : IO Json := do
  let content ← (IO.FS.readFile path).toBaseIO
  let .ok content := content | throw (IO.userError s!"Cannot read legacy inventory {path}")
  let stock ← IO.ofExcept ((Json.parse content).bind (check inventoryRecord))
  if names (get stock "roots") != legacyRoots then
    throw (IO.userError "Legacy inventory roots differ from the exact legacy roots")
  return stock

def dirty (checkout : String) : IO (List String) := do
  let listing ← run ["git", "-C", checkout, "status", "--porcelain=v1", "--untracked-files=all"] checkout (some 60)
  return (listing.splitOn "\n").filterMap fun line =>
    if line.length < 4 then none
    else some (((String.ofList (line.toList.drop 3)).splitOn " -> ").getLastD "")

def assignedPaths (checkout run : String) : IO (List String) := do
  let saved ← (Occurrence.kept (checkout ++ "/.specify/workflows/runs/" ++ run ++ "/operation-contract.json")).toBaseIO
  match saved with
  | .ok value => return names (get (get value "contract") "assigned_paths")
  | .error _ => return []

def absent (stock : Json) : List String := (rows (get stock "absent_roots")).map fun record => text (get record "root")

def members (stock : Json) : List String :=
  names (get stock "roots") ++ ((rows (get stock "lineages")).map fun lineage => names (get lineage "descendants")).flatten

def inventory (client : Client) (checkout file : String) : IO Json := do
  let known ← sessionList client
  let active ← activeNow client
  let automations ← automationsNow client
  let mut missing : List Json := []
  for root in legacyRoots do
    if (finder known root).isSome then continue
    if known.any fun record => get record "parentID" == .str root then
      throw (IO.userError s!"Legacy root {root} is absent from the session inventory but live sessions still reference it as parent")
    if automations.any fun automation => get automation "sessionID" == .str root then
      throw (IO.userError s!"Legacy root {root} is absent from the session inventory but automations still reference it")
    missing := missing ++ [Json.mkObj [("root", .str root), ("disposition", "already-absent"),
      ("evidence", "absent-from-session-list")]]
  let bindings ← holders checkout
  let lineages := legacyRoots.map fun root =>
    let descendants := (known.filter fun record => get record "id" != .str root
      && descends (finder known) [root] (get record "parentID") []).map fun record => text (get record "id")
    let group := root :: descendants
    Json.mkObj [("root", .str root), ("descendants", toJson descendants),
      ("unfinished_automations", .arr ((automations.filter fun automation =>
        group.contains (text (get automation "sessionID")) && get automation "status" != .str "done").map
          (get · "id")).toArray),
      ("assignments", .arr ((descendants.filterMap fun descendant =>
        match bindings.filter (·.1 == descendant) with
        | [(_, directory)] => some (Json.mkObj [("session_id", .str descendant),
            ("run", .str (directory.fileName.getD "")), ("checkout", .str checkout)])
        | _ => none).toArray))]
  let all := legacyRoots ++ (lineages.map fun lineage => names (get lineage "descendants")).flatten
  let mut assigned : List String := []
  for lineage in lineages do
    for assignment in rows (get lineage "assignments") do
      assigned := assigned ++ (← assignedPaths checkout (text (get assignment "run")))
  let unowned := (((← dirty checkout).filter fun path => !assignedTo path assigned).toArray.qsort (· < ·)).toList
  let outside := known.filter fun record => !all.contains (text (get record "id"))
  let stock := Json.mkObj [("roots", toJson legacyRoots), ("lineages", .arr lineages.toArray),
    ("unowned_edits", toJson unowned),
    ("preserved_sessions", toJson ((outside.filter fun record =>
      get record "agent" == .str "interactive" || has active (text (get record "id"))).map fun record =>
        text (get record "id"))),
    ("preserved_active_sessions", toJson ((outside.filter fun record =>
      has active (text (get record "id"))).map fun record => text (get record "id"))),
    ("absent_roots", .arr missing.toArray)]
  if let some parent := (file : System.FilePath).parent then IO.FS.createDirAll parent
  IO.FS.writeFile file (stock.pretty ++ "\n")
  return stock

def stopDispatch (client : Client) (stock : Json) : IO Json := do
  let known ← sessionList client
  let present := (names (get stock "roots")).filter fun root =>
    !(absent stock).contains root && (finder known root).isSome
  let active ← activeNow client
  let mut interrupted : List String := []
  for root in present do
    if has active root && get (get (← activeNow client) root) "type" == .str "running" then
      interrupt client root
      interrupted := interrupted ++ [root]
  let mut deleted : List Json := []
  for automation in ← automationsNow client do
    if present.contains (text (get automation "sessionID")) && get automation "status" != .str "done" then
      deleteAutomation client (text (get automation "id"))
      deleted := deleted ++ [get automation "id"]
  return Json.mkObj [("roots", get stock "roots"), ("interrupted", toJson interrupted),
    ("deleted_automations", .arr deleted.toArray)]

def runStatus (checkout run : String) : IO Json := do
  let state ← (load (checkout ++ "/.specify/workflows/runs/" ++ run ++ "/state.json")).toBaseIO
  match state with
  | .ok value => return get value "status"
  | .error _ => return .null

partial def inherited (find : String → Option Json) (assignments : List Json) (record : Option Json)
    (seen : List String) : Option Json :=
  match record.map (get · "parentID") with
  | some (.str parent) =>
    if seen.contains parent then none
    else match assignments.find? fun assignment => get assignment "session_id" == .str parent with
      | some assignment => some assignment
      | none => inherited find assignments (find parent) (parent :: seen)
  | _ => none

def dispositions (stock : Json) (known : List Json) (checkout : String) : IO (List Json) := do
  let bindings ← holders checkout
  let assignments := ((rows (get stock "lineages")).map fun lineage => rows (get lineage "assignments")).flatten.reverse
  let mut found : List Json := []
  for descendant in ((rows (get stock "lineages")).map fun lineage => names (get lineage "descendants")).flatten do
    let own := assignments.find? fun assignment => get assignment "session_id" == .str descendant
    let entry := fun (kind detail : String) =>
      Json.mkObj [("session_id", .str descendant), ("disposition", .str kind), ("detail", .str detail)]
    let some assignment := own.orElse fun _ => inherited (finder known) assignments (finder known descendant) []
      | do found := found ++ [entry "unresolved" ""]
           continue
    let run := text (get assignment "run")
    let current := ((bindings.filter fun (_, directory) => directory.fileName == some run).map (·.1)).getLast?
    if current.isSome && current != some (text (get assignment "session_id")) then
      let holder := current.getD ""
      let live : Bool := match finder known holder with
        | some record => get (get record "time") "archived" == .null && !(members stock).contains holder
        | none => false
      found := found ++ [if live then entry "replacement-held" holder else entry "unresolved" run]
    else if (← runStatus checkout run) == .str "completed" then found := found ++ [entry "delivered" run]
    else found := found ++ [entry "unresolved" run]
  return found

def drivers (tmux checkout : String) (roots : List String) : IO (List String) := do
  let listing ← run [tmux, "list-sessions", "-F", "#{session_name}"] checkout (some 60)
  let mut found := []
  for line in listing.splitOn "\n" do
    let name := strip line
    if name.isEmpty then continue
    let started := strip (← run [tmux, "list-panes", "-t", name, "-F", "#{pane_start_command}"] checkout (some 60))
    let tokens ← IO.ofExcept (words started)
    if tokens.any fun token => roots.any fun root => token == root || token == "--session=" ++ root then
      found := found ++ [name]
  return found

def unresolved (found : List Json) (id : String) : Bool :=
  found.any fun item => get item "session_id" == .str id && get item "disposition" == .str "unresolved"

def blockers (stock : Json) (found automations : List Json) (missing : List String) : List String :=
  let stuck := ((rows (get stock "lineages")).filter fun lineage =>
    (names (get lineage "descendants")).any (unresolved found)).map fun lineage => text (get lineage "root")
  ((found.filter fun item => get item "disposition" == .str "unresolved").map fun item =>
      text (get item "session_id") ++ " has no delivered or replacement-held disposition")
    ++ ((automations.filter fun automation =>
        let owner := text (get automation "sessionID")
        get automation "status" != .str "done" && (members stock).contains owner
          && (stuck.contains owner || unresolved found owner)).map fun automation =>
      text (get automation "id") ++ " unfinished owned automation has no drain proof")
    ++ missing.map ("unowned edit missing: " ++ ·)

theorem resolved_unblocked (stock : Json) (automations : List Json) :
    blockers stock [] automations [] = [] := by
  simp [blockers, unresolved]

def retire (client : Client) (checkout : String) (stock : Json) (tmux : String) : IO (Json × UInt32) := do
  let known ← sessionList client
  let active ← activeNow client
  let automations ← automationsNow client
  let found ← dispositions stock known checkout
  let present ← dirty checkout
  let roots := names (get stock "roots")
  let held := blockers stock found automations ((names (get stock "unowned_edits")).filter (!present.contains ·))
    ++ (roots.filter (has active)).map (· ++ " is still active")
  let report := fun (decision : String) (deleted : List String) (archived stopped : List String) =>
    Json.mkObj [("decision", .str decision), ("dispositions", .arr found.toArray), ("blockers", toJson held),
      ("deleted_automations", toJson deleted), ("archived_roots", toJson archived),
      ("stopped_tmux_drivers", toJson stopped),
      ("accounted_unowned_edits", toJson (present.toArray.qsort (· < ·)).toList)]
  if !held.isEmpty then return (report "preserve-legacy-migration" [] [] [], 1)
  let live := roots.filter fun root => !(absent stock).contains root && (finder known root).isSome
  let stopped ← drivers tmux checkout live
  let open' := (automations.filter fun automation => get automation "status" != .str "done").map fun automation =>
    text (get automation "id")
  let mut deleted : List String := []
  for lineage in rows (get stock "lineages") do
    if !live.contains (text (get lineage "root")) then continue
    for id in names (get lineage "unfinished_automations") do
      if open'.contains id then
        deleteAutomation client id
        deleted := deleted ++ [id]
  for root in live do
    archive client root
  for name in stopped do
    discard <| run [tmux, "kill-session", "-t", name] checkout (some 60)
  return (report "retired" deleted live stopped, 0)

def migrated (client : Client) (checkout : String) (stock : Json) : IO (Json × UInt32) := do
  let known ← sessionList client
  let active ← activeNow client
  let automations ← automationsNow client
  let roots := names (get stock "roots")
  let settled := roots.all fun root =>
    !has active root && match finder known root with
      | some record => get (get record "time") "archived" != .null
      | none => (absent stock).contains root
        && !(known.any fun record => get record "parentID" == .str root)
        && !(automations.any fun automation => get automation "sessionID" == .str root)
  let unfinished := (automations.filter fun automation =>
    (members stock).contains (text (get automation "sessionID")) && get automation "status" != .str "done").length
  let found ← dispositions stock known checkout
  let returned := found.all fun item => get item "disposition" != .str "unresolved"
  let attended := (names (get stock "preserved_sessions")).all fun id => (finder known id).isSome
  let present ← dirty checkout
  let source := (names (get stock "unowned_edits")).all present.contains
  let decision := Occurrence.migration (Json.mkObj [("roots", get stock "roots"),
    ("old_roots_inactive_and_archived", settled), ("returns_consumed_or_replacements_live", returned),
    ("unfinished_owned_automations", unfinished), ("attended_unrelated_active_work_preserved", attended),
    ("source_preserved", source)])
  return (Json.mkObj [("decision", get decision "kind"), ("old_roots_inactive_and_archived", settled),
    ("unfinished_owned_automations", unfinished), ("returns_consumed_or_replacements_live", returned),
    ("attended_unrelated_active_work_preserved", attended), ("source_preserved", source),
    ("dispositions", .arr found.toArray)],
    if get decision "kind" == .str "enable-general-timer" then 0 else 1)

def operations : List String :=
  ["reap", "wake", "inventory-legacy", "stop-dispatch-legacy", "retire-legacy", "assert-migrated"]

partial def options : List String → List (String × String) × List String
  | name :: rest =>
    if name.startsWith "--" then
      match name.splitOn "=", rest with
      | key :: value@(_ :: _), _ =>
        let (found, plain) := options rest
        ((key, "=".intercalate value) :: found, plain)
      | _, value :: more =>
        let (found, plain) := options more
        ((name, value) :: found, plain)
      | _, [] => ([(name, "")], [])
    else
      let (found, plain) := options rest
      (found, name :: plain)
  | [] => ([], [])

def refuse (reason : String) : IO UInt32 := do
  IO.eprintln s!"repository-issue-cycle-reap: error: {reason}"
  return 2

def main (arguments : List String) : IO UInt32 := do
  let (flags, plain) := options arguments
  let option := fun (name : String) => (flags.find? (·.1 == name)).map (·.2)
  let operation := plain.headD "reap"
  if !operations.contains operation || plain.length > 1 then return ← refuse s!"invalid choice: {operation}"
  let some repository := option "--repository" | refuse "--repository is required"
  let some place := option "--checkout" | refuse "--checkout is required"
  let stated := (option "--server-url").orElse fun _ => none
  let named ← match stated with
    | some url => pure (some url)
    | none => do
      match (← IO.getEnv "OPENCODE_SERVER_URL").filter (!·.isEmpty) with
      | some url => pure (some url)
      | none => pure (← serviceRecord).1
  let some url := named | refuse "--server-url is required"
  if let .error reason := check slug (.str repository) then return ← refuse reason
  if !place.startsWith "/" then return ← refuse "--checkout must be an absolute path"
  let checkout := tidy place
  let lock := option "--lock-file"
  if lock.any (!·.startsWith "/") then return ← refuse "--lock-file must be an absolute path"
  let file := option "--inventory-file"
  if operation != "reap" && operation != "wake" && file.isNone then
    return ← refuse "--inventory-file is required for legacy operations"
  try
    let client ← connect url
    let (report, code) ← match operation with
      | "reap" => do pure (← reap client repository checkout, (0 : UInt32))
      | "wake" => do
        pure (← wake client repository checkout lock
          ((option "--speckit-flow").getD (checkout ++ "/scripts/speckit-flow"))
          ((option "--opencode").getD "/home/dzack/.opencode/bin/opencode"), 0)
      | "inventory-legacy" => do pure (← inventory client checkout (file.getD ""), 0)
      | "stop-dispatch-legacy" => do pure (← stopDispatch client (← inventoryAt (file.getD "")), 0)
      | "retire-legacy" => do
        retire client checkout (← inventoryAt (file.getD "")) ((option "--tmux-bin").getD "tmux")
      | _ => migrated client checkout (← inventoryAt (file.getD ""))
    IO.println report.pretty
    return code
  catch error =>
    IO.eprintln s!"repository-issue-cycle-reap: {error}"
    return 1

end OpenMath.Reap
