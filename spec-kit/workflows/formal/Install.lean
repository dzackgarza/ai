import Stage

open Lean

namespace OpenMath.Install

open Wire Orchestrator

def reaper : String := "scripts/openmath-cycle-reap"

def repositoryReaper : String := "scripts/repository-issue-cycle-reap"

def installable : List String :=
  [
   ".github/workflows/tests.yml", "dotfiles/systemd/home-clean.service",
   "dotfiles/systemd/home-clean.timer", "dotfiles/systemd/openmath-cycle.service",
   "dotfiles/systemd/rclone-vfs.conf", "dotfiles/systemd/repository-issue-cycle.service",
   "dotfiles/systemd/repository-issue-cycle.timer", "dotfiles/systemd/worker-scratch-clean.service",
   "dotfiles/systemd/worker-scratch-clean.timer", "justfile",
   "opencode/agents/orchestrator.md", "opencode/configs/providers/notes/model-scores.md",
   "opencode/configs/providers/notes/openmathos-provider.md", "opencode/configs/providers/notes/openrouter-model-vetting.md",
   "opencode/configs/providers/openmathos.json", "opencode/configs/providers/openrouter.json",
   "opencode/configs/rate-limit-fallback.json", "opencode/opencode.json",
   "opencode/scripts/build_config.py", "opencode/scripts/maintenance/install-openmath-launcher",
   "opencode/scripts/maintenance/openmath-launch.patch", "opencode/scripts/tests/test_opencode_service_startup.py",
   "opencode/scripts/tests/test_rate_limit_fallback.py", "opencode/scripts/tests/test_rate_limit_fallback_runtime.py",
   "opencode/scripts/tests/test_service_environment.py", "scripts/home-clean",
   "scripts/install-delivered-source",
   "scripts/openmath-cycle-reap", "scripts/openmath-disk-due",
   "scripts/prepare-tree.sh", "scripts/repository-issue-cycle-reap",
   "scripts/speckit", "scripts/speckit-flow", "scripts/speckit-prerequisites", "scripts/systemic_investigation.py",
   "scripts/tests/test_install_delivered_source.py", "scripts/tests/test_native_conflict_resolution.py",
   "scripts/tests/test_openmath_allocate.py",
   "scripts/tests/test_openmath_cycle_reap.py", "scripts/tests/test_openmath_disk_due.py",
   "scripts/tests/openmath_orchestrator_case.py", "scripts/tests/task_fixture.py", "scripts/tests/test_openmath_orchestrator.py",
   "scripts/tests/test_openmath_orchestrator_prerequisites.py", "scripts/tests/test_openmath_orchestrator_recovery.py",
   "scripts/tests/test_openmath_orchestrator_repairs.py", "scripts/tests/test_openmath_orchestrator_waits.py",
   "scripts/tests/test_orchestrator_permissions.py",
   "scripts/tests/test_owner_sdd_gate_options.py", "scripts/tests/test_publication_config_boundary.py",
   "scripts/tests/test_reclaim.py", "scripts/tests/test_refused_pushes.py", "scripts/tests/test_repository_issue_cycle.py",
   "scripts/tests/test_repository_issue_cycle_reap.py", "scripts/tests/test_research_task_workflow.py",
  "scripts/tests/test_returned_units.py", "scripts/tests/test_reviewed_planning.py",
   "scripts/tests/test_systemic_investigation.py", "scripts/tests/test_systemic_operational.py",
   "scripts/tests/test_task_bound_commits.py", "scripts/worker-scratch-clean",
   "spec-kit/workflows/README.md", "spec-kit/workflows/allocator/Allocator.cfg",
   "spec-kit/workflows/allocator/Allocator.tla", "spec-kit/workflows/allocator/NoPrerequisites.cfg",
   "spec-kit/workflows/allocator/NoRefusalRecord.cfg", "spec-kit/workflows/allocator/NoStartedMark.cfg",
   "spec-kit/workflows/allocator/NoStatementGate.cfg", "spec-kit/workflows/allocator/NoStatementSuccessor.cfg",
   "spec-kit/workflows/allocator/NoTaskHold.cfg", "spec-kit/workflows/allocator/UnitHold.cfg",
   "spec-kit/workflows/coordinate-workstream.yml", "spec-kit/workflows/formal/Stage.lean",
   "spec-kit/workflows/mathematical-monograph.yml",
   "spec-kit/workflows/openmath-cycle/DeadHold.cfg", "spec-kit/workflows/openmath-cycle/DeadHold.tla",
   "spec-kit/workflows/openmath-cycle/ExhaustionOnly.cfg", "spec-kit/workflows/openmath-cycle/SuppressedDisk.cfg",
   "spec-kit/workflows/openmath-cycle/Decision.cfg", "spec-kit/workflows/openmath-cycle/HoldDecision.cfg",
   "spec-kit/workflows/openmath-cycle/OldDecision.cfg", "spec-kit/workflows/openmath-cycle/Orchestrator.cfg",
   "spec-kit/workflows/openmath-cycle/Orchestrator.tla", "spec-kit/workflows/openmath-cycle/Prerequisite.cfg",
   "spec-kit/workflows/openmath-orchestrator.yml", "spec-kit/workflows/owner-sdd.yml",
   "spec-kit/workflows/research-task.yml",
   "spec-kit/workflows/review-policies/registry.json", "spec-kit/workflows/review.yml",
   "spec-kit/workflows/source-transfer.yml", "spec-kit/workflows/systemic-investigation.yml",
   "spec-kit/workflows/workflow-design.yml", "spec-kit/workflows/writing.yml",
   "specs/002-task-bound-commits/spec.md", "specs/016-openmath-allocator/debt.md",
   "specs/016-openmath-allocator/plan.md", "specs/016-openmath-allocator/spec.md",
   "specs/049-systemic-issue-investigation/checklists/requirements.md", "specs/049-systemic-issue-investigation/contracts/causal-admission.md",
   "specs/049-systemic-issue-investigation/contracts/cycle-and-migration.md", "specs/049-systemic-issue-investigation/contracts/native-operations.md",
   "specs/049-systemic-issue-investigation/data-model.md",
   "specs/049-systemic-issue-investigation/debt.md", "specs/049-systemic-issue-investigation/plan.md",
   "specs/049-systemic-issue-investigation/quickstart.md", "specs/049-systemic-issue-investigation/research.md",
   "specs/049-systemic-issue-investigation/spec.md", "specs/049-systemic-issue-investigation/plan.json"]

def scopedOnly (changed : List String) : Bool := !changed.isEmpty && changed.all installable.contains

theorem scoped_member {changed : List String} (ok : scopedOnly changed = true) {path : String}
    (member : path ∈ changed) : path ∈ installable := by
  simp only [scopedOnly, Bool.and_eq_true, List.all_eq_true] at ok
  simpa using ok.2 path member

structure Blob where
  content : ByteArray
  mode : Nat

def equal (left right : Option Blob) : Bool :=
  match left, right with
  | none, none => true
  | some a, some b => a.content.data == b.content.data && a.mode == b.mode
  | _, _ => false

def refused {α : Type} (message : String) : IO α := throw (IO.userError message)

def require (condition : Bool) (message : String) : IO Unit :=
  if condition then pure () else refused message

def git (root : String) (args : List String) : IO String := do
  let out ← IO.Process.output { cmd := "git", args := (["-C", root] ++ args).toArray, env := #[("GIT_OPTIONAL_LOCKS", some "0")] }
  if out.exitCode != 0 then
    let line := " ".intercalate args
    refused s!"Command 'git {line}' returned non-zero exit status {out.exitCode}. {strip out.stderr}"
  return out.stdout

def passes (cmd : String) (args : List String) : IO Bool := do
  return (← IO.Process.output { cmd := cmd, args := args.toArray }).exitCode == 0

def clean (root : String) (paths : List String) : IO Bool := do
  return (← git root (["status", "--porcelain", "--untracked-files=all", "--"] ++ paths)).isEmpty

def scratch {α : Type} (parent : String) (work : String → IO α) : IO α := do
  let made ← IO.Process.output { cmd := "mktemp", args := #["-d", "-p", parent] }
  if made.exitCode != 0 then refused (strip made.stderr)
  let directory := strip made.stdout
  try work directory finally IO.FS.removeDirAll directory

def stored (root : String) (args : List String) : IO ByteArray :=
  scratch "/dev/shm" fun directory => do
    let target := directory ++ "/out"
    let out ← IO.Process.output { cmd := "sh", args := (["-c", "out=$1; shift; exec git \"$@\" > \"$out\"", "sh", target, "-C", root] ++ args).toArray }
    if out.exitCode != 0 then refused (strip out.stderr)
    IO.FS.readBinFile target

partial def nodes (sequence : Json) : List Json :=
  (rows (get sequence "nodes")).flatMap fun node => node :: (rows (get node "children")).flatMap nodes

def whole (value : Json) : Option Int :=
  match value with
  | .num found => if found.exponent == 0 then some found.mantissa else none
  | _ => none

def installing (state : Json) : Bool :=
  get state "status" == .str "running" && get state "workflow_id" == .str "owner-sdd"
    && ((text (get state "current_step_id")).splitOn ":").contains "install-delivered"

def nativeState (author : String) : IO Json := do
  let runs : System.FilePath := System.FilePath.mk author / ".specify" / "workflows" / "runs"
  let mut found : List Json := []
  if ← runs.isDir then
    for entry in ← runs.readDir do
      if ← Stage.isFile (entry.path / "state.json") then
        let state ← load (entry.path / "state.json")
        if installing state then
          require (get state "run_id" == .str entry.fileName) "Native run identity mismatch"
          require (whole (get (get state "execution") "version") == some 2) "Unsupported native execution format"
          let leaves := (nodes (get (get state "execution") "sequence")).filter fun node =>
            truthy (get node "active") && !truthy (get node "children")
          require (leaves.length == 1) "Native install occurrence is not unique"
          found := found ++ [state]
  match found with
  | [state] => return state
  | _ => refused "No unique running native install-delivered occurrence"

def receipt (state : Json) (step kind : String) : IO Json := do
  let result := get (get state "step_results") step
  require (get result "status" == .str "completed" && get result "type" == .str kind)
    s!"Missing completed native {step} receipt"
  return get result "output"

def hexadecimal (c : Char) : Bool := c.isDigit || ('a' ≤ c && c ≤ 'f')

def revised (value : String) : Bool := (value.length == 40 || value.length == 64) && value.all hexadecimal

theorem revised_length {value : String} (ok : revised value = true) : value.length = 40 ∨ value.length = 64 := by
  simp only [revised, Bool.and_eq_true, Bool.or_eq_true, beq_iff_eq] at ok
  exact ok.1

def revision (value : Json) : IO String :=
  match value with
  | .str found => if revised found then pure found else refused "Invalid native Git revision"
  | _ => refused "Invalid native Git revision"

def finalData (replaced : List (String × Json)) (data : Json) : Nat → Json
  | 0 => data
  | fuel + 1 =>
    match replaced.lookup (text (get data "commit")) with
    | some next => finalData replaced next fuel
    | none => data

def trailers : String :=
  "--format=%P%n%T%n%(trailers:key=Spec-Kit-Run,valueonly,separator=%x2c)%n%(trailers:key=Spec-Kit-Step,valueonly,separator=%x2c)"

def linesOf (output : String) : List String :=
  let parts := output.splitOn "\n"
  if parts.getLast? == some "" then parts.dropLast else parts

def attributable (author : String) (state : Json) (published : String) : IO (List (String × List (String × String))) := do
  let run := text (get state "run_id")
  let record : System.FilePath := System.FilePath.mk author / ".specify" / "workflows" / "runs" / run / "replaced-units.jsonl"
  let mut replaced : List (String × Json) := []
  if ← Stage.isFile record then
    for line in (← IO.FS.readFile record).splitOn "\n" do
      if !(strip line).isEmpty then
        let row ← IO.ofExcept (Json.parse line)
        replaced := (replaced.filter fun entry => entry.1 != text (get row "replaced")) ++ [(text (get row "replaced"), row)]
  let mut changes : List (String × List (String × String)) := []
  for node in nodes (get (get state "execution") "sequence") do
    let result := get node "result"
    let first := get (get result "output") "data"
    if get node "phase" == .str "done" && get result "status" == .str "completed" && get result "type" == .str "shell"
        && (first matches .obj _) && get first "commit" != .null then
      let data := finalData replaced first (replaced.length + 1)
      let commit ← revision (get data "commit")
      let parent ← revision (get data "parent")
      let tree ← revision (get data "tree")
      let actual := linesOf (← git author ["show", "-s", trailers, commit])
      require (actual.length == 4 && actual.take 3 == [parent, tree, run]
        && ((actual.getD 3 "").splitOn ":").any fun part => part.startsWith "git-commit-")
        s!"Git attribution mismatch: {commit}"
      require (← passes "git" ["-C", author, "merge-base", "--is-ancestor", commit, published])
        s!"Commit {commit} is not in the publication {published}"
      for path in (← git author ["diff", "--name-only", "--no-renames", "-z", parent, commit]).splitOn "\x00" do
        if !path.isEmpty then
          let before := (changes.lookup path).getD []
          changes := (changes.filter fun entry => entry.1 != path) ++ [(path, before ++ [(parent, commit)])]
  return changes

def octal (digits : String) : Nat := digits.foldl (fun total c => total * 8 + (c.toNat - '0'.toNat)) 0

def shownOctal (mode : Nat) : String := String.ofList (Nat.toDigits 8 mode)

def blob (author revision path : String) : IO (Option Blob) := do
  let listed ← git author ["ls-tree", "-z", revision, "--", path]
  if listed.isEmpty then return none
  let entry := (listed.splitOn "\x00").headD ""
  let metadata := (entry.splitOn "\t").headD ""
  let name := "\t".intercalate ((entry.splitOn "\t").drop 1)
  match (metadata.splitOn " ").filter (· != "") with
  | [mode, kind, oid] =>
    require (name == path && kind == "blob" && ["100644", "100755"].contains mode) s!"Not a regular Git source: {path}"
    return some { content := ← stored author ["cat-file", "blob", oid], mode := octal mode % 512 }
  | _ => refused s!"Not a regular Git source: {path}"

def parentOf (path : String) : String := "/".intercalate (path.splitOn "/").dropLast

def nameOf (path : String) : String := (path.splitOn "/").getLastD ""

def readTarget (path : String) : IO (Option Blob) := do
  let parent := parentOf path
  let actual ← (IO.FS.realPath parent).toBaseIO
  require (match actual with
    | .ok found => found.toString == parent
    | .error _ => false) s!"Unsafe target parent: {path}"
  let probe ← IO.Process.output { cmd := "stat", args := #["-c", "%F:%a", "--", path] }
  if probe.exitCode != 0 then
    if (probe.stderr.splitOn "No such file").length > 1 then return none
    refused (strip probe.stderr)
  match (strip probe.stdout).splitOn ":" with
  | [kind, mode] =>
    require (kind.startsWith "regular") s!"Not a regular target: {path}"
    return some { content := ← IO.FS.readBinFile path, mode := octal mode }
  | _ => refused s!"Not a regular target: {path}"

def merge (current base accepted : ByteArray) : IO (Option ByteArray) :=
  scratch "/dev/shm" fun directory => do
    let files := ["current", "base", "accepted"].map fun name => directory ++ "/" ++ name
    for (path, content) in files.zip [current, base, accepted] do
      IO.FS.writeBinFile path content
    let target := directory ++ "/merged"
    let out ← IO.Process.output { cmd := "sh", args := (["-c", "out=$1; shift; exec git merge-file --stdout \"$@\" > \"$out\"", "sh", target] ++ files).toArray }
    if out.exitCode == 0 then return some (← IO.FS.readBinFile target)
    if 1 ≤ out.exitCode && out.exitCode ≤ 127 && out.stderr.isEmpty then return none
    refused s!"Git merge-file failed: {out.stderr}"

def executable (mode : Nat) : Nat := mode &&& 0o111

def mergedMode (current base accepted : Nat) : Option Nat :=
  if base == accepted then some current
  else if executable current == executable base || executable current == executable accepted then
    some (current - executable current + executable accepted)
  else none

theorem mode_kept {current base accepted : Nat} (unchanged : base = accepted) :
    mergedMode current base accepted = some current := by
  simp [mergedMode, unchanged]

def sameBytes (left : Option ByteArray) (right : ByteArray) : Bool :=
  match left with
  | some found => found.data == right.data
  | none => false

def reconcile (path : String) (current base accepted : Option Blob) : IO Blob := do
  let some taken := accepted | refused s!"Source deletion is not scoped installation: {path}"
  let some start := base
    | do
      require (current.isNone || equal current accepted) s!"Conflicting new source: {path}"
      return taken
  let some present := current | refused s!"Missing existing source: {path}"
  let reverse ← merge present.content taken.content start.content
  let settled ← match reverse with
    | some undone => pure (sameBytes (← merge undone start.content taken.content) present.content)
    | none => pure false
  let content ← if settled then pure present.content else do
    let conflict := s!"Conflicting or ambiguous source reconciliation: {path}"
    let some merged ← merge present.content start.content taken.content | refused conflict
    require (sameBytes (← merge merged taken.content start.content) present.content
      && sameBytes (← merge present.content start.content taken.content) merged) conflict
    pure merged
  match mergedMode present.mode start.mode taken.mode with
  | some mode => return { content := content, mode := mode }
  | none => refused s!"Conflicting executable mode: {path}"

def intervals (author name : String) (commits : List (String × String)) : IO (List (Option Blob × Option Blob)) := do
  let mut found : List (Option Blob × Option Blob) := []
  for (parent, commit) in commits do
    let base ← blob author parent name
    let accepted ← blob author commit name
    match found.getLast? with
    | some (first, last) =>
      if equal last base then found := found.dropLast ++ [(first, accepted)] else found := found ++ [(base, accepted)]
    | none => found := found ++ [(base, accepted)]
  return found

def wordy (c : Char) : Bool := c.isAlphanum || c == '_'

def registeredPaths (shown : String) : List String :=
  let pieces := (shown.splitOn "path=").toArray
  (List.range (pieces.size - 1)).filterMap fun index =>
    let before := pieces[index]!
    let after := pieces[index + 1]!
    let value := (after.splitOn ";").headD ""
    if (before.toList.getLast?.any wordy) || (after.splitOn ";").length < 2 || value.isEmpty then none
    else some (strip value)

def resolved (path : String) : IO String := do
  let out ← IO.Process.output { cmd := "realpath", args := #["-m", "--", path] }
  if out.exitCode != 0 then refused (strip out.stderr)
  return strip out.stdout

def systemctl (args : List String) : IO String := do
  let out ← IO.Process.output { cmd := "systemctl", args := (["--user"] ++ args).toArray }
  if out.exitCode != 0 then
    let line := " ".intercalate args
    refused s!"Command 'systemctl --user {line}' returned non-zero exit status {out.exitCode}."
  return out.stdout

def replaced (path : String) (current : Option Blob) (place : String → IO Unit) (changed : String) : IO Unit :=
  scratch (parentOf path) fun directory => do
    let temporary := directory ++ "/" ++ nameOf path
    place temporary
    require (equal (← readTarget path) current) changed
    IO.FS.rename temporary path

def install (author primary published : String) (changes : List (String × List (String × String))) : IO Unit := do
  let names := changes.map (·.1)
  if names.contains reaper then
    let paths := registeredPaths (← systemctl ["show", "openmath-cycle.service", "-p", "ExecStartPre", "--no-pager"])
    let consumed ← match paths with
      | [path] => pure ((← resolved path) == primary ++ "/" ++ reaper)
      | _ => pure false
    require consumed "Registered pre-start does not consume the primary reaper"
  if names.contains repositoryReaper then
    let registered ← systemctl ["show", "repository-issue-cycle.service", "-p", "ExecStart", "--no-pager"]
    require ((registered.splitOn (primary ++ "/" ++ repositoryReaper)).length > 1)
      "Registered repository service does not consume the primary reaper"
  require (← clean author names) "Attributable source differs from published author checkout"
  let contained ← passes "git" ["-C", primary, "merge-base", "--is-ancestor", published, "HEAD"]
  let ordered := changes.mergeSort fun a b => !decide (b.1 < a.1)
  let mut planned : List (String × String × Option Blob × Option Blob) := []
  for (name, commits) in ordered do
    let path := primary ++ "/" ++ name
    let current ← readTarget path
    if contained && (← clean primary [name]) then
      planned := planned ++ [(name, path, current, current)]
    else
      let mut target := current
      for (base, accepted) in ← intervals author name commits do
        target := some (← reconcile name target base accepted)
      planned := planned ++ [(name, path, current, target)]
  for (_, path, current, _) in planned do
    require (equal (← readTarget path) current) "Primary source changed during reconciliation"
  for (_, path, current, target) in planned do
    if !equal current target then
      if let some wanted := target then
        replaced path current (fun temporary => do
          IO.FS.writeBinFile temporary wanted.content
          require (← passes "chmod" [shownOctal wanted.mode, temporary]) s!"Mode not set: {path}")
          s!"Primary source changed: {path}"
  for (_, path, _, target) in planned do
    require (equal (← readTarget path) target) "Scoped installation readback mismatch"
  IO.println s!"Scoped native installation: {published}"
  for (name, path, current, target) in planned do
    match target with
    | none => IO.println s!"{name} deleted verified"
    | some wanted =>
      let outcome := if equal current target then "verified" else "installed"
      IO.println s!"{name} {← fileDigest path} {shownOctal wanted.mode} {outcome}"

def test (flag path : String) : IO Bool := passes "test" [flag, path]

def preparationDigest : String := "00602e63253e915031b2b5981c5dc9aae48211cfe818f7dad926702a2cbdf2ed"

def installPreparation (primary : String) : IO Unit := do
  let home := (← IO.getEnv "HOME").getD ""
  let target := home ++ "/.local/state/rack-working-set-cloud-storage-20261209/prepare-tree.sh"
  let source := primary ++ "/scripts/prepare-tree.sh"
  let linked ← test "-L" target
  if !(← test "-e" target) then
    if !linked then return
  let unit := home ++ "/.config/systemd/user/sage-cloud-runtime.service"
  require (← test "-f" unit) s!"Missing runtime unit: {unit}"
  let settingsDirectory := unit ++ ".d"
  let settings := settingsDirectory ++ "/rclone-vfs.conf"
  let config := primary ++ "/dotfiles/systemd/rclone-vfs.conf"
  let sourced ← test "-f" source
  let configured ← test "-f" config
  require (sourced && configured) "Missing storage producer sources"
  require (!(← test "-L" settingsDirectory)) s!"Unexpected settings directory: {settingsDirectory}"
  let settingsLinked ← test "-L" settings
  let settingsPresent ← test "-e" settings
  if settingsLinked || settingsPresent then
    let agrees ← if settingsLinked then pure ((← resolved settings) == config) else pure false
    require agrees s!"Conflicting runtime settings: {settings}"
  if linked then
    require ((← resolved target) == source) s!"Conflicting preparation link: {target}"
  else
    let original ← readTarget target
    require ((← fileDigest target) == preparationDigest) s!"Unpublished preparation changes: {target}"
    replaced target original (fun temporary => do
      require (← passes "ln" ["-s", source, temporary]) s!"Link not made: {target}")
      s!"Preparation changed: {target}"
  if !settingsLinked then
    if !(← System.FilePath.isDir settingsDirectory) then IO.FS.createDir settingsDirectory
    require (← passes "ln" ["-s", config, settings]) s!"Link not made: {settings}"
  discard <| systemctl ["daemon-reload"]
  let together := (← resolved target) == (← resolved source) && (← resolved settings) == (← resolved config)
  require together "Producer link mismatch"

def delivered (author target : String) : IO UInt32 := do
  let author := (← IO.FS.realPath author).toString
  let primary := (← IO.FS.realPath ((← IO.getEnv "HOME").getD "" ++ "/ai")).toString
  require ((← IO.FS.realPath target).toString == primary) "Unexpected installation target"
  for root in [author, primary] do
    let top := strip (← git root ["rev-parse", "--show-toplevel"])
    require ((← resolved top) == root) s!"Invalid checkout root: {root}"
  let outside := (← IO.getEnv "SPECKIT_WORKFLOW_DIR").isNone && (← IO.getEnv "SPECKIT_WORKFLOW_RUN_ID").isNone
  if outside then
    let whole ← if author == primary then clean primary [] else pure false
    require whole "Full installation requires clean primary checkout"
    installPreparation primary
    return 3
  let state ← nativeState author
  require (get (← receipt state "audit-contribution" "gate") "choice" == .str "aligned")
    "Native contribution was not accepted"
  let push ← receipt state "git-push-audit-contribution" "shell"
  let published ← revision (get (get push "data") "published")
  let pushed ← if whole (get push "exit_code") == some 0 then
      passes "git" ["-C", author, "merge-base", "--is-ancestor", published, "HEAD"] else pure false
  require pushed "Author HEAD does not contain the native publication"
  let changes ← attributable author state published
  if !scopedOnly (changes.map (·.1)) then
    let whole ← if author == primary then clean primary [] else pure false
    require whole "Unrecognized native scope cannot perform full installation from dirty or isolated checkout"
    return 3
  install author primary published changes
  if (changes.map (·.1)).any ["scripts/prepare-tree.sh", "dotfiles/systemd/rclone-vfs.conf"].contains then
    installPreparation primary
  return 0

def attributed (author run published : String) : IO Unit := do
  let state ← load (System.FilePath.mk author / ".specify" / "workflows" / "runs" / run / "state.json")
  let changes ← attributable author state published
  IO.println (Json.mkObj (changes.map fun (path, commits) =>
    (path, toJson (commits.map fun (parent, commit) => [parent, commit])))).compress

def deliverable (exposed : Bool) : List (List String) := if exposed then [["install"]] else []

theorem install_exposed (exposed : Bool) : ["install"] ∈ deliverable exposed ↔ exposed = true := by
  cases exposed <;> decide

def project : IO UInt32 := do
  let shown ← IO.Process.output { cmd := "just", args := #[String.ofList ['-', '-'] ++ "show", "install"] }
  for recipe in deliverable (shown.exitCode == 0) do
    let code ← (← IO.Process.spawn { cmd := "just", args := recipe.toArray }).wait
    if code != 0 then return code
  return 0

def main : List String → IO UInt32
  | ["delivered", author, target] => do
    try delivered author target
    catch error =>
      IO.eprintln s!"Installation refused: {error}"
      return 1
  | ["project"] => project
  | ["scoped"] => do
    IO.println (toJson installable).compress
    return 0
  | ["attributable", author, run, published] => do
    try
      attributed author run published
      return 0
    catch error =>
      IO.eprintln s!"Installation refused: {error}"
      return 1
  | _ => do
    IO.eprintln "usage: flow install delivered AUTHOR TARGET | project | scoped | attributable AUTHOR RUN PUBLISHED"
    return 2

end OpenMath.Install
