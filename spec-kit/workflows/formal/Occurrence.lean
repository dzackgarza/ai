import Investigation

open Lean

namespace OpenMath.Occurrence

open Wire Contract

def unknownOwner (gap : String) : Json :=
  Json.mkObj [("kind", "preserve-unknown-owner"), ("ownership_gap", .str gap)]

def inBound : Json := Json.mkObj [("kind", "preserve-in-bound")]

def declared : Json := Json.mkObj [("kind", "preserve-declared-result")]

def reclaim (route progress : Json) : Json :=
  Json.mkObj [("kind", "reclaim-exhausted"), ("recovery", route),
    ("interrupt_live_turn", get progress "state" == .str "running"),
    ("preserve_source_and_native_evidence", true)]

def atLeast (value limit : Json) : Bool :=
  match value, limit with
  | .num spent, .num allowed => allowed.mantissa * 10 ^ spent.exponent ≤ spent.mantissa * 10 ^ allowed.exponent
  | _, _ => false

def initial (seen : Json) : Json :=
  let place := get seen "occurrence"
  let work := get place "operation"
  let progress := get seen "turn"
  let job := get seen "actual_job"
  if place == .null || get work "kind" != .str "initial-implementation" then
    unknownOwner "parent, holder, native occurrence or operation contract is unknown"
  else if get progress "result" != .null || get progress "blocker" != .null then declared
  else if get progress "state" == .str "ended" then reclaim (get place "recovery") progress
  else if job != .null then
    if !(get job "session_id" == get place "holder" && get job "run" == get place "run"
        && get job "occurrence" == get place "occurrence" && get job "operation" == get work "advance") then
      reclaim (get place "recovery") progress
    else if atLeast (get job "elapsed_seconds") (get (get (get work "advance") "bound") "seconds") then
      reclaim (get place "recovery") progress
    else inBound
  else
    let repeated := get progress "repeated_or_unrelated_activity" == .bool true
    let writes := get progress "scoped_writes_used"
    let remaining := get progress "orientation_complete" == .bool true
      && get progress "owner_surface_inspected" == .bool true && writes == (1 : Json)
      && get progress "advance_attempted" == .bool false
    if remaining && (repeated || get progress "state" != .str "running") then reclaim (get place "recovery") progress
    else if atLeast writes (2 : Json) || repeated then reclaim (get place "recovery") progress
    else inBound

theorem unplaced_unknown {seen : Json} (absent : (get seen "occurrence" == .null) = true) :
    initial seen = unknownOwner "parent, holder, native occurrence or operation contract is unknown" := by
  simp [initial, absent]

def actualJob (seen : Json) : Json :=
  let order := get (get seen "persisted") "contract"
  let tried := get seen "attempted"
  let job := get seen "job"
  if get seen "persisted" == .null || tried == .null || job == .null || get seen "elapsed_seconds" == .null then .null
  else if get job "status" != .str "running" then .null
  else if get tried "session_id" != get order "holder" then .null
  else if get job "sessionID" != get tried "session_id" && get job "childSessionID" != get tried "session_id" then .null
  else Json.mkObj [("session_id", get tried "session_id"), ("run", get tried "run"),
    ("occurrence", get tried "occurrence"), ("kind", get job "kind"), ("status", "running"),
    ("operation", get tried "operation"), ("elapsed_seconds", get seen "elapsed_seconds")]

def persistedDecision (seen : Json) : Json :=
  let order := get (get seen "persisted") "contract"
  if get seen "persisted" == .null || get seen "holder" == .null || get seen "parent" == .null then
    unknownOwner "parent, holder or persisted operation contract is unknown"
  else if get order "kind" != .str "initial-implementation" then
    unknownOwner "persisted operation contract is not an initial implementation contract"
  else if get order "holder" != get seen "holder" then
    unknownOwner "holder differs from the persisted operation contract"
  else if (check session (get order "holder")).toOption.isNone then
    unknownOwner "holder in the persisted operation contract is not a session"
  else initial (Json.mkObj [
    ("occurrence", Json.mkObj [("run", get order "run"), ("occurrence", get order "occurrence"),
      ("holder", get order "holder"), ("parent", get seen "parent"), ("checkout", get order "checkout"),
      ("operation", Json.mkObj [("kind", "initial-implementation"), ("orientation", get order "orientation"),
        ("owner_surface", get order "owner_surface"), ("assigned_paths", get order "assigned_paths"),
        ("advance", get order "advance")]),
      ("recovery", get order "recovery")]),
    ("turn", get seen "turn"), ("actual_job", actualJob seen)])

theorem unowned_unknown {seen : Json} (absent : (get seen "holder" == .null) = true) :
    persistedDecision seen = unknownOwner "parent, holder or persisted operation contract is unknown" := by
  simp [persistedDecision, absent]

def migration (stock : Json) : Json :=
  let roots := rows (get stock "roots")
  let expected : List Json := ["ses_d87057280ffeX3NysMA50wKsMM", "ses_d86ada621ffeaIEjkiTTj5JilP"]
  if roots.all expected.contains && expected.all roots.contains
      && get stock "old_roots_inactive_and_archived" == .bool true
      && get stock "returns_consumed_or_replacements_live" == .bool true
      && get stock "unfinished_owned_automations" == (0 : Json)
      && get stock "attended_unrelated_active_work_preserved" == .bool true
      && get stock "source_preserved" == .bool true then
    Json.mkObj [("kind", "enable-general-timer")]
  else Json.mkObj [("kind", "preserve-legacy-migration"),
    ("reason", "migration preconditions are not all established")]

theorem unpreserved_source_keeps_migration {stock : Json}
    (lost : (get stock "source_preserved" == .bool true) = false) :
    migration stock = Json.mkObj [("kind", "preserve-legacy-migration"),
      ("reason", "migration preconditions are not all established")] := by
  simp [migration, lost]

def input (schema : Schema) : IO Json := do
  IO.ofExcept (check schema (← IO.ofExcept (Json.parse (← (← IO.getStdin).getLine))))

def kept (path : System.FilePath) : IO Json := do
  let saved ← Investigation.read persisted path
  if (← Investigation.stamp (get saved "contract")) != text (get saved "sha256") then
    throw (IO.userError "The persisted operation contract seal does not match")
  return saved

def reported (operation : String) (action : IO Json) : IO UInt32 := do
  try
    IO.println (← action).compress
    return 0
  catch error =>
    IO.eprintln s!"Operation contract {operation} failed: {error}"
    return 1

def main : List String → IO UInt32
  | ["contract"] => reported "contract" (input operation)
  | ["digest"] => reported "digest" do
    return .str (← Investigation.stamp (← input operation))
  | ["persist", path] => reported "persist" do
    let order ← input operation
    let saved := Json.mkObj [("contract", order), ("sha256", .str (← Investigation.stamp order))]
    Investigation.store path saved
    return saved
  | ["load", path] => reported "load" (kept path)
  | ["initial"] => reported "initial" do return initial (← input observedOperation)
  | ["decide"] => reported "decide" do return persistedDecision (← input persistedObservation)
  | ["migration"] => reported "migration" do return migration (← input inventory)
  | _ => do
    IO.eprintln "usage: flow occurrence contract | digest | persist PATH | load PATH | initial | decide | migration"
    return 1

end OpenMath.Occurrence
