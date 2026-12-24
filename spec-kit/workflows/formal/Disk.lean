import Lean.Data.Json

open Lean

namespace OpenMath.Disk

structure Usage where
  total : Nat
  used : Nat
  free : Nat

def tenths (part whole : Nat) : Nat := (10 * part + whole / 2) / whole

def Usage.percent (u : Usage) : Nat := tenths (100 * u.used) u.total

def due (u : Usage) (trigger copies : Nat) : Bool :=
  decide (10 * trigger < u.percent) || copies != 0

def met (u : Usage) (target : Nat) : Bool := decide (u.percent ≤ 10 * target)

def runTrash (root path : System.FilePath) (pathLink rootLink : Bool) : Bool :=
  !pathLink && !rootLink && path.parent == some root

theorem met_iff_not_due (u : Usage) (percent : Nat) : met u percent = !due u percent 0 := by
  simp only [met, due, bne_self_eq_false, Bool.or_false]
  by_cases h : u.percent ≤ 10 * percent
  · simp [h, Nat.not_lt.mpr h]
  · simp [h, Nat.lt_of_not_le h]

theorem copy_is_due (u : Usage) (trigger : Nat) {copies : Nat} (present : copies ≠ 0) :
    due u trigger copies = true := by
  simp [due, present]

theorem met_after_release {before after : Usage} {target : Nat}
    (same : after.total = before.total) (less : after.used ≤ before.used)
    (ok : met before target) : met after target := by
  have before_ok : before.percent ≤ 10 * target := by simpa [met] using ok
  have bound : after.percent ≤ before.percent := by
    simp only [Usage.percent, tenths, same]
    exact Nat.div_le_div_right (by omega)
  simpa [met] using Nat.le_trans bound before_ok

theorem run_trash_below {root path : System.FilePath} {pathLink rootLink : Bool}
    (ok : runTrash root path pathLink rootLink) :
    path.parent = some root ∧ pathLink = false ∧ rootLink = false := by
  simp only [runTrash, Bool.and_eq_true, Bool.not_eq_true', beq_iff_eq] at ok
  exact ⟨ok.2, ok.1.1, ok.1.2⟩

def shared := "openmath-env"

def patterns := ["*/.elan", "*/.cache/sage-image", "*/.lake/packages", "*/.TinyTeX", "*/texlive"]

def run (cmd : String) (args : Array String) (cwd : Option System.FilePath := none) :
    IO IO.Process.Output :=
  IO.Process.output { cmd, args, cwd }

def checked (cmd : String) (args : Array String) (cwd : Option System.FilePath := none) :
    IO String := do
  let out ← run cmd args cwd
  if out.exitCode != 0 then throw (IO.userError s!"{cmd} failed: {out.stderr}")
  return out.stdout

def lines (s : String) : List String := (s.splitOn "\n").filter (· != "")

def fields (s : String) : List String := (s.splitOn " ").filter (· != "")

def number (s : String) : IO Nat :=
  match (toString s.trimAscii).toNat? with
  | some n => pure n
  | none => throw (IO.userError s!"Not a number: {s}")

def home : IO System.FilePath := do
  let some path ← IO.getEnv "HOME" | throw (IO.userError "HOME is not set")
  return path

def uid : IO Nat := do number (← checked "/usr/bin/id" #["-u"])

def usage : IO Usage := do
  let out ← checked "df" #["-B1", "--output=size,used,avail", (← home).toString]
  match (lines out).getLast?.map fields with
  | some [total, used, free] => return { total := ← number total, used := ← number used, free := ← number free }
  | _ => throw (IO.userError s!"Unexpected df output: {out}")

def decimal (n : Nat) : Json := .num ⟨n, 1⟩

def gib (bytes : Nat) : Json := decimal (tenths bytes (1 <<< 30))

def size (path : String) : IO Nat := do
  number ((← checked "du" #["-sB1", path]).splitOn "\t").head!

def owners (paths : List String) : IO (List Nat) := do
  if paths.isEmpty then return []
  (lines (← checked "stat" (#["-c", "%u", "--"] ++ paths.toArray))).mapM number

def store (path : String) (bytes owner : Nat) : Json :=
  Json.mkObj [("path", path), ("bytes", bytes), ("gib", gib bytes), ("uid", owner)]

def copies (homes : System.FilePath) : IO (List Json) := do
  let alternatives := ((patterns.map fun pattern => ["-o", "-path", pattern]).flatten).drop 1
  let found ← run "find" (#[homes.toString, "-mindepth", "2", "-name", shared, "-prune", "-o",
    "-type", "d", "("] ++ alternatives.toArray ++ #[")", "-prune", "-print"])
  let paths := (lines found.stdout).mergeSort fun a b => !decide (b < a)
  ((paths.zip (← owners paths)).mapM fun (path, owner) => do return store path (← size path) owner)

def publish (report : Json) : IO Unit := do
  let repository := (← home) / "repo"
  let path := repository / ".specify/workflows/disk.json"
  if (← run "git" #["check-ignore", "-q", path.toString] repository).exitCode != 0 then
    let common ← checked "git" #["rev-parse", "--path-format=absolute", "--git-common-dir"] repository
    IO.FS.withFile (System.FilePath.mk (toString common.trimAscii) / "info/exclude") .append
      fun handle => handle.putStr "\n/.specify/workflows/disk.json\n"
  IO.FS.createDirAll (repository / ".specify/workflows")
  IO.FS.writeFile path (report.pretty ++ "\n")

def measure (least trigger : Nat) : IO Json := do
  let home ← home
  let some homes := home.parent | throw (IO.userError s!"{home} has no parent")
  let some top := homes.parent | throw (IO.userError s!"{homes} has no parent")
  let roots := [homes, top / "home"]
  let mut kept : List (String × Nat) := []
  let mut unreadable := 0
  for root in roots do
    if (← run "test" #["-r", root.toString, "-a", "-x", root.toString]).exitCode != 0 then
      throw (IO.userError s!"{root} cannot be listed, so its stores cannot be measured.")
    let listing ← run "du" #["-B1", "-d", "4", root.toString]
    unreadable := unreadable + (lines listing.stderr).length
    for line in lines listing.stdout do
      match line.splitOn "\t" with
      | bytes :: path =>
        let bytes ← number bytes
        if least ≤ bytes then kept := kept ++ [("\t".intercalate path, bytes)]
      | [] => pure ()
  let sorted := kept.mergeSort fun a b => !decide (b.1 < a.1)
  let stores := ((sorted.zip (← owners (sorted.map Prod.fst))).map fun ((path, bytes), owner) =>
    store path bytes owner)
  let u ← usage
  let listed ← copies homes
  let report := Json.mkObj [
    ("time", toString (← checked "date" #["-u", "+%Y-%m-%dT%H:%M:%S+00:00"]).trimAscii),
    ("uid", ← uid),
    ("roots", toJson (roots.map (·.toString))),
    ("free_gib", gib u.free),
    ("used_gib", gib u.used),
    ("used_percent", decimal u.percent),
    ("unreadable", unreadable),
    ("stores", Json.arr stores.toArray),
    ("copies", Json.arr listed.toArray),
    ("due", if due u trigger listed.length then "yes" else "no")]
  publish report
  return report

def floor (percent : Nat) : IO Json := do
  let u ← usage
  return Json.mkObj [
    ("used_percent", decimal u.percent), ("target_percent", percent), ("free_gib", gib u.free),
    ("met", if met u percent then "yes" else "no")]

def link (path : System.FilePath) : IO Bool := do
  try
    return (← path.symlinkMetadata).type == .symlink
  catch _ =>
    return false

def installed (tool : String) : IO Bool := do
  let directories := ((← IO.getEnv "PATH").getD "").splitOn ":"
  directories.anyM fun directory => (System.FilePath.mk directory / tool).pathExists

/-- What is left in a trash directory after it was emptied. The directories `files` and `info` belong to trash. -/
def unregistered (root : System.FilePath) : IO (List String) := do
  if !(← root.pathExists) then return []
  let mut found := []
  for entry in ← root.readDir do
    if ["files", "info"].contains entry.fileName && (← entry.path.isDir) then
      found := found ++ (← entry.path.readDir).toList.map (·.path.toString)
    else found := found ++ [entry.path.toString]
  return found.mergeSort fun a b => Decidable.decide (a ≤ b)

def empty (directory : String) : IO Json := do
  let root := (← home) / ".local/share/disk-repair-trash"
  let path : System.FilePath := directory
  if !runTrash root path (← link path) (← link root) then
    throw (IO.userError s!"{path} is not a run trash directory directly below {root}.")
  if !(← path.pathExists) then
    return Json.mkObj [("path", directory), ("emptied_bytes", (0 : Nat))]
  if !(← installed "trash-empty") then
    throw (IO.userError
      s!"trash-empty is not installed for uid {← uid}; the trashed files remain in {path}.")
  let before ← size directory
  discard <| checked "trash-empty" #["--trash-dir", directory, "-f"]
  let left ← unregistered path
  if !left.isEmpty then
    throw (IO.userError <| s!"trash-empty kept {", ".intercalate left}, because trash did not put them there. "
      ++ s!"Move each one with trash --trash-dir {directory}, and resume.")
  return Json.mkObj [("path", directory), ("emptied_bytes", before - (← size directory))]

def present (path : System.FilePath) : IO Bool := do
  match ← path.metadata.toBaseIO with
  | .ok data => return data.type == .file
  | .error _ => return false

def within (part whole : String) : Bool := (whole.splitOn part).length > 1

def probed (lean project expected : String) : IO Json := do
  if !(← present lean) then return Json.mkObj [("unavailable", .str lean)]
  let probe ← IO.Process.output { cmd := "timeout", args := #["30", lean, "--version"], cwd := project }
  if probe.exitCode == 124 then throw (IO.userError s!"{lean} gave no version in 30 seconds")
  let release := ((expected.splitOn ":").getLastD "").dropPrefix "v"
  if probe.exitCode != 0 || !within s!"version {release}," probe.stdout then
    let shown := if probe.stderr.isEmpty then probe.stdout else probe.stderr
    return Json.mkObj [("unavailable", .str (String.ofList (shown.toList.drop (shown.length - 800))))]
  return Json.mkObj [("pin", .str expected), ("compiler", .str (toString probe.stdout.trimAscii))]

def kept (before now : List (String × Json)) : Option String :=
  (before.find? fun (project, record) =>
    (record.getObjVal? "compiler").isOk && now.lookup project != some record).map fun (project, _) =>
      s!"Lost the pinned compiler in {project}: {((now.lookup project).getD .null).compress}"

theorem kept_compilers {before now : List (String × Json)} (none : kept before now = none)
    {project : String} {record : Json} (listed : (project, record) ∈ before)
    (compiled : (record.getObjVal? "compiler").isOk = true) : (now.lookup project == some record) = true := by
  unfold kept at none
  have absent := List.find?_eq_none.mp (Option.map_eq_none_iff.mp none) (project, record) listed
  simpa [compiled, bne] using absent

def compilers (phase run : String) : IO Json := do
  let home := (← IO.getEnv "HOME").getD ""
  let mut result : List (String × Json) := []
  for project in [home ++ "/repo", home ++ "/gitclones/lean-categories"] do
    let pin : System.FilePath := project ++ "/lean-toolchain"
    if ← present pin then
      let expected := toString (← IO.FS.readFile pin).trimAscii
      result := result ++ [(project, ← probed (home ++ "/.local/bin/lean") project expected)]
  if phase == "after" then
    let state ← IO.ofExcept (Json.parse (← IO.FS.readFile s!".specify/workflows/runs/{run}/state.json"))
    let prior ← IO.ofExcept do
      let steps ← state.getObjVal? "step_results"
      let step ← steps.getObjVal? "compiler-before"
      let output ← step.getObjVal? "output"
      let data ← output.getObjVal? "data"
      let projects ← data.getObjVal? "projects"
      projects.getObj?
    if let some lost := kept prior.toList result then throw (IO.userError lost)
  return Json.mkObj [("projects", Json.mkObj result)]

def command : List String → IO Json
  | ["compilers", phase, run] => compilers phase run
  | ["measure", least, trigger] => do measure (← number least) (← number trigger)
  | ["floor", percent] => do floor (← number percent)
  | ["empty", directory] => empty directory
  | _ => throw (IO.userError
      ("usage: flow disk measure BYTES PERCENT | flow disk floor PERCENT | flow disk empty DIRECTORY"
        ++ " | flow disk compilers PHASE RUN"))

def main (arguments : List String) : IO UInt32 := do
  try
    IO.println (← command arguments).pretty
    return 0
  catch error =>
    IO.eprintln error
    return 1

end OpenMath.Disk
