import Emit
import Replay
import Manifest
import Contribution
import RunLaws
import Definitions.CoordinateWorkstream
import Definitions.Decompose
import Definitions.DiskRepair
import Definitions.DriveAgent
import Definitions.HourlyGithubImplementation
import Definitions.MathematicalMonograph
import Definitions.OpenmathOrchestrator
import Definitions.OwnerSdd
import Definitions.ResearchPlan
import Definitions.ResearchTask
import Definitions.Review
import Definitions.SourceTransfer
import Definitions.StatementConstruction
import Definitions.SystemicInvestigation
import Definitions.WorkflowDesign
import Definitions.Writing
import Extensions.Branch
import Extensions.Campaign
import Extensions.ConceptTask
import Extensions.Concepts
import Extensions.Controls
import Extensions.Dispatch
import Extensions.Execute
import Extensions.Exploration
import Extensions.ExplorationLane
import Extensions.Exposition
import Extensions.External
import Extensions.Formalization
import Extensions.Formulation
import Extensions.Integration
import Extensions.ManuscriptReview
import Extensions.ManuscriptReviewTask
import Extensions.Reconstruction
import Extensions.Recovery
import Extensions.Repair
import Extensions.Review
import Extensions.ReviewRound
import Extensions.ReviewTask
import Extensions.Salvage
import Extensions.Section
import Extensions.Semantics
import Extensions.Simplification
import Extensions.Sources
import Extensions.StatementDraft
import Extensions.StatementSurface

open Lean

namespace OpenMath.Generate

open Wire Manifest

def catalog : List (String × Workflow) := [
  ("CoordinateWorkstream", Definitions.CoordinateWorkstream.workflow),
  ("Decompose", Definitions.Decompose.workflow),
  ("DiskRepair", Definitions.DiskRepair.workflow),
  ("DriveAgent", Definitions.DriveAgent.workflow),
  ("HourlyGithubImplementation", Definitions.HourlyGithubImplementation.workflow),
  ("MathematicalMonograph", Definitions.MathematicalMonograph.workflow),
  ("OpenmathOrchestrator", Definitions.OpenmathOrchestrator.workflow),
  ("OwnerSdd", Definitions.OwnerSdd.workflow),
  ("ResearchPlan", Definitions.ResearchPlan.workflow),
  ("ResearchTask", Definitions.ResearchTask.workflow),
  ("Review", Definitions.Review.workflow),
  ("SourceTransfer", Definitions.SourceTransfer.workflow),
  ("StatementConstruction", Definitions.StatementConstruction.workflow),
  ("SystemicInvestigation", Definitions.SystemicInvestigation.workflow),
  ("WorkflowDesign", Definitions.WorkflowDesign.workflow),
  ("Writing", Definitions.Writing.workflow)]

theorem successors_admitted :
    catalog.all (fun entry => (entry.2.inputs.map Input.key).contains "supersedes") = true := by decide

def extra : List (String × Extension.Program) := [
  ("Branch", Extensions.Branch.program),
  ("Campaign", Extensions.Campaign.program),
  ("ConceptTask", Extensions.ConceptTask.program),
  ("Concepts", Extensions.Concepts.program),
  ("Controls", Extensions.Controls.program),
  ("Dispatch", Extensions.Dispatch.program),
  ("Execute", Extensions.Execute.program),
  ("Exploration", Extensions.Exploration.program),
  ("ExplorationLane", Extensions.ExplorationLane.program),
  ("Exposition", Extensions.Exposition.program),
  ("External", Extensions.External.program),
  ("Formalization", Extensions.Formalization.program),
  ("Formulation", Extensions.Formulation.program),
  ("Integration", Extensions.Integration.program),
  ("ManuscriptReview", Extensions.ManuscriptReview.program),
  ("ManuscriptReviewTask", Extensions.ManuscriptReviewTask.program),
  ("Reconstruction", Extensions.Reconstruction.program),
  ("Recovery", Extensions.Recovery.program),
  ("Repair", Extensions.Repair.program),
  ("Review", Extensions.Review.program),
  ("ReviewRound", Extensions.ReviewRound.program),
  ("ReviewTask", Extensions.ReviewTask.program),
  ("Salvage", Extensions.Salvage.program),
  ("Section", Extensions.Section.program),
  ("Semantics", Extensions.Semantics.program),
  ("Simplification", Extensions.Simplification.program),
  ("Sources", Extensions.Sources.program),
  ("StatementDraft", Extensions.StatementDraft.program),
  ("StatementSurface", Extensions.StatementSurface.program)]

def call (cwd : System.FilePath) (cmd : String) (args : List String) : IO String := do
  let out ← IO.Process.output { cmd, args := args.toArray, cwd := some cwd }
  if out.exitCode != 0 then
    throw (IO.userError s!"{cmd} {" ".intercalate args} exited {out.exitCode}: {out.stdout}{out.stderr}")
  return out.stdout

def elaborate (repo out : System.FilePath) (args : List String) : IO Unit := do
  discard <| call (formal repo) "lake" (["env", "sh", "-c",
    "LEAN_PATH=\"$LEAN_PATH:$0\" exec lean -DwarningAsError=true -s65536 \"$@\"", out.toString] ++ args)

def parsed (repo path : System.FilePath) : IO Json := do
  IO.ofExcept (Json.parse (← call repo "yq" ["-o=json", "-I=0", ".", path.toString]))

def others (repo : System.FilePath) : IO (List (String × Workflow)) := do
  IO.ofExcept (lowerOthers extra (← parsed repo (repo / vendor)))

def keyOrder : List String :=
  ["schema_version", "workflow", "requires", "inputs", "steps", "id", "name", "version", "description", "type",
   "required", "enum", "default", "verdict_input", "message", "options", "on_reject", "condition",
   "max_iterations", "then", "else", "strict", "timeout", "output_format", "env", "run"]

partial def ordered (inputs : List String) (top : Bool) (parent : String) : Json → String
  | .arr items => "[" ++ ",".intercalate (items.toList.map (ordered inputs false "")) ++ "]"
  | .obj members =>
    let value := Json.obj members
    let found := (entries value).map (·.1)
    let listed := if top && parent == "inputs" && !inputs.isEmpty then inputs
      else keyOrder.filter found.contains ++ found.filter (!keyOrder.contains ·)
    "{" ++ ",".intercalate (listed.map fun key =>
      (Json.str key).compress ++ ":" ++ ordered inputs (parent.isEmpty && top) key (get value key)) ++ "}"
  | value => value.compress

partial def programs (out : System.FilePath) (name : String) (steps : List Json) : IO Unit := do
  for step in steps do
    for branch in ["then", "else", "steps"] do
      programs out name (rows (get step branch))
    if text (get step "type") == "shell" then
      let file := out / "program.sh"
      IO.FS.writeFile file (text (get step "run"))
      let checked ← IO.Process.output { cmd := "bash", args := #["--noprofile", "--norc", "-n", file.toString] }
      if checked.exitCode != 0 || !checked.stderr.isEmpty then
        throw (IO.userError s!"Shell syntax in {name}/{text (get step "id")}: {checked.stderr}")

def render (repo out : System.FilePath) (inputs : List String) (document : Json)
    (current staged : System.FilePath) : IO Unit := do
  let wanted := (← IO.ofExcept (Json.parse document.compress)).compress
  if ← current.pathExists then
    if (← parsed repo current).compress == wanted then
      IO.FS.writeBinFile staged (← IO.FS.readBinFile current)
      return
  IO.FS.writeFile (out / "document.json") (ordered inputs true "" document)
  IO.FS.writeFile staged (← call repo "yq" ["-P", "-o=yaml",
    "(.. | select(tag == \"!!str\" and test(\"\\n\"))) style=\"literal\"", (out / "document.json").toString])
  unless (← parsed repo staged).compress == wanted do
    throw (IO.userError s!"YAML round trip failed for {text (get (get document "workflow") "id")}")

def strings (items : List String) : String :=
  "[" ++ ", ".intercalate ((sorted items).map fun item => (Json.str item).compress) ++ "]"

def identifier (row : Json) : String := text (get (get (get row "document") "workflow") "id")

def listed (row : Json) (key : String) : List String := (rows (get row key)).map text

def tableText (found : List Json) : String :=
  let steps := fun (name key : String) =>
    let lines := (found.filter fun row => !(listed row key).isEmpty).map fun row =>
      s!"  ({(Json.str (identifier row)).compress}, {strings (listed row key)})"
    s!"def {name} : List (String × List String) := [\n" ++ ",\n".intercalate lines ++ "]\n\n"
  let stated := Json.mkObj ((found.filter fun row => !(listed row "parameters").isEmpty).map fun row =>
    (identifier row, Json.mkObj ((listed row "parameters").map fun name =>
      (name, get (get (get row "document") "inputs") name))))
  "namespace OpenMath.Table\n\n"
    ++ s!"def workflows : List String := {strings (found.map identifier)}\n\n"
    ++ s!"def parameters : String := {(Json.str stated.compress).compress}\n\n"
    ++ s!"def prose : List String := {strings ((found.filter fun row => truthy (get row "prose")).map identifier)}\n\n"
    ++ steps "guarded" "guarded" ++ steps "clerkReviews" "clerkReviews" ++ steps "sessionReviews" "sessionReviews"
    ++ s!"def exhaustion : List String := {strings (found.flatMap fun row => listed row "exhaustion").eraseDups}\n\n"
    ++ "end OpenMath.Table\n"

def gatesText (found : List Json) : String :=
  let routes := found.flatMap fun row => (listed row "recovery").map fun step =>
    s!"<<\"{identifier row}\", \"{step}\">>"
  "ResearchGates == {" ++ ",\n                  ".intercalate routes ++ "}\n\n"

def extensionName (name : String) : Bool :=
  match name.toList with
  | 'm' :: 'r' :: '-' :: first :: rest =>
    first.isLower && rest.all fun c => c.isLower || c.isDigit || c == '-'
  | _ => false

def registered (repo : System.FilePath) : IO Unit := do
  let stems := fun (directory : System.FilePath) => do
    return (← names directory ["lean"]).map fun name => (name.dropEnd 5).toString
  unless (← stems (formal repo / "Definitions")) == sorted (catalog.map (·.1))
      && (← stems (formal repo / "Extensions")) == sorted (extra.map (·.1)) do
    throw (IO.userError "Generate.catalog or Generate.extra differs from the modules in Definitions/ and Extensions/")
  let lake ← IO.ofExcept (Json.parse (← call (formal repo) "yq"
    ["-p=toml", "-o=json", "-I=0", ".", "lakefile.toml"]))
  let localTargets := fun key => (rows (get lake key)).filter fun t =>
    ["", "."].contains (text (get t "srcDir"))
  let libraries := (localTargets "lean_lib").flatMap (listed · "roots")
  let declared := libraries.filter fun root => !["Definitions", "Extensions"].contains root
  let executables := (localTargets "lean_exe").map fun t => text (get t "root")
  unless sorted (declared ++ executables ++ ["Regression"]).eraseDups == (← stems (formal repo)) do
    throw (IO.userError "Unregistered Lean proof module in formal/")

def certify (repo out : System.FilePath) : IO Unit := do
  let found ← others repo
  compileWorkflows catalog extra found out.toString
  elaborate repo out ["-R", out.toString, "-o", (out / "Auxiliary.olean").toString, (out / "Auxiliary.lean").toString]
  IO.FS.writeFile (out / "lowered.txt") (reprStr (found.map Prod.snd))
  IO.FS.writeFile (out / "Agreement.lean") ("import Auxiliary\nimport Emit\n"
    ++ "def main (args : List String) : IO Unit := do\n"
    ++ "  unless (← IO.FS.readFile args.head!) == reprStr Auxiliary.workflows do\n"
    ++ "    throw (IO.userError \"lowered programs disagree with certificate subjects\")\n")
  elaborate repo out ["--run", (out / "Agreement.lean").toString, (out / "lowered.txt").toString]
  elaborate repo out [(out / "NativeWorkflows.lean").toString]
  for name in catalog.map (·.1) ++ found.map (·.1) do
    elaborate repo out [(out / s!"Certificate{name}.lean").toString]
  elaborate repo out ["--run", "Regression.lean"]

def breaches : List Laws.Row := catalog.flatMap (Laws.found ·.2)

def ledger : String := "spec-kit/workflows/breaches.tsv"

def judgedList : String := "spec-kit/workflows/judged.tsv"

/-- What whole runs do with the laws. It is listed and refuses nothing. -/
def runs : String := "spec-kit/workflows/run-laws.tsv"

def nonempty (content : String) : List String := (content.splitOn "\n").filter (!·.isEmpty)

/-- The commits that this work starts from: where it left the main branch, and the commit before the
present one. A run on GitHub names the commit before the push. -/
def bases (repo : System.FilePath) : IO (List String) := do
  let git := fun (args : Array String) => do
    let out ← IO.Process.output { cmd := "git", args, cwd := some repo }
    return if out.exitCode == 0 then nonempty out.stdout else []
  let stated := ((← IO.getEnv "WORKFLOW_BASE").getD "").trimAscii.toString
  if !stated.isEmpty && (← git #["cat-file", "-t", stated]).isEmpty then
    throw (IO.userError s!"The commit {stated} in WORKFLOW_BASE is not in this checkout")
  return ((if stated.isEmpty then [] else [stated]) ++ (← git #["merge-base", "HEAD", "origin/main"])
    ++ (← git #["rev-parse", "--verify", "--quiet", "HEAD^"])).eraseDups

/-- Compares the list with the one of each base. Refuses a breach that a base does not list, in a
workflow that no longer reads as it did there, and a row that is gone without a reason in the text of
the workflow. -/
def admitted (repo out : System.FilePath) (documents : List (String × System.FilePath)) : IO Unit := do
  if let some reason := (Laws.missing (catalog.map (·.2))).head? then throw (IO.userError reason)
  for base in ← bases repo do
    let shown := fun (path : String) =>
      IO.Process.output { cmd := "git", args := #["show", s!"{base}:{path}"], cwd := some repo }
    let list ← shown ledger
    if list.exitCode != 0 then continue
    let prior := (nonempty list.stdout).filterMap Laws.Row.read
    let before := prior.map Laws.Row.currentRecord
    unless before.eraseDups.length == prior.eraseDups.length do
      throw (IO.userError "The record migration would combine distinct findings")
    let mut changed : List String := []
    let mut readings : List (String × Workflow × Laws.Reading × Laws.Reading) := []
    for (name, file) in documents do
      let earlier ← shown s!"spec-kit/workflows/{name}.yml"
      if earlier.exitCode != 0 || earlier.stdout != (← IO.FS.readFile file) then changed := changed ++ [name]
      if earlier.exitCode == 0 && before.any fun r => r.workflow == name && !breaches.contains r then
        if let some (_, workflow) := catalog.find? (·.2.id == name) then
          let copy := out / "before.yml"
          IO.FS.writeFile copy earlier.stdout
          let was ← IO.ofExcept (Laws.Reading.of (← parsed repo copy))
          let is ← IO.ofExcept (Laws.Reading.of workflow.document)
          readings := readings ++ [(name, workflow, was, is)]
    let new := Laws.fresh breaches before changed.contains
    unless new.isEmpty do
      throw (IO.userError ("These breaches of docs/workflow-laws.md are new since " ++ base ++ ":\n"
        ++ "\n".intercalate (new.map Laws.Row.text)
        ++ "\nChange the workflow so that the honest result is the easiest one that it accepts. "
        ++ "The list of breaches takes no new row, because every row is a way to pass without the work."))
    let gone := Laws.vanished (readings.lookup ·) breaches before
    unless gone.isEmpty do
      throw (IO.userError ("These rows of " ++ ledger ++ " are gone since " ++ base
        ++ ", and the workflow gives no reason for it:\n" ++ "\n".intercalate (gone.map Laws.Row.text)
        ++ "\nA new label in `conduct` repairs nothing: an agent can still pass there without the work. "
        ++ "Repair the step itself: let a new or changed command observe the result, let the clerk take a "
        ++ "form, or drop the result or the file. A program that changed behind the same command needs a new "
        ++ "name for its command, because runs that are open hold the old one. If the row was always wrong, "
        ++ "leave it: a row too many costs nothing, and its author cannot take it off. "
        ++ "docs/workflow-laws.md, \"The breaches, computed\", gives the reasons."))

/-- A line for the name and one for its digest: git then merges changes of two files that stand next to each other. -/
def mergeable (manifest : String) : String := manifest.replace "\": \"" "\":\n      \""

/-- Each definition that a filed review accepted as it stands, with the number of the request in the register. -/
def judgedText (pages : System.FilePath) (native : List (String × System.FilePath)) : IO String := do
  let filed ← Contribution.judgements pages
  let texts ← native.mapM fun (name, file) => do return ((name.dropEnd 4).toString, ← IO.FS.readFile file)
  let read := texts.flatMap fun (name, content) => [content, Laws.rowsOf breaches name]
  let known := read.zip (← read.mapM Orchestrator.sha256)
  let digest := fun content => (known.lookup content).getD ""
  let rows := texts.filterMap fun (name, _) =>
    (Laws.judged digest (fun name => (texts.lookup name).getD "") breaches filed name).map fun number => s!"{name}\t{number}"
  return "\n".intercalate ("workflow\treview" :: rows) ++ "\n"

def stage (repo out : System.FilePath) (sources : Json) : IO (List (System.FilePath × System.FilePath)) := do
  let staged := out / "stage"
  IO.FS.createDirAll staged
  let found := rows (← Orchestrator.load (out / "catalog.json"))
  let mut native : List (String × System.FilePath) := []
  for row in found do
    let name := identifier row ++ ".yml"
    programs out (identifier row) (rows (get (get row "document") "steps"))
    render repo out (listed row "inputOrder") (get row "document") (shared repo / name) (staged / name)
    native := native ++ [(name, staged / name)]
  admitted repo out (native.map fun (name, file) => ((name.dropEnd 4).toString, file))
  let mut installed : List (String × System.FilePath) := [(vendor, repo / vendor)]
  for document in rows (← Orchestrator.load (out / "extension.json")) do
    let name := text (get (get document "workflow") "id")
    unless extensionName name do throw (IO.userError s!"Invalid extension ID {name}")
    programs out name (rows (get document "steps"))
    let file := (name.drop 3).toString ++ ".yml"
    render repo out [] document (repo / "spec-kit" / package / file) (staged / s!"{name}.yml")
    installed := installed ++ [s!"spec-kit/{package}/{file}", s!".specify/{package}/{file}",
      s!".specify/workflows/{name}/workflow.yml"].map fun target => (target, staged / s!"{name}.yml")
  let unknown := (← installations repo).filter fun target => !(installed.map (·.1)).contains target
  unless unknown.isEmpty do
    throw (IO.userError s!"Unregistered workflow installation {", ".intercalate unknown}")
  let outputs := [("spec-kit/workflows/openmath-cycle/OrderedSystem.tla", out / "OrderedSystem.tla"),
    ("spec-kit/workflows/formal/Assurance.md", out / "Assurance.md")]
  let current ← IO.FS.readFile (repo / model)
  let gates := gatesText found
  IO.FS.writeFile (staged / "Table.lean") (tableText found)
  IO.FS.writeFile (staged / "breaches.tsv") (Laws.listing breaches)
  IO.FS.writeFile (staged / "judged.tsv") (← judgedText (repo / Contribution.judgedPages) native)
  IO.FS.writeFile (staged / "run-laws.tsv") (Laws.runListing (catalog.flatMap (Laws.runRows ·.2)))
  IO.FS.writeFile (staged / "Orchestrator.tla") (current.replace (← IO.ofExcept (Manifest.gates current)) gates)
  let digested := fun (files : List (String × System.FilePath)) => do
    return Json.mkObj ((files.map (·.1)).zip ((← digests (files.map (·.2))).map Json.str))
  let manifest := Json.mkObj [("sources", sources), ("generated", ← digested outputs),
    ("installed", ← digested installed), ("native", ← digested native),
    ("sections", Json.mkObj [(table, Json.str (← Orchestrator.sha256 (tableText found))),
      (model, Json.str (← Orchestrator.sha256 gates))])]
  IO.FS.writeFile (staged / "manifest.raw") manifest.compress
  IO.FS.writeFile (staged / "manifest.json") (mergeable (← call repo "jq"
    ["-S", "--indent", "2", ".", (staged / "manifest.raw").toString]))
  let unregistered := (← names (shared repo) ["yml", "yaml"]).filter fun name => !(native.map (·.1)).contains name
  unless unregistered.isEmpty do
    throw (IO.userError s!"Unregistered native definitions: {", ".intercalate unregistered}")
  return (native.map fun (name, file) => (shared repo / name, file))
    ++ (installed ++ outputs ++ [(table, staged / "Table.lean"), (ledger, staged / "breaches.tsv"), (judgedList, staged / "judged.tsv"),
      (runs, staged / "run-laws.tsv"),
      (model, staged / "Orchestrator.tla"),
      ("spec-kit/workflows/formal/manifest.json", staged / "manifest.json")]).map fun (target, file) =>
        (repo / target, file)

def drifts (found : Option ByteArray) (wanted : ByteArray) : Bool := found != some wanted

def permitted (write : Bool) (changed : List String) : Option String :=
  if !write && !changed.isEmpty then some s!"Run just generate-workflows. Drift in {", ".intercalate changed}" else none

theorem check_exact {changed : List String} (ok : permitted false changed = none) : changed = [] := by
  cases changed with
  | nil => rfl
  | cons => simp [permitted] at ok

theorem drift_found {found : Option ByteArray} {wanted : ByteArray} (stable : drifts found wanted = false) :
    found = some wanted := by
  simpa [drifts] using stable

def publish (repo : System.FilePath) (files : List (System.FilePath × System.FilePath)) (write : Bool) : IO Unit := do
  let mut changed : List (System.FilePath × ByteArray) := []
  for (target, file) in files do
    let wanted ← IO.FS.readBinFile file
    let found ← if ← target.pathExists then some <$> IO.FS.readBinFile target else pure none
    if drifts found wanted then changed := changed ++ [(target, wanted)]
  if let some reason := permitted write (changed.map fun (target, _) => target.toString) then
    throw (IO.userError reason)
  for (target, wanted) in changed do
    if let some parent := target.parent then IO.FS.createDirAll parent
    let unfinished := System.FilePath.mk (target.toString ++ ".generating")
    IO.FS.writeBinFile unfinished wanted
    IO.FS.rename unfinished target
  verify repo

def build (repo : System.FilePath) (write : Bool) : IO Unit := do
  let before ← record (formal repo) (← sourceNames repo)
  registered repo
  let run := fun (out : System.FilePath) => do
    certify repo out
    unless (← record (formal repo) (← sourceNames repo)).compress == before.compress do
      throw (IO.userError "Workflow source changed during compilation")
    publish repo (← stage repo out before) write
  match ← IO.getEnv "WORKFLOW_TLA_DIR" with
  | some directory =>
    IO.FS.createDirAll directory
    run directory
  | none => IO.FS.withTempDir run

def main : List String → IO UInt32
  | ["generate", repo] => Orchestrator.guarded (build repo true)
  | ["check", repo] => Orchestrator.guarded (build repo false)
  | ["staged"] => Orchestrator.guarded (staged false)
  | ["staged","--prepare"] => Orchestrator.guarded (staged true)
  | ["verify", repo] => Orchestrator.guarded (verify repo)
  | ["replay", repo] => Orchestrator.guarded do
    replayMain ((catalog ++ (← others repo)).map Prod.snd) []
  | ["diagrams"] => Orchestrator.guarded (Extension.diagrams (extra.map Prod.snd) none)
  | ["diagrams", dir] => Orchestrator.guarded (Extension.diagrams (extra.map Prod.snd) (some dir))
  | ["documents"] => Orchestrator.guarded do
    IO.println (Json.mkObj [("shared", Json.arr (catalog.map (·.2.document)).toArray),
      ("extension", Json.arr (extra.map (·.2.document)).toArray)]).compress
  | ["syntax"] => Orchestrator.guarded do
    let steps ← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd))
    IO.FS.withTempDir fun out => programs out "input" (rows steps)
  | _ => do
    IO.eprintln "usage: flow workflows generate|check|verify|replay REPO | staged [--prepare] | diagrams [DIRECTORY] | documents | syntax"
    return 2

end OpenMath.Generate
