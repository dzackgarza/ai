import Wire

open Lean OpenMath.Wire

namespace OpenMath.Worker.Provider

inductive Client where
  | claude | codex | agy | opencode
  deriving BEq, DecidableEq

def clientOf : String → Except String Client
  | "claude" => .ok .claude
  | "codex" => .ok .codex
  | "agy" => .ok .agy
  | "opencode" => .ok .opencode
  | _ => .error "Unknown worker provider"

def profile := "www.googleapis.com"

def Client.hosts : Client → List String
  | .claude => ["api.anthropic.com"]
  | .codex => ["chatgpt.com"]
  | .agy => ["cloudcode-pa.googleapis.com", "daily-cloudcode-pa.googleapis.com", profile]
  | .opencode => []

def setup (client : Client) (domains : List String) : Except String Json := do
  unless client.hosts.all domains.contains do throw "Worker provider outside the permitted domains"
  if client == .opencode then
    return Json.mkObj [("local", Json.mkObj [("method",.str "POST"),("path",.str "/v1/chat/completions")])]
  return Json.mkObj [("hosts",toJson client.hosts)]

structure Request where
  host : String
  method : String
  path : String
  model : Option String
  deriving FromJson

def discovery (client : Client) (req : Request) : Bool :=
  match client with
  | .codex => req.method == "GET" &&
    ["/backend-api/codex/models","/backend-api/wham/accounts/check"].contains req.path
  | .agy =>
    if req.host == profile then req.method == "GET" && req.path == "/oauth2/v2/userinfo" else
      req.method == "POST" && ["/v1internal:loadCodeAssist","/v1internal:fetchAvailableModels",
        "/v1internal:fetchAdminControls","/v1internal:fetchUserInfo",
        "/v1internal:retrieveUserQuotaSummary"].contains req.path
  | _ => false

def Client.generation : Client → List String
  | .claude => ["/v1/messages"]
  | .codex => ["/backend-api/codex/responses"]
  | .agy => ["/v1internal:generateContent","/v1internal:streamGenerateContent"]
  | .opencode => []

def accepts (client : Client) (model : String) (actual : Option String) : Bool :=
  actual == some model || (client == .agy && actual == some (model ++ "-high"))

inductive Decision where
  | forbidden | wrongModel | discovery | generate
  deriving DecidableEq

def admit (client : Client) (model : String) (req : Request) : Decision :=
  if !client.hosts.contains req.host then .forbidden
  else if discovery client req then .discovery
  else if req.host != profile && req.method == "POST" && client.generation.contains req.path then
    if accepts client model req.model then .generate else .wrongModel
  else .forbidden

theorem generation_authorized {client : Client} {model : String} {req : Request}
    (allowed : admit client model req = .generate) :
    req.host ∈ client.hosts ∧ req.host ≠ profile ∧ req.method = "POST" ∧
      req.path ∈ client.generation ∧ accepts client model req.model := by
  unfold admit at allowed
  split at allowed <;> try contradiction
  split at allowed <;> try contradiction
  split at allowed <;> try contradiction
  split at allowed <;> simp_all

/-- The SDK writes only the granted cap and fixed fields into the designated JSON object. -/
def budget : Client → Json
  | .claude => Json.mkObj [("field",.str "max_tokens")]
  | .codex => Json.mkObj [("field",.str "max_output_tokens")]
  | .agy => Json.mkObj [("field",.str "maxOutputTokens"),("parent",.str "request"),
      ("child",.str "generationConfig"),("fixed",Json.mkObj [("candidateCount",toJson 1)])]
  | .opencode => .null

def admission (client : Client) (model : String) (req : Request) : Json :=
  match admit client model req with
  | .forbidden => Json.mkObj [("status",toJson 403)]
  | .wrongModel => Json.mkObj [("status",toJson 400)]
  | .discovery => Json.mkObj [("status",toJson 200)]
  | .generate => Json.mkObj [("status",toJson 200),("budget",budget client)]

def tokens (data : Json) : Option Nat :=
  (get (get data "usage") "output_tokens").getNat?.toOption

/-- Only a terminal response can discharge the reservation. Anthropic sends its
    final cumulative count in the last delta preceding the stop event. -/
def generated (client : Client) (frames : List Json) : Option Nat := do
  let last :: preceding := frames.reverse | none
  let kind := text (get last "type")
  match client with
  | .codex =>
    guard (["response.completed","response.incomplete"].contains kind)
    tokens (get last "response")
  | .claude =>
    if kind == "message" then return ← tokens last
    guard (kind == "message_stop")
    tokens (← preceding.find? (fun f => text (get f "type") == "message_delta"))
  | .agy =>
    let response := get last "response"
    let counts := get (if response == .null then last else response) "usageMetadata"
    let candidates ← (get counts "candidatesTokenCount").getNat?.toOption
    let thoughts := get counts "thoughtsTokenCount"
    if thoughts == .null then return candidates
    return candidates + (← thoughts.getNat?.toOption)
  | .opencode => none

def handle (client : Client) (model : String) (input : Json) : Except String Json := do
  match entries input with
  | [("admit",req)] => return admission client model (← fromJson? req)
  | [("frames",frames)] => return toJson (generated client (← fromJson? frames))
  | [("domains",domains)] => setup client (← fromJson? domains)
  | _ => throw "Unrecognized provider operation"

/-- Direct SDK callers use the same decisions as the worker's live control channel. -/
def decideRequest (input : Json) : Except String Json := do
  let client ← clientOf (← input.getObjValAs? String "client")
  let model ← input.getObjValAs? String "model"
  handle client model (← input.getObjVal? "operation")

end OpenMath.Worker.Provider
