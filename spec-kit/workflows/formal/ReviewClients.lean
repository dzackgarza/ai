import Reviewers
import Orchestrator

/-!
The clients that read a review. Each one is a subscription client of the login account. It runs in the
Sandbox Runtime with its own home and its own copy of the work, so the originals stay outside. The
decision of Reviewers chooses the next client. This module starts it, takes its final text and checks
the answer. A reading starts each model once at most, because every round spends one unit of a count
that begins at the number of routes.
-/

open Lean

namespace OpenMath.ReviewClients

open Wire

def providers : List String := ["antigravity", "codex", "claude", "openmath"]

/-- Seconds that one reading may take over all of its clients. -/
def patience : Nat := 4 * 3600

/-- The file of the login that a client reads, and the hosts that it may reach. -/
def clients : List (String × Option String × List String) :=
  [("opencode", none, ["os.openmathmodel.org"]),
   ("codex", some ".codex/auth.json", ["chatgpt.com", "auth.openai.com", "api.openai.com"]),
   ("claude", some ".claude/.credentials.json", ["api.anthropic.com", "claude.ai", "platform.claude.com"]),
   ("agy", some ".gemini/antigravity-cli/antigravity-oauth-token",
     ["oauth2.googleapis.com", "www.googleapis.com", "cloudcode-pa.googleapis.com",
      "daily-cloudcode-pa.googleapis.com"])]

/-- The command of a client that asks nothing, and what it reads on its standard input. These commands
    run only inside the Sandbox Runtime. -/
def command (client model prompt : String) : Option (List String × String) :=
  match client with
  | "opencode" =>
    some (["opencode", "--standalone", "run", "--auto", "--format", "json", "-m", "openmathos/" ++ model], prompt)
  | "codex" =>
    some (["codex", "exec", "--ignore-user-config", "--ignore-rules", "--skip-git-repo-check", "--ephemeral",
      "--dangerously-bypass-approvals-and-sandbox", "--json", "-m", model, "-"], prompt)
  | "claude" =>
    some (["claude", "-p", "--dangerously-skip-permissions", "--strict-mcp-config", "--no-session-persistence",
      "--output-format", "json", "--model", model], prompt)
  | "agy" =>
    some (["agy", "--no-server", "--dangerously-skip-permissions", "--output-format", "json", "--model",
      model ++ "-high", "-p", prompt], "")
  | _ => none

/-- The settings of the one selected OpenMath OS model. Its key goes into the environment and never
    into the arguments. -/
def openmath (model key : String) : List (String × String) :=
  let provider := Json.mkObj [
    ("npm", "@ai-sdk/openai-compatible"), ("name", "Open Math OS"), ("env", toJson ["OPENMATH_OS_API_KEY"]),
    ("options", Json.mkObj [("baseURL", "https://os.openmathmodel.org/v1"), ("apiKey", .str key)]),
    ("models", Json.mkObj [(model, Json.mkObj [("name", .str model),
      ("limit", Json.mkObj [("context", toJson (1048576 : Nat)), ("output", toJson (1048576 : Nat))])])])]
  let config := Json.mkObj [
    ("enabled_providers", toJson ["openmathos"]), ("provider", Json.mkObj [("openmathos", provider)]),
    ("snapshot", .bool false), ("lsp", .bool false), ("formatter", .bool false)]
  [("OPENMATH_OS_API_KEY", key), ("OPENCODE_CONFIG_CONTENT", config.compress),
   ("OPENCODE_DISABLE_PROJECT_CONFIG", "1"), ("OPENCODE_DISABLE_AUTOUPDATE", "1"),
   ("OPENCODE_DISABLE_DEFAULT_PLUGINS", "1"), ("OPENCODE_DISABLE_MODELS_FETCH", "1")]

/-- The secret part of a login file. The Sandbox Runtime hides it from the client. -/
def secret : String :=
  "\"(?:(?:access_token|refresh_token|accessToken|refreshToken|OPENAI_API_KEY)\"\\s*:\\s*\""
    ++ "|id_token\"\\s*:\\s*\"[^.\"]+\\.[^.\"]+\\.)([^\"]+)\""

/-- What the Sandbox Runtime allows one client: the hosts of its provider, reading of the system, of its
    copy and of its home, and writing in its copy and its home alone. -/
def settings (domains reads : List String) (work home : String) (login : Option String) (keyed : Bool) : Json :=
  let files := match login with
    | some path => [("files", Json.arr #[Json.mkObj [("path", .str path), ("mode", "mask"),
        ("extract", .str secret), ("onExtractNoMatch", "error")]])]
    | none => []
  let names := if keyed then
      [("envVars", Json.arr #[Json.mkObj [("name", "OPENMATH_OS_API_KEY"), ("mode", "mask")],
        Json.mkObj [("name", "OPENCODE_CONFIG_CONTENT"), ("mode", "mask"),
          ("extract", "\"apiKey\"\\s*:\\s*\"([^\"]+)\""), ("onExtractNoMatch", "error")]])]
    else []
  Json.mkObj [
    ("network", Json.mkObj [("allowedDomains", toJson domains), ("deniedDomains", .arr #[]),
      ("tlsTerminate", Json.mkObj [])]),
    ("credentials", Json.mkObj (files ++ names)),
    ("filesystem", Json.mkObj [("denyRead", toJson ["/"]), ("allowRead", toJson reads),
      ("allowWrite", toJson [work, home]), ("denyWrite", .arr #[])])]

/-- The lines of a client that writes one event to a line. -/
def events (output : String) : Option (List Json) :=
  ((output.splitOn "\n").filter (!blank ·)).mapM fun line => (Json.parse line).toOption

def named (value : Json) (key : String) : Option Json := (value.getObjVal? key).toOption

/-- The final text of a client, when its output says that the turn ended well. An output that ends
    early, names an error or comes from another model has no final text. -/
def finalText (client model output : String) : Option String :=
  if client == "agy" then do
    let reply ← (Json.parse output).toOption
    if get reply "status" == .str "SUCCESS" then (get reply "response").getStr?.toOption else none
  else if client == "claude" then do
    let reply ← (Json.parse output).toOption
    let failed ← named reply "is_error"
    let one := match named reply "modelUsage" with
      | none => true
      | some used => (entries used).map (·.1) == [model]
    if get reply "subtype" == .str "success" && !truthy failed && one then
      (get reply "result").getStr?.toOption
    else none
  else do
    let found ← events output
    let kinds ← found.mapM (named · "type")
    let last ← found.getLast?
    if kinds.any fun kind => kind == .str "error" || kind == .str "turn.failed" then none
    else if client == "opencode" then
      let part := get last "part"
      let message ← named part "messageID"
      if get last "type" == .str "step_finish" && get part "reason" == .str "stop" then
        let texts ← (found.filter fun event =>
          get event "type" == .str "text" && get (get event "part") "messageID" == message).mapM
            fun event => (get (get event "part") "text").getStr?.toOption
        some ("\n".intercalate texts)
      else none
    else if client == "codex" && get last "type" == .str "turn.completed" then do
      let said ← found.reverse.find? fun event =>
        get event "type" == .str "item.completed" && get (get event "item") "type" == .str "agent_message"
          && get (get event "item") "phase" != .str "commentary"
      (get (get said "item") "text").getStr?.toOption
    else none

/-- The answer has the list that its kind of request needs, and the register takes it: its form is
    right and it answers each finding that the reader handed over. -/
def accepted (policies owed : List Json) (parsed : Json) : Bool :=
  truthy (get parsed (if policies.isEmpty then "requirements" else "policies")) &&
    match Clerk.checkAnswer policies parsed with
    | .ok found => match Clerk.covers owed found with
      | .ok _ => true
      | .error _ => false
    | .error _ => false

/-- Reviewers submit a single JSON value. No part of surrounding commentary is authoritative. -/
def structured (text : String) (policies owed : List Json) : Option Json :=
  match Json.parse text with
  | .ok parsed => if accepted policies owed parsed then some parsed else none
  | .error _ => none

def answer (text : String) (policies : Option (List Json)) (owed : List Json) : Option Json :=
  if blank text then none else
  match policies with
  | none => some (.str text)
  | some policies => structured text policies owed

theorem whole_reply {text : String} {policies owed : List Json} {parsed : Json}
    (given : structured text policies owed = some parsed) : Json.parse text = .ok parsed := by
  unfold structured at given
  cases h : Json.parse text with
  | error e => simp [h] at given
  | ok value =>
    by_cases valid : accepted policies owed value
    · simp [h, valid] at given
      rw [given]
    · simp [h, valid] at given

theorem structured_accepted {text : String} {policies owed : List Json} {parsed : Json}
    (given : structured text policies owed = some parsed) : accepted policies owed parsed = true := by
  unfold structured at given
  split at given
  · split at given
    · cases given
      assumption
    · cases given
  · cases given

/-- An answer that a reading reports is one that the register takes. -/
theorem answer_accepted {text : String} {policies owed : List Json} {parsed : Json}
    (given : answer text (some policies) owed = some parsed) : accepted policies owed parsed = true := by
  unfold answer at given
  split at given
  · cases given
  · exact structured_accepted given

/-- A policy answer succeeds exactly for a complete, accepted JSON reply. -/
theorem answer_iff {text : String} {policies owed : List Json} {parsed : Json} :
    answer text (some policies) owed = some parsed ↔
      blank text = false ∧ Json.parse text = .ok parsed ∧ accepted policies owed parsed = true := by
  constructor
  · intro h
    have valid := answer_accepted h
    unfold answer at h
    split at h
    · cases h
    · exact ⟨by simp_all, whole_reply h, valid⟩
  · rintro ⟨present, raw, valid⟩
    simp [answer, present, structured, raw, valid]

def wordly (c : Option Char) : Bool := c.any fun c => c.isAlphanum || c == '_'

/-- The number 429 standing alone. -/
def refusedNumber (before : Option Char) : List Char → Bool
  | [] => false
  | c :: rest =>
    (!wordly before && "429".toList.isPrefixOf (c :: rest) && !wordly (rest.drop 2).head?)
      || refusedNumber (some c) rest

def anywhere (holds : List Char → Bool) : List Char → Bool
  | [] => holds []
  | c :: rest => holds (c :: rest) || anywhere holds rest

/-- One character that is not the end of a line, and then the word. -/
def thenWord (word : String) : List Char → Bool
  | c :: rest => c != '\n' && word.toList.isPrefixOf rest
  | [] => false

/-- The output of a client says that its provider has no capacity left. -/
def spent (detail : String) : Bool :=
  let text := detail.toLower.toList
  anywhere (fun rest => "rate".toList.isPrefixOf rest && thenWord "limit" (rest.drop 4)) text
    || anywhere ("quota exceeded".toList.isPrefixOf ·) text
    || anywhere (fun rest => "resource".toList.isPrefixOf rest
        && ("exhausted".toList.isPrefixOf (rest.drop 8) || thenWord "exhausted" (rest.drop 8))) text
    || refusedNumber none text

/-- Why a started client has no report. -/
inductive Why where
  | spent
  | exited (code : UInt32)
  | incomplete
  | late
  | unstarted
  deriving DecidableEq, Repr

def Why.text : Why → String
  | .spent => "quota exhausted"
  | .exited code => s!"client exited {code}"
  | .incomplete => "incomplete report"
  | .late => "timeout"
  | .unstarted => "could not start"

/-- Why a client that ran to its end has no report. -/
def reason (code : UInt32) (detail : String) : Why :=
  if spent detail then .spent else if code != 0 then .exited code else .incomplete

/-- A pool counts as spent exactly when the output of its client says so. -/
theorem spent_is_named (code : UInt32) (detail : String) :
    reason code detail = .spent ↔ spent detail = true := by
  unfold reason
  constructor
  · intro same
    split at same
    · assumption
    · split at same <;> cases same
  · intro holds
    simp [holds]

/-- A public reason that ends the reading, and what stays with the login account. -/
structure Problem where
  reason : String
  detail : String := ""

abbrev Reading := ExceptT Problem IO

/-- What one started client left. -/
inductive Step where
  | report (answer : Json) (transcript : String)
  | failed (why : Why) (detail : String)
  | stopped (problem : Problem)

/-- The world of a reading: the clock, the eligible routes, and the start of one client. -/
structure World (m : Type → Type) where
  now : m Nat
  stamp : m String
  capacity : (tried exhausted : List String) → m (Except Problem (List Json))
  start : (route : Json) → (seconds : Nat) → m Step

/-- What a reading carries from client to client. -/
structure Carried where
  tried : List String
  exhausted : List String
  failures : List Json := []
  kept : List Json := []

structure Outcome where
  report : Except String Json
  failures : List Json
  kept : List Json

def ending (count : Nat) (value : String) : String := String.ofList (value.toList.reverse.take count).reverse

def none! : String := "No eligible reviewer completed the report."

/-- Ask the eligible routes again before each client, because a limited provider loses every model of
    its pool. The first eligible route reads. Its failure is kept and the next round starts. -/
def rounds {m : Type → Type} [Monad m] (world : World m) (digest : String) (limit : Nat) :
    Nat → Carried → m Outcome
  | 0, carried => pure { report := .error none!, failures := carried.failures, kept := carried.kept }
  | fuel + 1, carried => do
    let now ← world.now
    if now ≥ limit then
      return { report := .error none!, failures := carried.failures, kept := carried.kept }
    match ← world.capacity carried.tried carried.exhausted with
    | .error problem => return { report := .error problem.reason, failures := carried.failures, kept := carried.kept }
    | .ok [] => return { report := .error none!, failures := carried.failures, kept := carried.kept }
    | .ok (route :: others) =>
      let model := get route "model"
      let started ← world.stamp
      let step ← world.start route (max 1 ((limit - now) / 1000 / (others.length + 1)))
      let ended ← world.stamp
      match step with
      | .report answer transcript =>
        return { failures := carried.failures, kept := carried.kept, report := .ok (Json.mkObj [
          ("client", get route "client"), ("model", model), ("started", .str started), ("ended", .str ended),
          ("answer", answer), ("prompt", .str digest), ("transcript", .str transcript)]) }
      | .stopped problem =>
        return { report := .error problem.reason, failures := carried.failures, kept := carried.kept ++ [Json.mkObj [
          ("model", model), ("reason", .str problem.reason), ("ended", .str ended),
          ("detail", .str (ending 4000 problem.detail))]] }
      | .failed why detail =>
        rounds world digest limit fuel {
          tried := carried.tried ++ [text model]
          exhausted := if why == .spent then carried.exhausted ++ [text (get route "pool")]
            else carried.exhausted
          failures := carried.failures ++ [Json.mkObj [("client", get route "client"), ("model", model),
            ("pool", get route "pool"), ("reason", .str why.text)]]
          kept := carried.kept ++ [Json.mkObj [("model", model), ("reason", .str why.text), ("ended", .str ended),
            ("detail", .str (ending 4000 detail))]] }

/-- One reading. The failures of the readings before it name the models and the pools to leave out. -/
def review {m : Type → Type} [Monad m] (world : World m) (digest : String) (used : List String)
    (failures kept : List Json) : m Outcome := do
  let limit := (← world.now) + patience * 1000
  rounds world digest limit (Reviewers.routes.length + 1) {
    tried := used ++ failures.map (text ∘ (get · "model"))
    exhausted := (failures.filter (get · "reason" == .str Why.spent.text)).map (text ∘ (get · "pool"))
    failures, kept }

/-- The account that runs the clients, and the folder of the locked Sandbox Runtime. -/
structure Host where
  home : System.FilePath
  library : System.FilePath

def Host.path (host : Host) : String :=
  s!"{host.home}/.local/bin:{host.home}/.opencode/bin:{host.home}/.bun/bin:/usr/local/bin:/usr/bin:/bin"

def Host.env (host : Host) : List (String × String) :=
  [("HOME", host.home.toString), ("PATH", host.path), ("LANG", "C.UTF-8"), ("SHELL", "/bin/sh")]

def Host.runtime (host : Host) : System.FilePath :=
  host.library / "node_modules" / "@anthropic-ai" / "sandbox-runtime" / "dist" / "cli.js"

def Host.direnv (host : Host) : List String := ["/usr/bin/direnv", "exec", host.home.toString]

/-- The later list wins where both name a variable. -/
def over (base later : List (String × String)) : List (String × String) :=
  base.filter (fun (name, _) => !(later.map (·.1)).contains name) ++ later

structure Done where
  code : UInt32
  out : String
  err : String
  late : Bool

def isFile (path : System.FilePath) : IO Bool := do
  match ← path.metadata.toBaseIO with
  | .ok data => return data.type == .file
  | .error _ => return false

/-- Run a program with a time limit and with the given environment alone. The program leads its own
    session. At the limit the system ends every process of its group. The input and the output are
    files of this account, so a process that left the group cannot hold the caller. -/
def call (argv : List String) (cwd : System.FilePath) (env : List (String × String)) (text : String := "")
    (seconds : Nat := 30) : IO Done :=
  IO.FS.withTempDir fun place => do
    IO.FS.writeFile (place / "in") text
    let began ← IO.monoMsNow
    let child ← IO.Process.spawn {
      cmd := "/bin/sh"
      args := #["-c", "i=$1; o=$2; e=$3; n=$4; shift 4; exec /usr/bin/timeout --signal=KILL \"$n\" \"$@\" < \"$i\" > \"$o\" 2> \"$e\"",
        "sh", (place / "in").toString, (place / "out").toString, (place / "err").toString, toString seconds]
        ++ argv.toArray
      cwd := some cwd, env := (env.map fun (name, value) => (name, some value)).toArray
      inheritEnv := false, setsid := true, stdin := .null }
    let code ← child.wait
    let spent ← IO.monoMsNow
    let read := fun (name : String) => do
      pure (String.fromUTF8Lossy (← IO.FS.readBinFile (place / name)))
    return { code, out := ← read "out", err := ← read "err",
             late := (code == 137 || code == 124) && spent - began ≥ seconds * 1000 }

/-- The path of an installed program of the host. -/
def installed (host : Host) (name : String) : IO (Option String) := do
  let out ← IO.Process.output {
    cmd := "/bin/sh", args := #["-c", "command -v \"$1\"", "sh", name], env := #[("PATH", some host.path)] }
  let found := out.stdout.trimAscii.toString
  return if out.exitCode == 0 && found.startsWith "/" then some found else none

/-- The client is installed and logged in with a subscription. -/
def ready (host : Host) (client : String) : IO Bool := do
  if (← installed host client).isNone then return false
  let checked ← (do
    match client with
    | "codex" =>
      let login ← call ["codex", "login", "status"] host.home host.env
      return !login.late && login.code == 0 && within "Logged in using ChatGPT" (login.out ++ login.err)
    | "claude" =>
      let status ← call ["claude", "auth", "status", "--json"] host.home host.env
      let auth := (Json.parse status.out).toOption.getD .null
      return !status.late && get auth "loggedIn" == .bool true && get auth "authMethod" == .str "claude.ai"
        && get auth "apiProvider" == .str "firstParty" && truthy (get auth "subscriptionType")
    | "opencode" =>
      let key ← call (host.direnv ++ ["/bin/sh", "-c", "test -n \"$OPENMATH_OS_API_KEY\""]) host.home host.env
      return !key.late && key.code == 0
    | other => return other == "agy" : IO Bool).toBaseIO
  return checked.toOption.getD false

/-- The report of usage-limits on this host, one row for each provider. -/
def usage (host : Host) : Reading (List Json) := do
  let flags := providers.flatMap fun provider => ["-p", provider]
  let limits := host.home / "gitclones" / "usage-limits"
  let found ← (do
    let result ← if ← limits.isDir then
        call (["uv", "run", "--offline", "--frozen", "usage-limits"] ++ flags ++ ["--json"]) limits host.env (seconds := 90)
      else call (["usage-limits"] ++ flags ++ ["--json"]) host.home host.env (seconds := 90)
    pure (Json.parse result.out).toOption : IO (Option Json)).toBaseIO
  match found with
  | .ok (some report) =>
    match get report "providers" with
    | .arr listed =>
      if listed.all fun row => match row with | .obj _ => true | _ => false then
        return listed.toList.map fun row => Json.mkObj (["provider", "status", "rows"].map fun key => (key, get row key))
    | _ => pure ()
  | _ => pure ()
  throw { reason := "usage-limits returned no provider report." }

/-- The routes that may read now, the installed clients and the state of each provider. -/
def capacity (host : Host) (writers used exhausted : List String) : Reading Json := do
  let mut missing := []
  for name in ["bun", "bwrap", "socat", "rg", "rsync"] do
    if (← installed host name).isNone then missing := missing ++ [name]
  if !(← isFile host.runtime) then missing := missing ++ ["@anthropic-ai/sandbox-runtime"]
  if !missing.isEmpty then
    throw { reason := "Missing reviewer sandbox dependencies: " ++ ", ".intercalate missing }
  let snapshots ← usage host
  let mut logged := []
  for client in ["agy", "codex", "claude", "opencode"] do
    if ← ready host client then logged := logged ++ [client]
  let eligible ← match Reviewers.plan (Json.mkObj [("providers", toJson snapshots), ("clients", toJson logged),
      ("writers", toJson writers), ("used", toJson used), ("exhausted", toJson exhausted)]) with
    | .ok (.arr found) => pure (Json.arr found)
    | _ => throw { reason := "The workflow returned no reviewer decision." }
  let status := snapshots.filter fun row => providers.contains (text (get row "provider"))
    && ["ok", "error", "rate_limited"].contains (text (get row "status"))
  return Json.mkObj [("eligible", eligible), ("clients", toJson logged),
    ("status", Json.mkObj (status.map fun row => (text (get row "provider"), get row "status")))]

def copying : Problem := { reason := "Could not copy the review source. Check Git, rsync and space in /tmp." }

/-- Copy the filed evidence, or the working tree with the ignored files of the active run. -/
def workspace (host : Host) (source target : System.FilePath) (run : Option String) : Reading Unit := do
  let env := (host.env.map fun (name, value) => (name, some value)).toArray
  let mut flags := ["-rltp", "--safe-links", "--chmod=Du+rwx,Fu+rw", "--exclude=.git", "--exclude=.env",
    "--exclude=.env.*", "--exclude=.envrc", "--exclude=request.md", "--exclude=original-request.md",
    "--exclude=request.jsonl", "--exclude=original-request.jsonl"]
  let mut paths := none
  if let some run := run then
    let listed ← IO.Process.binOutput {
      cmd := "git", cwd := some source, env, inheritEnv := false
      args := #["ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", ".",
        ":(exclude).specify/workflows/runs"] }
    if listed.exitCode != 0 then throw { copying with detail := String.fromUTF8Lossy listed.stderr }
    paths := some (listed.stdout ++ s!".specify/workflows/runs/{run}/".toUTF8 ++ ByteArray.mk #[0])
    flags := flags ++ ["--from0", "--files-from=-", "--ignore-missing-args"]
  let copied ← IO.Process.binOutput {
    cmd := "rsync", args := (flags ++ ["./", target.toString]).toArray, cwd := some source, env, inheritEnv := false
  } paths
  if copied.exitCode != 0 then throw { copying with detail := String.fromUTF8Lossy copied.stderr }

def fail {α : Type} (message : String) : IO α := throw (IO.userError message)

/-- A new folder of this account alone in /tmp. -/
def folderOf (kind : String) : IO System.FilePath := do
  let made ← IO.Process.output { cmd := "/usr/bin/mktemp", args := #["-d", s!"/tmp/{kind}-XXXXXXXX"] }
  if made.exitCode != 0 then fail "mktemp failed"
  return made.stdout.trimAscii.toString

/-- Give a client its own writable home and its own copy of the work, and run it there. -/
def sandbox (host : Host) (client : String) (folder : System.FilePath) (argv : List String) (body : String)
    (seconds : Nat) (extra : List (String × String) := []) (run : Option String := none) : Reading Done := do
  let some (login, domains) := clients.lookup client | fail "Unknown reviewer"
  let bun ← installed host "bun"
  if bun.isNone || !(← isFile host.runtime) then
    throw { reason := "Install Bun and the clerk's locked Sandbox Runtime before starting a review." }
  let some program ← installed host (argv.headD "") | fail "The client is not installed."
  let binary ← IO.FS.realPath program
  let directory ← folderOf "reviewer"
  try
    let home := directory / "home"
    let work := directory / "work"
    let scratch := home / "tmp"
    IO.FS.createDirAll scratch
    workspace host folder work run
    let mut secrets := none
    if let some login := login then
      if ← isFile (host.home / login) then
        if let some parent := (home / login).parent then IO.FS.createDirAll parent
        let linked ← IO.Process.output { cmd := "/usr/bin/ln", args := #["-s", (host.home / login).toString, (home / login).toString] }
        if linked.exitCode != 0 then fail "The login of the client could not be linked."
        secrets := some (host.home / login).toString
    let vendor := ((host.runtime.parent >>= (·.parent)).getD ".") / "vendor" / "seccomp"
    let reads := ["/usr", "/etc/ssl", "/etc/ca-certificates", "/etc/resolv.conf", "/etc/hosts", "/etc/nsswitch.conf",
      "/etc/ld.so.cache", "/etc/passwd", "/etc/group", vendor.toString, binary.toString, work.toString, home.toString]
    let stated := directory / "settings.json"
    IO.FS.writeFile stated (settings domains reads work.toString home.toString secrets !extra.isEmpty).compress
    let env := over (over host.env [("HOME", home.toString), ("TMPDIR", scratch.toString),
      ("PATH", "/usr/local/bin:/usr/bin:/bin")]) extra
    call ([bun.getD "bun", host.runtime.toString, "--settings", stated.toString, "--", "/usr/bin/env", "-C",
      work.toString, s!"TMPDIR={scratch}", binary.toString] ++ argv.drop 1) home env body seconds
  finally
    IO.FS.removeDirAll directory

def stamp : IO String := do
  let out ← IO.Process.output { cmd := "/usr/bin/date", args := #["-u", "+%Y-%m-%dT%H:%M:%SZ"] }
  return out.stdout.trimAscii.toString

/-- Start the client of a route on the prompt and take its answer. -/
def start (host : Host) (folder : System.FilePath) (prompt : String) (policies : Option (List Json))
    (run : Option String) (route : Json) (seconds : Nat) : IO Step := do
  let client := text (get route "client")
  let model := text (get route "model")
  let tried ← (do
    let some (argv, body) := command client model prompt | return Step.failed .incomplete ""
    let mut extra := []
    if client == "opencode" then
      let key ← call (host.direnv ++ ["/usr/bin/printenv", "OPENMATH_OS_API_KEY"]) host.home host.env
      if key.late then return .failed .late ""
      if key.code != 0 || blank key.out then return .failed .unstarted ""
      extra := openmath model key.out.trimAscii.toString
    match ← (sandbox host client folder argv body seconds extra run).run with
    | .error problem => return .stopped problem
    | .ok result =>
      let detail := result.err ++ result.out
      if result.late then return .failed .late detail
      if result.code != 0 then return .failed (reason result.code detail) detail
      let handed := folder / "earlier-findings.json"
      let owed ← if ← isFile handed then
          pure ((Json.parse (← IO.FS.readFile handed)).toOption.map rows)
        else pure (some [])
      match owed.bind fun owed => (finalText client model result.out).bind (answer · policies owed) with
      | some reply => return .report reply (← Orchestrator.sha256 result.out)
      | none => return .failed (reason result.code detail) detail : IO Step).toBaseIO
  match tried with
  | .ok step => return step
  | .error _ => return .failed .unstarted ""

/-- The world of a reading on this host. -/
def world (host : Host) (folder : System.FilePath) (prompt : String) (writers : List String)
    (policies : Option (List Json)) (run : Option String) : World IO where
  now := IO.monoMsNow
  stamp := stamp
  capacity := fun tried exhausted => do
    return (← (capacity host writers tried exhausted).run).map fun found => rows (get found "eligible")
  start := start host folder prompt policies run

/-- The home of the account that runs this program, as the system names it. -/
def home : IO System.FilePath := do
  let out ← IO.Process.output { cmd := "/bin/sh", args := #["-c", "getent passwd \"$(id -u)\""] }
  match out.stdout.trimAscii.toString.splitOn ":" with
  | [_, _, _, _, _, found, _] => return found
  | _ => throw (IO.userError "The system names no home for this account.")

/-- The command of a session: the capacity of the host, or one reading of the prompt on the standard
    input for a run that waits for a session reviewer. -/
def session (library : System.FilePath) (run place : String) (writers : List String) : IO UInt32 := do
  let host : Host := { home := ← home, library }
  if run.isEmpty then
    match ← (capacity host writers [] []).run with
    | .ok found =>
      IO.println found.compress
      return 0
    | .error problem =>
      IO.eprintln problem.reason
      return 1
  let prompt ← (← IO.getStdin).readToEnd
  if blank prompt then
    IO.eprintln "Supply the fixed review prompt and evidence locations on stdin."
    return 1
  let found ← review (world host (← IO.currentDir) prompt writers none (some run)) (← Orchestrator.sha256 prompt) [] [] []
  match found.report with
  | .ok report =>
    IO.println ((Json.mkObj [("run_id", .str run), ("occurrence_id", .str place)]).mergeObj report
      |>.mergeObj (Json.mkObj [("attempts", toJson found.failures)])).compress
    return 0
  | .error problem =>
    IO.eprintln (Json.mkObj [("attempts", toJson found.failures)]).compress
    IO.eprintln problem
    return 1

end OpenMath.ReviewClients
