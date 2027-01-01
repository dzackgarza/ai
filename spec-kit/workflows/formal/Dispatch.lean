import Holds
import Supervision

open Lean

namespace OpenMath.Dispatch

open Wire Orchestrator Collect Decide

def proceed : String := "Follow only the current authorized step and the displayed recovery instruction. Preserve the original assignment and its acceptance checks. Verify the result at its consumer. Advance only with the required evidence or record the precise external obstacle with speckit-flow block."

def retest : String := "Verify the changed prerequisite in the assigned environment, retest only the original blocked operation and use speckit-flow unblock only with successful consumer evidence. Preserve the original run, disk floor, pins and installations. No new pass or direct cleanup."

def issues : String := "dzackgarza/ai"

def epoch (expected actual : Json) : Bool :=
  Supervision.matchesEpoch (projection expected) (projection actual)

def recoveryMatches (need item approved : Json) (chat : String) : Bool :=
  let id := get item "run_id"
  let row := get (get approved "rows") (text id)
  get need "chat" == get item "holder"
  && (get need "kind" == .str "recover" && get need "run_id" == id
    && get need "repository" == get item "repository" && get need "checkout" == get item "checkout"
    && epoch (need.setObjVal! "holder" (get need "chat")) item
    && has need "ref" && get need "ref" == get (get approved "target_refs") (text id)
    && chat == s!"{project (text (get need "repository"))}/{text (get need "chat")}"
    && epoch item (row.setObjVal! "run_id" id)
    && !truthy (get row "wait"))

theorem matched_holder {need item approved : Json} {chat : String}
    (ok : recoveryMatches need item approved chat = true) :
    (get need "chat" == get item "holder") = true := by
  simp only [recoveryMatches, Bool.and_eq_true] at ok
  exact ok.1

def uncertain (operation evidence : String) : Json :=
  Json.mkObj [("wait", Json.mkObj [("kind", Json.str "uncertain"), ("operation", .str operation),
    ("evidence", .str evidence)])]

def parts (path : String) : List String := (path.splitOn "/").filter fun part => part != "" && part != "."

def staged (checkout run digest : String) : IO String := do
  let key ← sha256 (dumps (Json.arr #[.str checkout, .str run, .str digest]))
  return s!".specify/workflows/recovery-{key}.json"

def said (failure fallback : String) : String :=
  if (strip failure).isEmpty then fallback else strip failure

def deliver (run : System.FilePath) (item approved : Json) (chat : String) (seen : List String) : IO Json := do
  let id := text (get item "run_id")
  let row := get (get approved "rows") id
  let need ← confirm run id
  unless recoveryMatches need item approved chat do
    throw (IO.userError "the approved recovery no longer matches the ordered holder")
  let name := project (text (get item "repository"))
  let mut readback := ""
  let mut line := text (get (get (get approved "preparations") id) "command")
  unless has (get approved "preparations") id do
    let checkout := text (get item "checkout")
    let sibling := !checkout.startsWith "/" && (parts checkout).head? == some ".."
    let attachment := text (get row "attachment")
    let source := text (get row "attachment_file")
    let remote ← if sibling then staged checkout id attachment
      else pure ("/".intercalate (parts checkout ++ [".specify", "workflows", "runs"] ++ parts id ++ ["recovery.json"]))
    let outside := !sibling && (checkout.startsWith "/" || id.startsWith "/"
      || (parts checkout ++ parts id).contains "..")
    if outside || (← fileDigest source) != attachment then
      throw (IO.userError "recovery upload does not match the approved path or content")
    let upload ← IO.Process.output
      { cmd := "timeout", args := #["90", "openmath-status", "files", "put", name, source, remote, "--replace"] }
    if upload.exitCode != 0 then
      return uncertain "recovery.json upload" (said upload.stderr s!"files put exited {upload.exitCode}")
    readback ← IO.FS.withTempDir fun scratch => do
      discard <| timed 90 #["files", "get", name, remote, "--output", (scratch / "recovery.json").toString]
      fileDigest (scratch / "recovery.json")
    if readback != attachment then
      return uncertain "recovery.json readback" s!"readback {readback} differs from {attachment}"
    let holder := text (get item "holder")
    let bound := truthy (get item "bind_holder")
    let bind := if bound then " " ++ join ["--holder", holder] else ""
    let arguments := join ["receive-recovery", checkout, id, if bound then "" else holder, readback]
    let receive := if sibling then s!"~/ai/spec-kit/workflows/formal/.lake/build/bin/flow orchestrator {arguments} && " else ""
    let path := s!".specify/workflows/runs/{id}/recovery.json"
    let verify := join ["printf", "%s\\n", s!"{readback}  {path}"] ++ " | sha256sum -c -"
    let final := quote (if truthy (get item "maintenance") then retest else proceed)
    line := s!"{pull} && cd ~/repo/{quote checkout} && {receive}{verify} && cat {quote path} && speckit-flow next {quote id}{bind} && printf '%s\\n' {final}"
    if (← confirm run id) != need then
      throw (IO.userError "the recovery target changed during transfer")
  let result ← IO.Process.output
      { cmd := "timeout", args := #["90", "openmath-status", "say", "--if-idle", "--json", chat, line] }
  if result.exitCode == 3 then
    return Json.mkObj [("wait", Json.mkObj [("kind", Json.str "writer"), ("operation", "send"),
      ("evidence", .str s!"{chat} became busy before delivery")])]
  let receipt := confirmedReceipt need (toString result.exitCode) result.stdout
  if !truthy receipt || seen.contains (strip (text (get receipt "message_id"))) then
    return uncertain "send"
      (said result.stderr s!"no fresh, confirmed delivery to {chat} (exit {result.exitCode})")
  return if readback.isEmpty then receipt else receipt.setObjVal! "attachment_sha256" (.str readback)

def routed (item wait : Json) : IO Json := do
  let prior := get (get item "prior") "wait"
  unless get wait "kind" == .str "uncertain" && get prior "kind" == .str "uncertain"
      && get prior "operation" == get wait "operation" do
    return wait
  let operation := shown (get wait "operation")
  let evidence := shown (get wait "evidence")
  let cause := (((evidence.splitOn "\n").filter (!blank ·)).getLast?.map strip).getD operation
  let digest := String.ofList ((← sha256 s!"{operation}\n{cause}").toList.take 12)
  let query := s!"q=repo:{issues} is:issue is:open in:title {digest}"
  let found ← IO.Process.output
      { cmd := "timeout", args := #["45", "gh", "api", "-X", "GET", "search/issues", "-f", query, "--jq", ".items[0].html_url // empty"] }
  if found.exitCode != 0 then
    return wait.setObjVal! "routing_error" (.str (said found.stderr "cause search unavailable"))
  let mut url := strip found.stdout
  if url.isEmpty then
    let title := s!"OpenMath cycle: {operation} fails in two consecutive cycles ({digest})"
    let last := String.ofList (evidence.toList.drop (evidence.length - 3000))
    let fence := "```"
    let body := s!"The OpenMath cycle could not deliver the recovery action of run {shown (get item "run_id")} ({shown (get item "repository")}, checkout {shown (get item "checkout")}, step {shown (get item "step")}) in two consecutive cycles. Operation: {operation}.\n\nLast evidence:\n\n{fence}\n{last}\n{fence}\n\nEvery cycle retries the dispatch; this issue is the routed cause until the operation succeeds."
    let created ← IO.Process.output
      { cmd := "timeout", args := #["45", "gh", "api", s!"repos/{issues}/issues", "-f", s!"title={title}", "-f", s!"body={body}",
        "--jq", ".html_url"] }
    url := if created.exitCode == 0 then strip created.stdout else ""
  return if url.isEmpty then wait.setObjVal! "routing_error" "no confirmed issue URL"
    else wait.setObjVal! "filed" (.str url)

def save (path : System.FilePath) (receipts : List (String × Json)) : IO Unit := do
  let pending := path.withExtension "tmp"
  IO.FS.writeFile pending (Json.mkObj receipts).pretty
  IO.FS.rename pending path

def dispatch (run : System.FilePath) : IO Unit := do
  let steps := get (← load (run / "state.json")) "step_results"
  let approved := get (get (get steps "check-dispatch") "output") "data"
  let inspected := get (get (get steps "inspect-holds") "output") "data"
  let held (id : String) : Json :=
    ((rows (get inspected "holds")).reverse.find? fun item => get item "run_id" == .str id).getD .null
  let path := run / "receipts.json"
  let mut receipts : List (String × Json) := []
  if ← path.pathExists then receipts := entries (← load path)
  let mut seen := (rows (get inspected "receipts")).map text
    ++ (entries (get inspected "receipts")).map Prod.fst
  for (id, chat) in entries (get approved "targets") do
    if let some prior := receipts.lookup id then
      if has prior "message_id" then seen := seen ++ [strip (text (get prior "message_id"))]
      continue
    receipts := upsert receipts id (uncertain "dispatch" "interrupted transfer; reconcile the provider log")
    save path receipts
    let result ← try deliver run (held id) approved (text chat) seen
      catch error => pure (uncertain "recovery preflight or transport" (toString error))
    if has result "message_id" then seen := seen ++ [strip (text (get result "message_id"))]
    receipts := upsert receipts id result
    save path receipts
  let mut final : List (String × Json) := []
  for (id, receipt) in receipts do
    unless has receipt "wait" do
      final := final ++ [(id, receipt)]
      continue
    let wait := get receipt "wait"
    let next ← try routed (held id) wait
      catch error => pure (wait.setObjVal! "routing_error" (.str (toString error)))
    final := final ++ [(id, receipt.setObjVal! "wait" next)]
  save path final
  let delivered := final.any fun (_, receipt) => has receipt "message_id"
  IO.println (Json.mkObj [("decision", if delivered then "intervened" else "waiting"),
    ("targets", (entries (get approved "targets")).length)]).compress

def installed (home : String) : String := home ++ "/ai/spec-kit/workflows/formal/.lake/build/bin/flow"

def named (run : String) : Bool := run != "" && run != "." && run != ".." && !run.contains '/'

theorem named_plain {run : String} (ok : named run = true) : run.contains '/' = false := by
  simp only [named, Bool.and_eq_true, Bool.not_eq_true'] at ok
  exact ok.2

def unlinked (path : System.FilePath) : IO Bool := do
  return (← IO.FS.realPath path) == path

def receive (checkout run holder digest : String) : IO Unit := do
  let some home ← IO.getEnv "HOME" | throw (IO.userError "HOME is not set")
  let root ← IO.FS.realPath (home ++ "/repo")
  let here ← IO.FS.realPath (← IO.currentDir)
  let listed ← IO.Process.output
    { cmd := "git", args := #["worktree", "list", "--porcelain", "-z"], cwd := some root }
  let relative ← IO.Process.output
    { cmd := "realpath", args := #["-m", "--relative-to", root.toString, here.toString] }
  if listed.exitCode != 0 || strip relative.stdout != checkout
      || !(listed.stdout.splitOn (String.singleton (Char.ofNat 0))).contains s!"worktree {here}" then
    throw (IO.userError "Recovery requires the assigned Git worktree")
  unless named run do throw (IO.userError "Invalid recovery run")
  let directory := here / ".specify/workflows/runs" / run
  let state := directory / "state.json"
  unless (← state.pathExists) && (← unlinked state) && get (← load state) "run_id" == .str run do
    throw (IO.userError "Recovery requires the assigned native run")
  if holder != "" && strip (← IO.FS.readFile (directory / "holder")) != holder then
    throw (IO.userError "The recovery holder changed")
  let source := root / (← staged checkout run digest)
  unless (← unlinked source) do throw (IO.userError "Recovery cannot follow a link to its attachment")
  if (← fileDigest source) != digest then throw (IO.userError "Recovery attachment changed after readback")
  let value ← load source
  unless get value "schema_version" == .str "speckit.recovery.v1" &&
      get value "run_id" == .str run && get value "checkout" == .str checkout do
    throw (IO.userError "Recovery record differs from the assigned checkout or run")
  let copy := directory / s!"recovery-{digest}.part"
  IO.FS.writeBinFile copy (← IO.FS.readBinFile source)
  IO.FS.rename copy (directory / "recovery.json")
  IO.FS.removeFile source

def held (state expected unit block : String) : IO Bool := do
  let found ← load state
  let .ok wanted := Json.parse expected | return false
  let inputs := get found "inputs"
  return (entries wanted).all (fun (name, value) => get found name == value)
    && get inputs "work_unit" == .str unit && get inputs "block_reason" == .str block

def snapshots (present : Bool × Bool) : List String :=
  (if present.1 then [] else ["lanes"]) ++ (if present.2 then [] else ["allocations"])

theorem snapshot_kept (present : Bool × Bool) :
    ("lanes" ∈ snapshots present ↔ present.1 = false) ∧ ("allocations" ∈ snapshots present ↔ present.2 = false) := by
  rcases present with ⟨_ | _, _ | _⟩ <;> decide

def snapshot (run : System.FilePath) : IO Unit := do
  let lanes := run / "openmath-lanes.json"
  let missing := snapshots (← lanes.pathExists, ← (run / "allocations.json").pathExists)
  if missing.contains "lanes" then IO.FS.writeFile lanes (← IO.Process.run { cmd := (← IO.appPath).toString, args := #["lanes"] })
  if missing.contains "allocations" then
    let program := ((← IO.getEnv "HOME").getD "") ++ "/ai/scripts/speckit-flow"
    let arguments := #["allocate", String.ofList ['-', '-'] ++ "lanes", lanes.toString]
    discard <| IO.Process.run { cmd := program, args := arguments }

def main : List String → IO UInt32
  | ["snapshot", run] => guarded (snapshot run)
  | ["dispatch", run] => guarded (dispatch run)
  | ["receive-recovery", checkout, run, holder, digest] => guarded (receive checkout run holder digest)
  | ["held", state, expected, unit, block] => do
    return if (← held state expected unit block) then 0 else 1
  | arguments => Holds.main arguments

end OpenMath.Dispatch
