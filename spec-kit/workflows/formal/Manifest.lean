import PlanGit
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

structure Match where
  found : String
  stated : String
  problem : String

def mismatch (matches_ : List Match) : Option String :=
  (matches_.find? fun pair => pair.found != pair.stated).map (·.problem)

theorem verified_exact {matches_ : List Match} (ok : mismatch matches_ = none) {pair : Match}
    (listed : pair ∈ matches_) : pair.found = pair.stated := by
  simp only [mismatch, Option.map_eq_none_iff, List.find?_eq_none, bne_iff_ne, ne_eq, Decidable.not_not] at ok
  exact ok pair listed

def verify (repo : System.FilePath) : IO Unit := do
  let manifest ← Orchestrator.load (formal repo / "manifest.json")
  let same := fun (found : Json) (key problem : String) =>
    { found := found.compress, stated := (get manifest key).compress, problem : Match }
  let mut found : List Match := [
    same (← record (formal repo) (← sourceNames repo)) "sources"
      "Lean source differs from the verified release. Run just generate-workflows.",
    same (← record (shared repo) (← names (shared repo) ["yml", "yaml"])) "native"
      "Shared YAML differs from the compiled definitions. Run just generate-workflows.",
    same (← record repo (← installations repo)) "installed"
      "Installed or extension workflow differs from verified catalog."]
  for (relative, expected) in entries (get manifest "generated") do
    let problem := s!"Generated artifact differs in {relative}"
    found := found ++ [{ found := ← Orchestrator.fileDigest (repo / relative), stated := text expected, problem }]
  for (relative, expected) in entries (get manifest "sections") do
    let problem := s!"Generated declarations differ in {relative}"
    found := found ++ [{ found := ← Orchestrator.sha256 (← declared repo relative), stated := text expected, problem }]
  if let some problem := mismatch found then throw (IO.userError problem)

def recordPath := "spec-kit/workflows/formal/manifest.json"

def indexPaths (args : List String) : IO (List String) := do
  return ((← Plan.git "." args).splitOn "\x00").filter (!·.isEmpty)

def stagedItems (raw : Json) (key base : String) : Except String (List (String × String)) := do
  let object ← raw.getObjVal? key
  discard <| object.getObj?
  (entries object).mapM fun (name, value) => do
    let digest ← value.getStr?
    unless digest.length == 64 && Plan.isSha digest && !(name.splitOn "/").any (["", ".", ".."].contains ·)
        && !name.contains '\n' && !name.contains '\x00' do throw s!"Invalid {key} entry {name}"
    return (base ++ name, digest)

def sourceFile (name : String) : Bool :=
  name.startsWith "spec-kit/workflows/formal/" && name.endsWith ".lean" && name != table

def yamlFile (path : String) : Bool :=
  if !(path.endsWith ".yml" || path.endsWith ".yaml") then false else
  match path.splitOn "/" with
  | ["spec-kit","workflows",_] | [".specify","workflows",_,"workflow.yml"]
  | [".specify","workflows",_,"workflow.yaml"] => true
  | [base,"extensions","mathematical-research","workflows",_] => [".specify","spec-kit"].contains base
  | _ => false

def preparable (prepare clean : Bool) (sources outputs changed stale : List String) : Bool :=
  prepare && clean && !stale.isEmpty && stale.all sources.contains && !(changed.any outputs.contains)

theorem prepares_only_sources {prepare clean : Bool} {sources outputs changed stale : List String}
    (ok : preparable prepare clean sources outputs changed stale = true) :
    clean = true ∧ (∀ name ∈ stale, name ∈ sources) ∧ (∀ name ∈ changed, name ∉ outputs) := by
  simp [preparable, List.all_eq_true] at ok
  exact ⟨ok.1.1.1.2, ok.1.2, ok.2⟩

def staged (prepare : Bool) : IO Unit := do
  let changed ← indexPaths ["diff","--cached","--name-only","--no-renames","-z"]
  if changed.isEmpty then return
  let raw ← IO.ofExcept (Json.parse (← Plan.git "." ["show",":" ++ recordPath]))
  let input ← IO.ofExcept (stagedItems raw "sources" "spec-kit/workflows/formal/")
  let outputs := (← IO.ofExcept (stagedItems raw "native" "spec-kit/workflows/")) ++
    (← IO.ofExcept (stagedItems raw "installed" "")) ++ (← IO.ofExcept (stagedItems raw "generated" ""))
  let sections ← if (raw.getObjVal? "sections").isOk then IO.ofExcept (stagedItems raw "sections" "")
    else pure []
  let recorded := input ++ outputs ++ sections
  let keys := recorded.map Prod.fst
  if keys.eraseDups.length != keys.length then throw (IO.userError "Duplicate workflow release path")
  unless changed.any (fun name => name == recordPath || keys.contains name || sourceFile name || yamlFile name) do return
  let listed ← indexPaths ["ls-files","-z"]
  let sources := (input.map Prod.fst ++ listed.filter sourceFile).eraseDups
  let names := (keys ++ sources ++ listed.filter yamlFile).eraseDups
  let mut comparisons := #[]
  for name in names do
    let expected := (recorded.lookup name).getD ""
    let mut digest := ""
    if listed.contains name then
      let content ← Plan.git "." ["cat-file","blob",":" ++ name]
      let value ← if name == model && (sections.lookup name).isSome then IO.ofExcept (gates content)
        else pure content
      digest ← Orchestrator.sha256 value
    comparisons := comparisons.push ({ found := digest, stated := expected, problem := name } : Match)
  if (mismatch comparisons.toList).isNone then return
  let stale := sorted ((comparisons.toList.filter fun c => c.found != c.stated).map (·.problem))
  IO.eprintln s!"{recordPath} records other content for {", ".intercalate stale}."
  let generated := [recordPath,"spec-kit/workflows/breaches.tsv","spec-kit/workflows/run-laws.tsv"] ++
    (outputs ++ sections).map Prod.fst
  let clean ← if prepare then do
      pure ((← indexPaths ["diff","--name-only","-z"]).isEmpty &&
        (← indexPaths ["ls-files","--others","--exclude-standard","-z"]).isEmpty)
    else pure false
  if preparable prepare clean sources generated changed stale then
    let proc ← IO.Process.spawn { cmd := "just", args := #["generate-workflows"] }
    if (← proc.wait) != 0 then throw (IO.userError "Workflow generation failed. Correct the error before retrying.")
    throw (IO.userError "Review and stage the generated release with the source and retry the commit.")
  throw (IO.userError "Check for edits to generated files and unstaged inputs before retrying.")

end OpenMath.Manifest
