import Orchestrator
import Wire

open Lean

namespace OpenMath.Manifest

open Wire

def package : String := "extensions/mathematical-research/workflows"

def formal (repo : System.FilePath) : System.FilePath := repo / "spec-kit" / "workflows" / "formal"

def shared (repo : System.FilePath) : System.FilePath := repo / "spec-kit" / "workflows"

def vendor : String := ".specify/workflows/speckit/workflow.yml"

def model : String := "spec-kit/workflows/openmath-cycle/Orchestrator.tla"

def table : String := "spec-kit/workflows/formal/Table.lean"

def sorted (items : List String) : List String := (items.toArray.qsort (· < ·)).toList

def names (directory : System.FilePath) (extensions : List String) : IO (List String) := do
  if !(← directory.isDir) then return []
  let found := (← directory.readDir).toList.filter fun entry =>
    extensions.contains (entry.path.extension.getD "")
  return sorted (found.map (·.fileName))

def digests (paths : List System.FilePath) : IO (List String) := do
  if paths.isEmpty then return []
  let out ← IO.Process.output { cmd := "sha256sum", args := (paths.map (·.toString)).toArray }
  if out.exitCode != 0 then throw (IO.userError s!"sha256sum failed: {out.stderr}")
  return ((out.stdout.splitOn "\n").filter (!blank ·)).map fun line => (line.splitOn " ").headD ""

def record (base : System.FilePath) (listed : List String) : IO Json := do
  let found ← digests (listed.map fun (name : String) => base / name)
  return Json.mkObj ((listed.zip found).map fun (name, digest) => (name, Json.str digest))

def sourceNames (repo : System.FilePath) : IO (List String) := do
  let top := (← names (formal repo) ["lean"]).filter (· != "Table.lean")
  let definitions := (← names (formal repo / "Definitions") ["lean"]).map ("Definitions/" ++ ·)
  let extensions := (← names (formal repo / "Extensions") ["lean"]).map ("Extensions/" ++ ·)
  return top ++ definitions ++ extensions ++ ["lean-toolchain", "lakefile.toml", "check.sh", "ordered-model.sh"]

def installations (repo : System.FilePath) : IO (List String) := do
  let mut found : List String := []
  for base in ["spec-kit/" ++ package, ".specify/" ++ package] do
    found := found ++ (← names (repo / base) ["yml", "yaml"]).map fun name => s!"{base}/{name}"
  let installed := repo / ".specify" / "workflows"
  for directory in sorted ((← installed.readDir).toList.map (·.fileName)) do
    for name in ["workflow.yml", "workflow.yaml"] do
      if ← (installed / directory / name).pathExists then
        found := found ++ [s!".specify/workflows/{directory}/{name}"]
  return found

def gates (source : String) : Except String String :=
  let start := "ResearchGates =="
  match source.splitOn start with
  | _ :: first :: rest =>
    match (start.intercalate (first :: rest)).splitOn "ResearchFact(g) ==" with
    | body :: _ :: _ => .ok (start ++ body)
    | _ => .error "The orchestrator model has no ResearchFact definition after ResearchGates."
  | _ => .error "The orchestrator model has no ResearchGates definition."

def declared (repo : System.FilePath) (relative : String) : IO String := do
  let source ← IO.FS.readFile (repo / relative)
  if relative == table then return source
  IO.ofExcept (gates source)

def verify (repo : System.FilePath) : IO Unit := do
  let manifest ← Orchestrator.load (formal repo / "manifest.json")
  let same := fun (found : Json) (key : String) => found.compress == (get manifest key).compress
  unless same (← record (formal repo) (← sourceNames repo)) "sources" do
    throw (IO.userError "Lean source differs from the verified release. Run just generate-workflows.")
  unless same (← record (shared repo) (← names (shared repo) ["yml", "yaml"])) "native" do
    throw (IO.userError "Shared YAML differs from the compiled definitions. Run just generate-workflows.")
  unless same (← record repo (← installations repo)) "installed" do
    throw (IO.userError "Installed or extension workflow differs from verified catalog.")
  for (relative, expected) in entries (get manifest "generated") do
    if (← Orchestrator.fileDigest (repo / relative)) != text expected then
      throw (IO.userError s!"Generated artifact differs in {relative}")
  for (relative, expected) in entries (get manifest "sections") do
    if (← Orchestrator.sha256 (← declared repo relative)) != text expected then
      throw (IO.userError s!"Generated declarations differ in {relative}")

end OpenMath.Manifest
