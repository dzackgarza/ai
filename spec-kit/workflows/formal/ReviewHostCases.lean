import ReviewRequest
import Stage

/-!
Cases of the review host: the choice of the readers from a report of usage-limits, the final text and
the answer of a client, a reading over several clients, the files that the reader takes, and the
entries that the request program files.
-/

open Lean

namespace OpenMath.ReviewHostCases

open Wire ReviewClients

def kimi : String := "moonshotai/kimi-k3.1-pro"
def deepseek : String := "deepseek/deepseek-v4.1-flash"

def window (used : Nat) (model : Option String := none) (label : String := "5h") : Json :=
  Json.mkObj [("identifier", .str label), ("model", (model.map Json.str).getD .null), ("pct_used", toJson used),
    ("is_exhausted", .bool (decide (used ≥ 100)))]

def pool (provider : String) (windows : List Json) (status : String := "ok") : Json :=
  Json.mkObj [("provider", .str provider), ("status", .str status), ("rows", toJson windows)]

def plan (providers : List Json) (facts : List (String × Json) := []) : List Json :=
  let given := [("providers", toJson providers), ("clients", toJson ["agy", "codex", "claude", "opencode"])]
  match Reviewers.plan (Json.mkObj (given.filter (fun (key, _) => !(facts.map (·.1)).contains key) ++ facts)) with
  | .ok found => rows found
  | .error _ => []

def models (routes : List Json) : List String := routes.map (text ∘ (get · "model"))
def chosen (routes : List Json) : List String := routes.map (text ∘ (get · "client"))

/-! A host with an unreadable Codex and a Gemini week that is nearly spent. -/

def nearlySpent : List Json :=
  [pool "antigravity" [window 8 (some "Gemini Models"), window 99 (some "Gemini Models") "Weekly",
     window 0 (some "Claude and GPT models"), window 87 (some "Claude and GPT models") "Weekly"],
   pool "claude" [] "error", pool "codex" [] "error", pool "openmath" [window 0, window 0 none "7d"]]

#guard (plan nearlySpent).map (fun route => (text (get route "client"), ReviewChat.natural (get route "remaining")))
  == [("agy", 13), ("agy", 1), ("opencode", 100), ("opencode", 100)]
#guard models (plan nearlySpent) == ["claude-opus-5-5", "gemini-4-neon", kimi, deepseek]

/-! Exhaustion is of one pool and one model. -/

def partlySpent : List Json :=
  [pool "antigravity" [window 100 (some "Gemini Models"), window 12 (some "Claude and GPT models")],
   pool "claude" [window 12, window 100 (some "Opus"), window 100 none "Claude (API Spend)"],
   pool "codex" [window 67 none "Codex (7d)"], pool "openmath" [window 1, window 100 none "7d"]]

#guard chosen (plan partlySpent) == ["agy", "claude", "codex"]
#guard chosen (plan partlySpent [("exhausted", toJson ["antigravity/claude"])]) == ["claude", "codex"]
#guard plan partlySpent [("clients", toJson ([] : List String))] == []

/-! The open models read only after Claude, Codex and Neon. -/

#guard models (plan [pool "antigravity" [window 90 (some "Gemini Models"), window 80 (some "Claude and GPT models")],
    pool "claude" [window 70], pool "codex" [window 60], pool "openmath" [window 0]])
  == ["claude-opus-5-5", "claude-sonnet-5-5", "gpt-6.2-sol", "gemini-4-neon", kimi, deepseek]

/-! An ambiguous, failed, unknown or missing limit provisions nothing. -/

#guard plan [pool "antigravity" [window 10 (some "Other Models")], pool "codex" [window 1], pool "codex" [window 100],
    pool "claude" [window 0] "rate_limited", pool "openmath" [Json.mkObj [("pct_used", .null)]],
    pool "chatgpt-pro" [window 0]] == []
#guard plan [pool "codex" [], pool "openmath" [(window 17).setObjVal! "is_exhausted" (.bool true)]] == []

/-! A writer and an earlier reader do not fill the second seat. -/

#guard plan [pool "openmath" [window 10]]
  [("writers", toJson ["Kimi K3.1 Pro <a@example.invalid>"]), ("used", toJson [deepseek])] == []
#guard models (plan [pool "openmath" [window 10]] [("used", toJson [kimi])]) == [deepseek]
#guard plan [pool "openmath" [window 10]] [("exhausted", toJson ["openmath"])] == []

/-- No selected route reads a second time in one reading. -/
theorem selected_is_fresh (input : Json) :
    ∀ found ∈ Reviewers.select input, found.1.model ∉ (rows (get input "used")).map text := by
  intro found member
  simp only [Reviewers.select, List.mem_filterMap] at member
  obtain ⟨route, _, holds⟩ := member
  split at holds
  · rename_i ok
    cases holds
    have fresh := ((Reviewers.eligibility _).mp ok).2.2.2
    simpa using fresh
  · cases holds

/-! The key of the OpenMath OS model stays out of the arguments. -/

#guard (command "opencode" kimi "").map (fun found => found.1.getLast?) == some (some ("openmathos/" ++ kimi))
#guard (command "opencode" kimi "").all fun found => found.1.all (!within "test-only" ·)
#guard ((openmath kimi "test-only").lookup "OPENCODE_CONFIG_CONTENT").map (fun config =>
    get (get (get (get ((Json.parse config).toOption.getD .null) "provider") "openmathos") "options") "apiKey")
  == some (.str "test-only")

/-! Only a complete report is a final text. -/

def commentary : String :=
  "{\"type\":\"item.completed\",\"item\":{\"type\":\"agent_message\",\"text\":\"starting\",\"phase\":\"commentary\"}}"
def finding : String := "{\"type\":\"item.completed\",\"item\":{\"type\":\"agent_message\",\"text\":\"finding\"}}"
def success : String := "{\"is_error\":false,\"subtype\":\"success\",\"result\":\"report\",\"modelUsage\":{\"sonnet\":{}}}"

#guard finalText "codex" "model" commentary == none
#guard finalText "codex" "model" (commentary ++ "\n" ++ finding ++ "\n{\"type\":\"turn.completed\"}") == some "finding"
#guard finalText "agy" "model" "{\"status\":\"SUCCESS\",\"response\":\"report\"}" == some "report"
#guard finalText "claude" "sonnet" success == some "report"
#guard finalText "claude" "other" success == none
#guard finalText "claude" "sonnet" "{\"is_error\":false,\"subtype\":\"success\",\"result\":\"report\"}" == some "report"
#guard finalText "opencode" kimi "{\"type\":\"error\",\"error\":\"no capacity\"}" == none
#guard finalText "opencode" kimi ("{\"type\":\"text\",\"part\":{\"messageID\":\"m1\",\"text\":\"early\"}}\n"
    ++ "{\"type\":\"text\",\"part\":{\"messageID\":\"m2\",\"text\":\"one\"}}\n"
    ++ "{\"type\":\"text\",\"part\":{\"messageID\":\"m2\",\"text\":\"two\"}}\n"
    ++ "{\"type\":\"step_finish\",\"part\":{\"messageID\":\"m2\",\"reason\":\"stop\"}}") == some "one\ntwo"

/-! The register checks the coverage of an answer before a reading reports it. -/

def judged (finding : Bool) : Json :=
  Json.mkObj [("policies", Json.arr #[Json.mkObj (([("policy", .str "P1"), ("result", .str "fail"),
    ("evidence", toJson ["files/a:1"])] : List (String × Json)) ++ if finding then [("finding", .str "wrong value")] else [])])]

def fenced (value : Json) : String := "Review\n```json\n" ++ value.compress ++ "\n```"

#guard answer (fenced (judged true)) (some [.str "P1"]) [] == some (judged true)
#guard answer (fenced (judged true)) (some []) [] == none
#guard answer (fenced (judged true)) (some [.str "P2"]) [] == none
#guard answer (fenced (judged true)) (some [.str "P1", .str "P2"]) [] == none
#guard answer (judged false).compress (some [.str "P1"]) [] == none
#guard answer "the report" none [] == some (.str "the report")
#guard answer " \n" none [] == none
#guard blocks ["```json", "{}", "```", "text", "```json  ", "[1,", "2]", "``` "] == ["{}\n", "[1,\n2]\n"]
#guard blocks ["```json", "{}"] == []

/-! The output of a client names a spent provider. -/

#guard spent "429 quota exceeded: private diagnostic"
#guard spent "Error: Rate-Limit reached"
#guard spent "RESOURCE_EXHAUSTED"
#guard spent "status 429."
#guard !spent "line 1429 of the file"
#guard !spent "rate\nlimit"
#guard reason 1 "429 quota exceeded" == .spent
#guard reason 3 "crash" == .exited 3
#guard reason 0 "no block" == .incomplete

/-! A reading asks for the limits again after a failure and leaves the rest of a spent pool out. -/

abbrev Script := StateM (List (List Json))

def scripted (start : Json → ReviewClients.Step) : World Script where
  now := pure 0
  stamp := pure "2027-01-01T00:00:00Z"
  capacity := fun tried exhausted => modifyGet fun reports => match reports with
    | current :: rest => (.ok (plan current [("used", toJson tried), ("exhausted", toJson exhausted)]), rest)
    | [] => (.error { reason := "usage-limits returned no provider report." }, [])
  start := fun route _ => pure (start route)

def afterFailure : Outcome :=
  (review (scripted fun route =>
      if get route "client" == .str "opencode" then
        ReviewClients.Step.failed (reason 1 "429 quota exceeded: private diagnostic") "429 quota exceeded: private diagnostic"
      else ReviewClients.Step.report (.str "report") "transcript") "digest" [] [] []).run'
    [[pool "openmath" [window 0]], [pool "openmath" [window 0], pool "codex" [window 100], pool "claude" [window 10]]]

#guard afterFailure.report.toOption.map (fun report => (get report "client", get report "model", get report "answer"))
  == some (.str "claude", .str "claude-sonnet-5-5", .str "report")
#guard afterFailure.failures == [Json.mkObj [("client", "opencode"), ("model", .str kimi), ("pool", "openmath"),
  ("reason", "quota exhausted")]]
#guard afterFailure.kept.map (fun kept => (get kept "model", get kept "reason")) == [(.str kimi, .str "quota exhausted")]
#guard afterFailure.kept.all fun kept => within "private diagnostic" (text (get kept "detail"))

/-! A failed copy ends the reading, and its cause stays with the login account. -/

def noSpace : Problem :=
  { reason := "Could not copy the review source.", detail := "rsync: write failed: No space left on device" }

def failedCopy : Outcome :=
  (review (scripted fun _ => ReviewClients.Step.stopped noSpace) "digest" [] [] []).run' [[pool "claude" [window 10]]]

#guard failedCopy.report.toOption == none
#guard (match failedCopy.report with | .error reason => reason == "Could not copy the review source." | .ok _ => false)
#guard failedCopy.kept.map (fun kept => text (get kept "reason")) == ["Could not copy the review source."]
#guard failedCopy.kept.all fun kept => within "No space left on device" (text (get kept "detail"))
#guard failedCopy.failures == []

/-! A reading without eligible routes, and one whose every client fails, end with the public reason. -/

#guard ((review (scripted fun _ => ReviewClients.Step.failed .incomplete "") "digest" [] [] []).run'
    (List.replicate 8 [pool "openmath" [window 0]])).failures.map (text ∘ (get · "model")) == [kimi, deepseek]

/-! The Sandbox Runtime lets a client write in its copy and its home alone. -/

def allowed : Json := settings ["host"] ["/usr"] "/tmp/w" "/tmp/h" (some "/home/login") true

#guard get (get allowed "filesystem") "allowWrite" == toJson ["/tmp/w", "/tmp/h"]
#guard get (get allowed "filesystem") "denyRead" == toJson ["/"]
#guard get (get allowed "network") "allowedDomains" == toJson ["host"]
#guard (rows (get (get allowed "credentials") "files")).map (get · "mode") == [.str "mask"]
#guard (rows (get (get allowed "credentials") "envVars")).map (text ∘ (get · "name"))
  == ["OPENMATH_OS_API_KEY", "OPENCODE_CONFIG_CONTENT"]
#guard (entries (get (settings [] [] "w" "h" none false) "credentials")).isEmpty

/-! The reader takes a text only from a plain file of the owner alone that is at its name. -/

open ReviewChat in
#guard judge 970 { uid := 970, mode := 0o100600, place := "8:1", size := 4, named := 0o100600, held := "8:1" } == .text
open ReviewChat in
#guard judge 970 { uid := 970, mode := 0o100664, place := "8:1", size := 4, named := 0o100664, held := "8:1" } == .foreign
open ReviewChat in
#guard judge 970 { uid := 1000, mode := 0o100600, place := "8:1", size := 4, named := 0o100600, held := "8:1" } == .foreign
open ReviewChat in
#guard judge 970 { uid := 970, mode := 0o40700, place := "8:1", size := 4, named := 0o40700, held := "8:1" } == .foreign
open ReviewChat in
#guard judge 970 { uid := 970, mode := 0o100600, place := "8:1", size := 4, named := 0o120777, held := "8:2" } == .missing
open ReviewChat in
#guard judge 970 { uid := 970, mode := 0o100600, place := "8:1", size := 4, named := 0o100600, held := "8:2" } == .missing
open ReviewChat in
#guard (parts 2 "970 8180 8:1 3\n970 8180 8:2 2\n8180 8:1\n8180 8:2\nonetw".toUTF8).map
    (·.map fun (fact, bytes) => (fact.uid, fact.mode, String.fromUTF8Lossy bytes))
  == some [(970, 0o100600, "one"), (970, 0o100600, "tw")]
open ReviewChat in
#guard (parts 1 "970 8180 8:1 9\n8180 8:1\nshort".toUTF8).isNone
#guard ReviewChat.numbered "1148" == some 1148
#guard ReviewChat.numbered "0" == none
#guard ReviewChat.numbered "1234567" == none
#guard ReviewChat.numbered "12a" == none
#guard ReviewChat.fileName "work.md" && !ReviewChat.fileName ".hidden" && !ReviewChat.fileName "a/b" && !ReviewChat.fileName ""
#guard ReviewChat.prompts (Json.mkObj [("policies", toJson ["P1"]), ("phase", "causal")]) == ["policies.md", "workflow-output.md"]
#guard ReviewChat.prompts (Json.mkObj [("policies", toJson ([] : List String)), ("phase", "plan")]) == ["document.md", "plan.md"]
#guard ReviewChat.prompts (Json.mkObj [("policies", toJson ([] : List String)), ("phase", "contribution")])
  == ["contribution.md", "workflow-output.md"]
#guard ReviewChat.groups 2 [1, 2, 3, 4, 5] == [[1, 2], [3, 4], [5]]

/-! The request program files the reviews that the register does not hold. -/

def found : Json := Json.mkObj [("request", toJson (7 : Nat)), ("reviews", Json.arr #[
  Json.mkObj [("model", "a"), ("answer", "first"), ("client", "agy")],
  Json.mkObj [("model", "b"), ("answer", "second"), ("started", "s"), ("ended", "e"), ("transcript", "t"), ("prompt", "p")]])]

#guard ReviewRequest.filed [Json.mkObj [("form", "review"), ("request", toJson (7 : Nat)), ("reviewer", Json.mkObj [("model", "a")])],
    Json.mkObj [("form", "review"), ("request", toJson (7 : Nat)), ("unfinished", "no quota")],
    Json.mkObj [("form", "review"), ("request", toJson (8 : Nat)), ("reviewer", Json.mkObj [("model", "b")])]] 7 == ["a"]
#guard (ReviewRequest.fresh found ["a"]).map (ReviewRequest.entry (get found "request")) == [Json.mkObj [
  ("request", toJson (7 : Nat)), ("answer", "second"),
  ("reviewer", Json.mkObj [("model", "b"), ("started", "s"), ("ended", "e"), ("transcript", "t"), ("prompt", "p")])]]
#guard ReviewRequest.note "No quota.\nTry later.\n" == "No quota. Try later. The review needs another reading."

def rules := ReviewMaterial.rules

#guard ReviewMaterial.issue "https://github.com/dzackgarza/ai/issues/100#comment" ==
  some "dzackgarza/ai/issues/100"
#guard ReviewMaterial.issue "https://github.com/dzackgarza/../issues/1" == none
#guard ReviewMaterial.classify false "" "git-commit-execute,git-push-execute" == .correction

def stepNames : List String :=
  (Stage.planningSteps ++ Stage.validatingSteps).map fun name => (name.splitOn "git-commit-").getLast!

#guard (rows (get rules "planning_steps")).all fun name => stepNames.contains (text name)
#guard stepNames.all fun name => (rows (get rules "planning_steps")).contains (.str name)
#guard get rules "timing" == .str Stage.timing
#guard get rules "merge_subject" == .str "Merge remote main"

end OpenMath.ReviewHostCases
