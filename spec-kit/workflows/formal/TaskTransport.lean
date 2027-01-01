import ReviewClients
import TaskBudget
import TaskProvider
import Driver

open Lean OpenMath.Wire OpenMath.ReviewClients

namespace OpenMath.Worker

abbrev Path := System.FilePath

def fail {α : Type} (reason : String) : IO α := throw (IO.userError reason)

def str (j : Json) (k : String) := text (get j k)

def config (model : String) : Except String (List (String × String)) := do
  let settings := openmath model "local"
  let config ← Json.parse ((settings.lookup "OPENCODE_CONFIG_CONTENT").getD "")
  let provider := get (get config "provider") "openmathos"
  let options := (get provider "options").setObjVal! "baseURL" (.str "http://127.0.0.1:8234/v1")
  let providers := Json.mkObj [("openmathos",provider.setObjVal! "options" options)]
  let model := Json.str ("openmathos/" ++ model)
  let data := config.mergeObj (Json.mkObj [("model",model),("small_model",model),("provider",providers),
    ("permission",Json.mkObj [("task",.str "deny"),("external_directory",.str "deny")])])
  return over settings [("OPENCODE_CONFIG_CONTENT",data.compress), ("OPENCODE_DISABLE_CLAUDE_CODE","1")]

def plan (input : Json) : Except String Json := do
  let client ← input.getObjValAs? String "client"
  let model ← input.getObjValAs? String "model"
  unless Reviewers.routes.any (fun r => r.client == client && r.model == model) do
    throw "Unknown worker route"
  if let .ok output := input.getObjValAs? String "output" then
    return toJson (!blank ((finalText client model output).getD ""))
  let prompt ← input.getObjValAs? String "prompt"
  let some (_, login, domains) := clients.find? (·.1 == client) | throw "Unknown worker client"
  let some (argv, body) := command client model prompt | throw "Missing worker command"
  let env ← if client == "opencode" then config model else pure []
  return Json.mkObj [("argv",toJson argv),("body",.str body),("login",toJson login),("domains",toJson domains),
    ("mask",.str secret),("environment",Json.mkObj (env.map fun (k,v) => (k,.str v)))]

def chatRequest (model : String) (cap : Nat) (req : Json) : Json :=
  let keys := ["messages","tools","tool_choice","temperature","top_p"]
  Json.mkObj ([("model",Json.str model),("max_tokens",toJson cap),("stream",.bool false),("n",toJson 1)] ++
    (entries req).filter (keys.contains ·.1))

def chatResponse (reply : Json) (stream : Bool) : Except String Json := do
  if !stream then
    let answer := Json.mkObj ((entries reply).filter (·.1 != "usage"))
    return Json.mkObj [("type",.str "application/json"),("content",.str answer.compress)]
  let [choice] := rows (get reply "choices") | throw "Expected a single response"
  let mut delta := get choice "message"
  if let calls@(_::_) := rows (get delta "tool_calls") then
    delta := delta.setObjVal! "tool_calls" (toJson (calls.zipIdx.map fun (call,i) => call.setObjVal! "index" (toJson i)))
  let chunk := fun d reason => Json.mkObj [("id",get reply "id"),("model",get reply "model"),
    ("created",get reply "created"),("object",.str "chat.completion.chunk"),
    ("choices",toJson [Json.mkObj [("index",toJson 0),("delta",d),("finish_reason",reason)]])]
  let body := "data: " ++ (chunk delta .null).compress ++ "\n\ndata: " ++
    (chunk (Json.mkObj []) (get choice "finish_reason")).compress ++ "\n\ndata: [DONE]\n\n"
  return Json.mkObj [("type",.str "text/event-stream"),("content",.str body)]

structure Ledger where
  path : Path
  limit : Nat
  current : IO.Ref Meter
  refusal : IO.Ref (Option Nat)

def Ledger.open (path : Path) (limit : Nat) : IO Ledger := do
  let state ← if ← path.pathExists then IO.ofExcept (fromJson? (← Orchestrator.load path)) else pure (⟨0,none⟩ : Meter)
  return ⟨path,limit,← IO.mkRef state,← IO.mkRef none⟩

def Ledger.charge (ledger : Ledger) (event : Json) : IO Json := do
  let (next,receipt,code) ← IO.ofExcept (update (← ledger.current.get) ledger.limit event)
  Driver.record ledger.path (toJson next)
  ledger.current.set next
  ledger.refusal.set code
  return receipt

def Ledger.chat (ledger : Ledger) (host : Host) (model : String) (req : Json) : IO Json := do
  let wanted := (req.getObjVal? "max_completion_tokens").toOption.getD (get req "max_tokens")
  let reserved ← ledger.charge (Json.mkObj [("request",wanted)])
  let payload := chatRequest model (← IO.ofExcept reserved.getNat?) req
  let result ← call (host.direnv ++ ["/usr/bin/curl","-q","--silent","--show-error","--max-time","300",
      "--variable","%OPENMATH_OS_API_KEY","--expand-header","Authorization: Bearer {{OPENMATH_OS_API_KEY}}",
      "--header","Content-Type: application/json","--data-binary","@-","--write-out","\n%{http_code}",
      "https://os.openmathmodel.org/v1/chat/completions"]) host.home host.env payload.compress 305
  if result.code != 0 then fail "Provider response unavailable"
  let status :: body := (result.out.splitOn "\n").reverse | fail "Missing response status"
  if status != "200" then
    discard <| ledger.charge (Json.mkObj [("refused",toJson (status.toNat?.getD 0))])
    fail "Provider refused generation"
  let reply ← IO.ofExcept (Json.parse ("\n".intercalate body.reverse))
  discard <| ledger.charge (Json.mkObj [("generated",get (get reply "usage") "completion_tokens")])
  IO.ofExcept (chatResponse reply (get req "stream" == .bool true))

def serve (host : Host) (ledger : Ledger) (route : Json) (input output : IO.FS.Handle)
    (ready : IO.Ref (Option Json)) (stopped : IO.Ref Bool) : IO Unit := do
  try
    let client ← IO.ofExcept (Provider.clientOf (str route "client"))
    let model := str route "model"
    ready.set (some (← IO.ofExcept (Json.parse (← input.getLine))))
    repeat
      let event ← IO.ofExcept (Json.parse (← input.getLine))
      let answer ← match entries event with
        | [("provider",operation)] => IO.ofExcept (Provider.handle client model operation)
        | [("completion",req)] =>
          unless client == .opencode do fail "Unexpected local completion"
          ledger.chat host model req
        | _ =>
          if client == .opencode then fail "Expected a local completion"
          ledger.charge event
      output.putStrLn answer.compress
      output.flush
      if (← ledger.refusal.get).isSome || !(← ledger.current.get).listening ledger.limit then break
  finally stopped.set true

def gatewayArgs (host : Host) (route clientPlan : Json) (address : Path) : Except String Json := do
  let client ← Provider.clientOf (str route "client")
  let provider ← Provider.setup client (← clientPlan.getObjValAs? (List String) "domains")
  let login := Json.mkObj [("path",.str (host.home / str clientPlan "login").toString),
    ("mode",.str "mask"),("extract",get clientPlan "mask"),("onExtractNoMatch",.str "error")]
  return Json.mkObj [("provider",provider),("login",login),("address",.str address.toString)]

def sandboxArgs (host : Host) (work address : Path) (route clientPlan native : Json) : IO (List String) := do
  let client := str route "client"
  let some name ← installed host client | fail s!"Missing client {client}"
  let binary ← IO.FS.realPath name
  let exe :: argv ← IO.ofExcept (clientPlan.getObjValAs? (List String) "argv") | fail "Missing worker command"
  unless exe == client do fail "Invalid client"
  let mut argv := argv
  let mut env := [("HOME","/home/worker"),("LANG","C.UTF-8"),("PATH","/usr/bin:/bin"),("SHELL","/bin/sh")]
  let mut mounts := []
  if client == "opencode" then
    env := over env ((entries (get clientPlan "environment")).map fun (k,v) => (k,text v))
  else
    let trust := "/run/worker.crt"
    let proxy := "http://127.0.0.1:8234"
    mounts := ["--ro-bind",str native "login","/home/worker/" ++ str clientPlan "login",
      "--ro-bind",str native "trust",trust]
    env := env ++ [("SSL_CERT_FILE",trust),("NODE_EXTRA_CA_CERTS",trust),("CODEX_CA_CERTIFICATE",trust),
      ("HTTPS_PROXY",proxy),("https_proxy",proxy),("DISABLE_TELEMETRY","1"),("DISABLE_AUTOUPDATER","1")]
    if client == "codex" then
      for helper in ["codex-code-mode-host","codex-exec-server"] do
        let path := binary.withFileName helper
        if ← isFile path then mounts := mounts ++ ["--ro-bind",path.toString,"/" ++ helper]
      argv := argv ++ ["-c","features.enable_request_compression=false","-c","features.responses_websockets_v2=false"]
  return ["--unshare-all","--unshare-user","--disable-userns","--die-with-parent","--new-session",
    "--ro-bind","/usr","/usr","--symlink","usr/bin","/bin","--symlink","usr/lib","/lib",
    "--symlink","usr/lib64","/lib64","--proc","/proc","--dev","/dev","--tmpfs","/tmp",
    "--tmpfs","/home","--dir","/home/worker","--bind",work.toString,"/workspace","--chdir","/workspace",
    "--ro-bind",address.toString,"/run/model.sock","--ro-bind",binary.toString,"/" ++ client] ++
    mounts ++ ["--clearenv"] ++ (env.flatMap fun (k,v) => ["--setenv",k,v]) ++
    ["/bin/sh","-c","socat TCP-LISTEN:8234,bind=127.0.0.1,reuseaddr,fork UNIX-CONNECT:/run/model.sock & exec \"$@\"",
    "worker","/" ++ client] ++ argv

def runClient (args : List String) (body : String) (untilMs : Nat) (stopped : IO.Ref Bool) : IO String := do
  let child ← IO.Process.spawn {
    cmd := "/usr/bin/bwrap", args := args.toArray, setsid := true,
    inheritEnv := false, env := #[("PATH",some "/usr/bin:/bin")],
    stdin := .piped, stdout := .piped, stderr := .null }
  let (input, child) ← child.takeStdin
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  try
    input.putStr body
    input.flush
    repeat
      if let some code ← child.tryWait then
        unless code == 0 do fail "Worker client failed"
        return ← IO.ofExcept out.get
      if (← stopped.get) || (← IO.monoMsNow) ≥ untilMs then fail "Worker stopped"
      IO.sleep 80
    fail "Worker stopped"
  finally
    if (← child.tryWait).isNone then
      discard <| child.kill.toBaseIO
      discard <| child.wait

def attempt (host : Host) (work : Path) (ledger : Ledger) (route : Json) (brief : String)
    (untilMs : Nat) : IO Bool := IO.FS.withTempDir fun temp => do
  let start ← ledger.current.get
  let clientPlan ← IO.ofExcept (plan (route.setObjVal! "prompt" (.str brief)))
  let address := temp / "api"
  let opts ← IO.ofExcept (gatewayArgs host route clientPlan address)
  let gateway ← IO.Process.spawn {
    cmd := "/usr/bin/node", cwd := some temp, stdin := .piped, stdout := .piped, stderr := .null,
    args := #[(host.library / "task_gateway.mjs").toString,opts.compress], inheritEnv := false,
    env := (host.env.map fun (k,v) => (k,some v)).toArray }
  let ready ← IO.mkRef none
  let stopped ← IO.mkRef false
  let pump ← IO.asTask (serve host ledger route gateway.stdout gateway.stdin ready stopped) Task.Priority.dedicated
  try
    let stopAt := min untilMs ((← IO.monoMsNow) + 15000)
    while (← ready.get).isNone do
      if (← stopped.get) || (← IO.monoMsNow) ≥ stopAt then return false
      IO.sleep 40
    let some native ← ready.get | return false
    let args ← sandboxArgs host work address route clientPlan native
    let output ← runClient args (str clientPlan "body") untilMs stopped
    let final ← ledger.current.get
    return !(← stopped.get) && (← ledger.refusal.get).isNone && final.available ledger.limit &&
      final.generated > start.generated && (← IO.ofExcept (plan (route.setObjVal! "output" (.str output)))) == .bool true
  finally
    discard <| gateway.kill.toBaseIO
    discard <| gateway.wait
    discard <| IO.wait pump

end OpenMath.Worker
