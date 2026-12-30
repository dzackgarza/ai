import DecisionTree
import Register

open Lean

namespace OpenMath.Reviewers

open Wire

structure Route where
  provider : String
  client : String
  model : String
  deriving ToJson

/-- The order of this list is the order of selection: Claude, Codex, Neon, and the open models last. -/
def routes : List Route :=
  [⟨"antigravity", "agy", "claude-opus-5-5"⟩,
   ⟨"claude", "claude", "claude-sonnet-5-5"⟩,
   ⟨"codex", "codex", "gpt-6.2-sol"⟩,
   ⟨"antigravity", "agy", "gemini-4-neon"⟩,
   ⟨"openmath", "opencode", "moonshotai/kimi-k3.1-pro"⟩,
   ⟨"openmath", "opencode", "deepseek/deepseek-v4.1-flash"⟩]

def pool (r : Route) : String :=
  if r.client == "agy" then "antigravity/" ++ (r.model.splitOn "-").headD "" else r.provider

def applies (r : Route) (row : Json) : Bool :=
  let model := text (get row "model") |>.toLower
  let label := text (get row "identifier") |>.toLower
  if label.contains "spend" then false
  else if model.isEmpty then true
  else if r.client == "agy" && model == "gemini models" then r.model.startsWith "gemini"
  else if r.client == "agy" && model == "claude and gpt models" then r.model.startsWith "claude"
  else if r.client == "agy" && model.contains "neon" then r.model.contains "neon" && model.contains "high"
  else if r.client == "claude" then model.contains "sonnet"
  else (Clerk.plain r.model).contains (Clerk.plain model)

def remaining (r : Route) (providers : List Json) : Nat := Id.run do
  let [snapshot] := providers.filter (fun p => get p "provider" == .str r.provider) | return 0
  if get snapshot "status" != .str "ok" then return 0
  let windows := (rows (get snapshot "rows")).filter (applies r)
  if windows.isEmpty then return 0
  return windows.foldl (fun left row =>
    let used := (get row "pct_used").getNat?.toOption.getD 100
    if get row "is_exhausted" == .bool false then min left (100 - used) else 0) 100

inductive Fact where
  | installed | hasQuota | independent | fresh

def eligible : DecisionTree Fact Bool :=
  .ask .installed (.ask .hasQuota (.ask .independent (.ask .fresh (.leaf true) (.leaf false))
    (.leaf false)) (.leaf false)) (.leaf false)

theorem eligibility (read : Fact → Bool) :
    eligible.eval read = true ↔ read .installed ∧ read .hasQuota ∧ read .independent ∧ read .fresh := by
  simp [eligible]

def select (input : Json) : List (Route × Nat) :=
  let names := fun key => (rows (get input key)).map text
  routes.filterMap fun r =>
    let left := remaining r (rows (get input "providers"))
    let ok := eligible.eval fun
      | .installed => (names "clients").contains r.client
      | .hasQuota => left > 0 && !(names "exhausted").contains (pool r)
      | .independent => !Clerk.wrote (names "writers") r.model &&
          !(r.model == "gemini-4-neon" && Clerk.wrote (names "writers") "Gemini Neon")
      | .fresh => !(names "used").contains r.model
    if ok then some (r, left) else none

def plan (input : Json) : Except String Json :=
  .ok (toJson ((select input).map fun (r, left) =>
    (toJson r).mergeObj (Json.mkObj [("pool", .str (pool r)), ("remaining", toJson left)])))

end OpenMath.Reviewers
