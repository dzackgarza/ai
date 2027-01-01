import Dispatch
import Driver
import Stage

open Lean

namespace OpenMath.Returns

open Wire Orchestrator

def refused {α : Type} (message : String) : IO α := throw (IO.userError message)

def has (value : Json) (key : String) : Bool := (value.getObjVal? key).isOk

def without (value : Json) (key : String) : Json :=
  if has value key then Json.mkObj ((entries value).filter fun field => field.1 != key) else value

def same (left right : List String) : Bool := left.all right.contains && right.all left.contains

def sorted (items : List String) : List String := items.mergeSort fun a b => !decide (b < a)

def number : Json → Option Float
  | .num value => some value.toFloat
  | _ => none

def stamp (path : System.FilePath) : IO (Int × Nat) := do
  let modified := (← path.metadata).modified
  return (modified.sec, modified.nsec.toNat)

def millis (path : System.FilePath) : IO Int := do
  let (seconds, rest) ← stamp path
  return seconds * 1000 + rest / 1000000

def moment (value : String) : IO Int := do
  match ← Driver.epoch value with
  | some found => return found
  | none => refused s!"Unreadable time {value}"

def children (directory : System.FilePath) : IO (List System.FilePath) := do
  return (← directory.readDir).toList.map (·.path)

def wordy (c : Char) : Bool := c.isAlphanum || c == '_' || c.toNat > 127

def jobOf (block : String) : Option String :=
  let pieces := (block.splitOn "job ").toArray
  (List.range (pieces.size - 1)).findSome? fun index =>
    let before := pieces[index]!
    let tail := "job ".intercalate (pieces.toList.drop (index + 1))
    let name := tail.toList.takeWhile fun c => c.isLower || c.isDigit
    let next := (tail.toList.drop name.length).head?
    if !(before.toList.getLast?.any wordy) && name.head? == some 'j' && !(next.any wordy) then
      some (String.ofList name) else none

def uncertainOrDelivered (result : Json) : Bool :=
  truthy (get result "delivery") || get (get result "wait") "kind" == .str "uncertain"

def sinceDelivery (delivered entry : Json) : Json :=
  if !truthy delivered then .null
  else if get delivered "step" == get entry "step" && get delivered "updated" == get entry "updated" then .str "unchanged"
  else .str "changed"

/-- The last record of a run names another repository, checkout or work unit than its lane now. -/
def reassigned (prior entry : Json) (repository checkout : String) : Bool :=
  truthy prior && (get prior "repository" != .str repository || get prior "checkout" != .str checkout
    || get prior "work_unit" != get entry "work_unit")

def inspect (cycle : String) : IO Json := do
  let runs : System.FilePath := ".specify/workflows/runs"
  let root := runs / cycle
  let fleet ← load (root / "openmath-lanes.json")
  let plan ← load (root / "allocations.json")
  let decided ← load (root / "plan.json")
  let lanes := (rows (get (← load (root / "facts.json")) "lanes")).map fun lane => (text (get lane "key"), lane)
  let mut returned : List ((Int × Nat) × System.FilePath) := []
  let mut corrections : List (String × Json) := []
  for directory in ← children runs do
    if directory.fileName != some cycle then
      if ← Stage.isFile (directory / "returns.json") then
        returned := returned ++ [(← stamp (directory / "returns.json"), directory)]
    if ← (directory / "corrections").isDir then
      for note in ← children (directory / "corrections") do
        if note.extension == some "json" then
          let correction ← load note
          if !truthy (get correction "verified") then
            corrections := corrections ++ [(note.fileStem.getD "", correction.setObjVal! "path" (.str note.toString))]
  let newest := returned.mergeSort fun a b => a.1.1 > b.1.1 || (a.1.1 == b.1.1 && a.1.2 ≥ b.1.2)
  let mut history : List (String × Json) := []
  let mut receipts : List String := []
  let mut pending : List (String × String) := []
  for (_, directory) in newest do
    let steps := get (← load (directory / "state.json")) "step_results"
    let checked := get steps "check-returns"
    if get checked "status" == .str "completed" then
      for (run, result) in entries (get (get checked "output") "data") do
        history := history ++ [(run, result)]
        if truthy (get result "delivery") then receipts := receipts ++ [text (get result "delivery")]
    else
      let approval := get steps "check-dispatch"
      if get approval "status" == .str "completed" then
        for (run, _) in entries (get (get (get approval "output") "data") "targets") do
          if !history.any (·.1 == run) && !pending.any (·.1 == run) then
            pending := pending ++ [(run, directory.toString)]
  let active := (Cycle.acting (entries (get decided "decisions"))).map fun decision => text (get decision.2 "repository")
  if active.length != active.eraseDups.length then refused "Multiple competing actions for one repository"
  let mut holds : List Json := []
  for key in (rows (get decided "recover")).map text do
    let lane ← match lanes.lookup key with
      | some lane => pure lane
      | none => refused s!"No lane {key}"
    let repository := text (get lane "repository")
    let checkout := text (get lane "checkout")
    let project := get fleet repository
    let decision := get (get decided "decisions") key
    let maintenance := get lane "workflow" == .str "disk-repair"
    let entry ← match (rows (get (get project "lanes") checkout)).filter fun row => get row "run_id" == get lane "run_id" with
      | [entry] => pure entry
      | found => refused s!"{found.length} lanes of {text (get lane "run_id")} in {checkout}"
    let run := text (get entry "run_id")
    let notes := (corrections.filter fun note => note.1 == run && get note.2 "repository" == .str repository
      && get note.2 "checkout" == .str checkout && get note.2 "work_unit" == get entry "work_unit").map (·.2)
    let records := (history.filter (·.1 == run)).map (·.2)
    let prior := records.head?.getD .null
    if reassigned prior entry repository checkout then
      refused ("Changed assignment for " ++ run)
    let stated := get prior "delivered_state"
    let delivered := if truthy prior && truthy (get prior "delivery") && !truthy stated then
      Json.mkObj [("step", get prior "step"), ("updated", get prior "updated")] else stated
    let attempts := fun (field : String) => (records.filter fun result =>
      truthy (get result field) && uncertainOrDelivered result).map fun result => text (get result field)
    let fields : List (String × Json) := [("run_id", get lane "run_id"), ("state", get lane "state"),
      ("work_unit", get lane "work_unit"), ("checkout", .str checkout), ("holder", get decision "chat"),
      ("bind_holder", .bool (get decision "chat" != get lane "holder")), ("repository", .str repository),
      ("issue", if maintenance then .null else get (get plan repository) "issue"), ("step", get entry "step"),
      ("updated", get entry "updated"), ("prior", prior), ("delivered_state", delivered),
      ("since_delivery", sinceDelivery delivered entry), ("corrections", .arr notes.toArray),
      ("maintenance", .bool maintenance),
      ("pending", ((pending.lookup run).map Json.str).getD .null),
      ("attempted", toJson ((records.filter fun result => truthy (get result "evidence_digest")).map fun result =>
        text (get result "evidence_digest"))),
      ("attempted_preparations", toJson (attempts "preparation_digest")),
      ("attempted_attachments", toJson (sorted (attempts "attachment").eraseDups))]
    let operation := get decision "research_operation"
    let extra : List (String × Json) := (if truthy operation then [("research_operation", operation)] else [])
      ++ (if maintenance then [("uid", get (get project "disk") "uid")] else [])
      ++ ((jobOf (text (get entry "block"))).map fun job => [("job", Json.str job)]).getD []
    holds := holds ++ [Json.mkObj (fields ++ extra)]
  let mut resources := Json.mkObj []
  if !holds.isEmpty then
    let meter ← load (root / "meter.json")
    if !truthy (get meter "rows") then refused "Missing team usage"
    let agents ← load (root / "agents.json")
    resources := Json.mkObj [("meter", meter), ("disk", get (← load (root / "resources.json")) "disk"),
      ("agents", .arr ((rows agents).map fun agent => get agent "chat").toArray)]
  return Json.mkObj [("due", .str (if holds.isEmpty then "no" else "yes")), ("holds", .arr holds.toArray),
    ("resources", resources), ("receipts", toJson (sorted receipts.eraseDups))]

def causes : List String := ["partial", "status", "construction", "premise", "review", "tool", "pause", "job", "capacity"]

def waits : List String := ["pause", "dependency", "uncertain", "space", "quota"]

def filled (value : Json) (key : String) : Bool :=
  match get value key with
  | .str stated => !blank stated
  | _ => false

def unchangedFault (item prior : Json) : Option String :=
  let run := text (get item "run_id")
  if !truthy prior || get prior "updated" != get item "updated" || get prior "holder" != get item "holder"
      || truthy (get prior "delivery") || get item "state" != .str "blocked"
      || !same ((rows (get prior "corrections")).map text) ((rows (get item "corrections")).map fun note => text (get note "path")) then
    some ("Inspect the new return for " ++ run)
  else if truthy (get item "pending") || !truthy (get prior "wait")
      || ["writer", "uncertain"].contains (text (get (get prior "wait") "kind")) then
    some ("Reassess the obstacle for " ++ run)
  else none

theorem unchanged_blocked {item prior : Json} (ok : unchangedFault item prior = none) :
    (get item "state" == .str "blocked") = true := by
  unfold unchangedFault at ok
  split at ok
  · cases ok
  · next kept =>
    simp only [Bool.or_eq_true, not_or] at kept
    simpa [bne] using kept.1.2

def holderOf (fleet item : Json) : IO Json := do
  match (rows (get (get fleet (text (get item "repository"))) "chats")).filter fun entry => get entry "chat" == get item "holder" with
  | [holder] => return holder
  | found => refused s!"{found.length} chats named {text (get item "holder")}"

def joined (home name : String) : String :=
  if name == "." then home ++ "/repo/lean-toolchain" else home ++ "/repo/" ++ name ++ "/lean-toolchain"

def preparation (item request : Json) (home payload digest : String) : String × String :=
  let run := text (get item "run_id")
  let checkout := text (get item "checkout")
  let native := s!".specify/workflows/runs/{run}"
  let receipt := native ++ "/preparation-trash-" ++ digest
  let expected := "{" ++ s!"{(Json.str "run_id").compress}: {(Json.str run).compress}, "
    ++ s!"{(Json.str "status").compress}: {(Json.str "paused").compress}, "
    ++ s!"{(Json.str "current_step_id").compress}: {(get item "step").compress}" ++ "}"
  let pins := (entries (get request "pins")).map fun (name, pin) =>
    "test \"$(cat " ++ Decide.quote (joined home name) ++ ")\" = " ++ Decide.quote (text pin)
  let lines := ["set -euo pipefail",
    "if [[ \"$(id -u)\" != " ++ Decide.quote (get item "uid").compress ++ " || \"$HOME\" != " ++ Decide.quote home
      ++ " ]]; then printf \"Refusing preparation: run=%s actual_uid=%s actual_home=%s\\n\" " ++ Decide.quote run
      ++ " \"$(id -u)\" \"$HOME\" >&2; exit 1; fi",
    "cd \"$HOME/repo\"/" ++ Decide.quote checkout,
    Decide.join [Dispatch.installed home, "orchestrator", "held", native ++ "/state.json", expected, text (get item "work_unit"),
      text (get item "block")]]
    ++ pins ++ ["mkdir " ++ Decide.quote receipt, "cd " ++ Decide.quote receipt,
    "printf %s " ++ Decide.quote payload ++ " > bootstrap.sh",
    "printf '%s  %s\\n' " ++ Decide.quote digest ++ " bootstrap.sh | sha256sum -c -",
    "date -u +%FT%TZ > started", "set +e", "bash bootstrap.sh > provider-trash.stdout 2> provider-trash.stderr",
    "result=$?", "set -e", "printf '%s\\n' \"$result\" > provider-trash.exit", "date -u +%FT%TZ > finished",
    "cat provider-trash.stdout", "cat provider-trash.stderr >&2", "printf '%s\\n' " ++ Decide.quote receipt,
    "exit \"$result\""]
  (Decide.join ["bash", "-c", "\n".intercalate lines], receipt)

def prepared (item row prior fleet resources : Json) (run : String) : IO (Json × String) := do
  let home := (← IO.getEnv "HOME").getD ""
  let request := (← IO.FS.realPath (text (get row "prepare_file"))).toString
  let owner := Stage.parentOf request
  let stored ← load (owner ++ "/state.json")
  if Stage.parentOf owner != (← Driver.resolved (home ++ "/ai/.specify/workflows/runs"))
      || get stored "run_id" != .str ((owner.splitOn "/").getLastD "")
      || get (get stored "inputs") "work_unit" != .str "openmath-worker-shared-environment"
      || (request.splitOn "/").getLastD "" != s!"provider-trash-{run}-preparation.json" then
    refused "Use the existing shared-environment owner's preparation authorization"
  let asked ← load request
  if ["run_id", "uid", "repository", "checkout", "holder", "updated", "block", "work_unit", "step"].any
      fun key => get asked key != get item key then
    refused "Preparation must match the original blocked assignment"
  let holder ← holderOf fleet item
  let place := "/workspace/nucleus/work/projects/" ++ text (get (get holder "ref") "project")
  if get asked "ref" != get holder "ref" || get asked "home" != .str place || get asked "operation" != .str "managed-trash"
      || get item "uid" == .null || get item "step" != .str "correct" || !within "trash" (text (get item "block"))
      || get holder "state" != .str "idle" || truthy (get holder "queued") then
    refused "Wrong provider identity or preparation operation"
  let fits := match number (get asked "observed_install_bytes"), number (get (get resources "disk") "available_bytes") with
    | some needed, some available => 0 < needed && needed ≤ available
    | _, _ => false
  if !fits then refused "Preparation does not fit the observed disk"
  let script := owner ++ s!"/provider-trash-{run}-bootstrap.sh"
  let digest ← fileDigest script
  if .str digest != get asked "bootstrap_sha256"
      || ((rows (get item "attempted_preparations")).map text).contains digest
      || (get prior "preparation_digest" == .str digest && uncertainOrDelivered prior) then
    refused "Unapproved or previously attempted preparation"
  let checkout := text (get item "checkout")
  if checkout.startsWith "/" || (checkout.splitOn "/").contains ".." then refused "Invalid original checkout"
  let pins := entries (get asked "pins")
  if !same (pins.map (·.1)) [".", checkout] || !pins.all fun pin => truthy pin.2 then
    refused "Require the original root and assigned checkout pins"
  let (command, receipt) := preparation item asked place (← IO.FS.readFile script) digest
  return (Json.mkObj [("command", .str command), ("receipt", .str receipt), ("sha256", .str digest)], digest)

def retested (item row fleet : Json) (run : String) : IO String := do
  let home := (← IO.getEnv "HOME").getD ""
  let evidence := (← IO.FS.realPath (text (get row "evidence_file"))).toString
  let owner := Stage.parentOf evidence
  let stored ← load (owner ++ "/state.json")
  let base ← Driver.resolved (home ++ "/ai")
  let name := (evidence.splitOn "/").getLastD ""
  let stem := String.ofList (evidence.toList.take (evidence.length - ".stdout".length))
  let ended ← if evidence.endsWith ".stdout" then
      pure (strip (← IO.FS.readFile (stem ++ ".exit")) == "0" && (← millis evidence) > (← moment (text (get item "updated"))))
    else pure false
  if !(owner == base || owner.startsWith (base ++ "/")) || get stored "run_id" != .str ((owner.splitOn "/").getLastD "")
      || get (get stored "inputs") "work_unit" != .str "openmath-worker-shared-environment" || !ended then
    refused ("Use new evidence from the shared environment owner for " ++ run)
  let proof ← Driver.readText evidence
  let digest ← fileDigest evidence
  if get item "uid" == .null || !within (get item "uid").compress proof || !within run proof
      || !within (strip (text (get row "resolution"))) proof || ((rows (get item "attempted")).map text).contains digest then
    refused ("Missing or repeated maintenance evidence for " ++ run)
  let block := text (get item "block")
  if within "trash" block && within "absent launcher" block then
    let holder ← holderOf fleet item
    let place := "/workspace/nucleus/work/projects/" ++ text (get (get holder "ref") "project")
    let trash := s!"run={run} uid={(get item "uid").compress} managed-trash={place}/.local/bin/trash version=0.23.11.10"
    let lines := proof.splitOn "\n"
    if name != s!"provider-prerequisites-{run}.stdout" || !lines.contains trash then
      refused "Managed trash alone is not maintenance readiness"
    let opening := "{" ++ (Json.str "projects").compress ++ ":"
    let compiler := match (lines.find? (·.startsWith opening)).map Json.parse with
      | some (.ok found) => found
      | _ => Json.mkObj []
    let asked ← load (owner ++ s!"/provider-trash-{run}-preparation.json")
    if get asked "ref" != get holder "ref" || get asked "uid" != get item "uid" || get asked "run_id" != .str run
        || get asked "checkout" != get item "checkout"
        || !same ((entries (get asked "pins")).map (·.1)) [".", text (get item "checkout")] then
      refused "Use the original preparation and pinned checkout identities"
    let probe := "Require the actual pinned compiler probe before maintenance retest"
    if get compiler "launcher" != .str (place ++ "/.local/bin/lean") || !truthy (get compiler "shared_release") then
      refused probe
    for (checkout, pin) in entries (get asked "pins") do
      let location := if checkout == "." then place ++ "/repo" else place ++ "/repo/" ++ checkout
      let project := get (get compiler "projects") location
      let release := (((text pin).splitOn ":").getLastD "").dropPrefix "v"
      if get project "pin" != pin || !within s!"version {release}," (text (get project "compiler")) then refused probe
  return digest

structure Approval where
  rows : List (String × Json)
  targets : List (String × String) := []
  refs : List (String × Json) := []
  maintenance : Option String := none
  preparations : List (String × Json) := []
  repositories : List String := []

def stage (item row : Json) : Json :=
  ["repository", "checkout", "work_unit", "holder", "updated", "step"].foldl
    (fun current key => current.setObjVal! key (get item key)) row

def approve (cycle : String) : IO Json := do
  let root : System.FilePath := System.FilePath.mk ".specify/workflows/runs" / cycle
  let inspection := get (get (get (get (← load (root / "state.json")) "step_results") "inspect-holds") "output") "data"
  let holds := rows (get inspection "holds")
  let resources := get inspection "resources"
  let limited := (rows (get (get resources "meter") "rows")).any fun row =>
    ((number (get row "pct_used")).map fun used => decide (used ≥ 100)).getD false
  let fleet ← load (root / "openmath-lanes.json")
  let stated := entries (← load (root / "returns.json"))
  if stated.length != holds.length || !same (stated.map (·.1)) (holds.map fun item => text (get item "run_id")) then
    refused "Account for each inspected assignment exactly once"
  let mut done : Approval := { rows := stated }
  for item in holds do
    let run := text (get item "run_id")
    let prior := get item "prior"
    let given := (done.rows.lookup run).getD .null
    let replace := fun (rows : List (String × Json)) (value : Json) =>
      rows.map fun entry => if entry.1 == run then (run, value) else entry
    if given == .str "unchanged" then
      if let some fault := unchangedFault item prior then refused fault
      done := { done with rows := replace done.rows prior }
    else
      if !causes.contains (text (get given "cause")) then refused ("Identify the cause for " ++ run)
      for field in ["return", "source", "consumer", "owner", "action"] do
        if !filled given field then refused ("Missing " ++ field ++ " for " ++ run)
      if truthy prior && truthy (get prior "delivery") && blank (text (get given "effect")) then
        refused ("Compare the previous intervention with its consumer for " ++ run)
      if !same ((rows (get given "corrections")).map text) ((rows (get item "corrections")).map fun note => text (get note "path")) then
        refused ("Account for the affected corrections for " ++ run)
      if ["delivery", "last_sent", "evidence_digest", "preparation_digest", "attachment", "delivered_state"].any (has given) then
        refused ("Only check-returns records deliveries for " ++ run)
      if (truthy (get item "pending") || get (get prior "wait") "kind" == .str "uncertain")
          && blank (text (get given "reconciliation")) && get (get given "wait") "kind" != .str "uncertain" then
        refused ("Reconcile the interrupted dispatch for " ++ run)
      let mut row := given
      if truthy prior then row := row.setObjVal! "last_sent" (get prior "last_sent")
      if truthy (get item "delivered_state") then row := row.setObjVal! "delivered_state" (get item "delivered_state")
      let attachmentFile := text (get row "attachment_file")
      let send := get row "send" == .bool true
      row := without (without row "attachment_file") "send"
      if send then
        let writes := get row "writes"
        if !(writes matches .arr _) || (rows writes).isEmpty || !(rows writes).all fun path =>
            match path with
            | .str value => !blank value
            | _ => false then
          refused ("Name the files that the sent operation writes for " ++ run)
        if done.repositories.contains (text (get item "repository")) then
          refused ("A repository already has a selected agent for " ++ run)
        if has row "wait" || ["pause", "capacity"].contains (text (get row "cause")) then
          refused ("Conflicting or ineligible dispatch for " ++ run)
        let preparing := truthy (get row "prepare_file")
        if get row "action" == .str "unchanged" || get row "action" == get row "last_sent" then
          refused ("Repeated intervention for " ++ run)
        if preparing then
          if !attachmentFile.isEmpty then
            refused ("A preparation sends its checked command, not an attachment, for " ++ run)
        else
          if attachmentFile.isEmpty then refused ("Give the complete attachment_file for " ++ run)
          let attachment := (← IO.FS.realPath attachmentFile).toString
          if Stage.parentOf attachment != (← Driver.resolved (root / "attachments").toString) || !(← Stage.isFile attachment) then
            refused ("Write the attachment under this cycle's attachments directory for " ++ run)
          unless (← Orchestrator.load attachment) == Holds.recoveryBody item row do
            refused ("Recovery attachment differs from the assigned action for " ++ run)
          let digest ← fileDigest attachment
          if ((rows (get item "attempted_attachments")).map text).contains digest then
            refused ("Repeated attachment for " ++ run)
          row := (row.setObjVal! "attachment" (.str digest)).setObjVal! "attachment_file" (.str attachment)
        if preparing && (!truthy (get item "maintenance") || get item "state" != .str "blocked" || get row "cause" != .str "tool"
            || truthy (get row "resolution") || truthy (get row "evidence_file") || truthy (get item "pending")) then
          refused "Preparation is installation only for a blocked maintenance holder"
        if get item "state" == .str "blocked" && !preparing && blank (text (get row "resolution")) then
          refused ("Missing prerequisite evidence for " ++ run)
        let chat := "/".intercalate (((text (get item "repository")).splitOn "/").drop 1) ++ "/" ++ text (get item "holder")
        if limited then refused ("No measured usage capacity for " ++ run)
        if done.targets.any (·.2 == chat) then refused ("Holder already selected for " ++ run)
        if preparing then
          if done.maintenance.isSome || !done.preparations.isEmpty then refused "Only one maintenance operation across the VM"
          let (record, digest) ← prepared item row prior fleet resources run
          done := { done with preparations := done.preparations ++ [(run, record)] }
          row := row.setObjVal! "preparation_digest" (.str digest)
        else if truthy (get item "maintenance") then
          if done.maintenance.isSome || !done.preparations.isEmpty || !truthy (get row "evidence_file") then
            refused "One maintenance retest requires new provider evidence"
          row := row.setObjVal! "evidence_digest" (.str (← retested item row fleet run))
          done := { done with maintenance := some run }
        let holder ← holderOf fleet item
        done := { done with refs := done.refs ++ [(run, get holder "ref")] }
        done := { done with targets := done.targets ++ [(run, chat)] }
        done := { done with repositories := done.repositories ++ [text (get item "repository")] }
      done := { done with rows := replace done.rows (stage item row) }
  for item in holds do
    let run := text (get item "run_id")
    if !done.targets.any (·.1 == run) then
      let wait := get ((done.rows.lookup run).getD .null) "wait"
      let kind := text (get wait "kind")
      if !waits.contains kind || !filled wait "operation" || !filled wait "evidence" then
        refused ("Missing delivery or immediate obstacle for " ++ run)
      let fits := match number (get wait "required_bytes"), number (get (get resources "disk") "available_bytes") with
        | some needed, some available => needed ≤ available
        | none, some available => 0 ≤ available
        | _, none => false
      if kind == "space" && fits then refused ("The current operation fits on disk for " ++ run)
      if kind == "quota" && !limited then refused ("Capacity remains for " ++ run)
  return Json.mkObj [("rows", Json.mkObj done.rows),
    ("targets", Json.mkObj (done.targets.map fun target => (target.1, Json.str target.2))),
    ("target_refs", Json.mkObj done.refs), ("maintenance", (done.maintenance.map Json.str).getD .null),
    ("preparations", Json.mkObj done.preparations)]

def agrees (sent : Bool) (decision : String) : Bool := sent == (decision == "intervened")

theorem agrees_intervened {sent : Bool} {decision : String} (ok : agrees sent decision = true) :
    sent = true ↔ decision = "intervened" := by
  unfold agrees at ok
  cases sent <;> simp_all

def reconcile (cycle decision : String) : IO Json := do
  let root : System.FilePath := System.FilePath.mk ".specify/workflows/runs" / cycle
  let steps := get (← load (root / "state.json")) "step_results"
  let approved := get (get (get steps "check-dispatch") "output") "data"
  let inspected := get (get (get steps "inspect-holds") "output") "data"
  let targets := entries (get approved "targets")
  let receipts ← load (root / "receipts.json")
  if !same ((entries receipts).map (·.1)) (targets.map (·.1)) then
    refused "Reconcile every approved target and only those targets"
  let mut seen := (rows (get inspected "receipts")).map text
  let mut result := entries (get approved "rows")
  let mut sent := false
  for (run, _) in targets do
    let receipt := get receipts run
    let mut row := (result.lookup run).getD .null
    if has receipt "wait" then
      let mut wait := get receipt "wait"
      if has receipt "message_id"
          || !["uncertain", "pause", "dependency", "agents", "quota", "writer", "space"].contains (text (get wait "kind"))
          || !filled wait "operation" || !filled wait "evidence" then
        refused ("Identify the changed condition for " ++ run)
      let prior := ((rows (get inspected "holds")).find? fun item => get item "run_id" == .str run).map fun item =>
        get (get item "prior") "wait"
      let before := prior.getD .null
      let filed := match get wait "filed" with
        | .str value => value
        | _ => ""
      if get wait "kind" == .str "uncertain" && get before "kind" == .str "uncertain"
          && get before "operation" == get wait "operation" && !filed.startsWith "https://" then
        wait := wait.setObjVal! "escalate" (.str "engineering")
      row := row.setObjVal! "wait" wait
      if get wait "kind" != .str "uncertain" then row := without row "evidence_digest"
    else
      if get receipt "outcome" != .str "delivered" || get receipt "chat" != get (get approved "target_refs") run then
        refused ("Confirm delivery to the approved holder for " ++ run)
      let delivery := strip (text (get receipt "message_id"))
      if delivery.isEmpty || seen.contains delivery then refused ("Supply a distinct confirmed delivery for " ++ run)
      if has row "attachment" && get receipt "attachment_sha256" != get row "attachment" then
        refused ("The recovery.json readback is not the approved attachment for " ++ run)
      seen := seen ++ [delivery]
      row := ((row.setObjVal! "delivery" (.str delivery)).setObjVal! "last_sent" (get row "action")).setObjVal!
        "delivered_state" (Json.mkObj [("step", get row "step"), ("updated", get row "updated")])
      sent := true
    result := result.map fun entry => if entry.1 == run then (run, row) else entry
  if !agrees sent decision then refused "The recovery decision must agree with actual deliveries"
  return Json.mkObj result

def printed (action : IO Json) : IO UInt32 := do
  try
    IO.println (← action).compress
    return 0
  catch error =>
    IO.eprintln error
    return 1

def main : List String → IO UInt32
  | ["inspect-holds", cycle] => printed (inspect cycle)
  | ["check-dispatch", cycle] => printed (approve cycle)
  | ["check-returns", cycle, decision] => printed (reconcile cycle decision)
  | arguments => Dispatch.main arguments

end OpenMath.Returns
