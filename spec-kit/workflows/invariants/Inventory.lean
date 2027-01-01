import Coverage
import OpenUnits

open Lean
namespace OpenMath.Inventory

abbrev Row := List (String × String)

def value (row : Row) (key : String) := (row.lookup key).getD ""

def words (text : String) := (text.splitToList Char.isWhitespace).filter (!·.isEmpty)

structure Table where
  fields : List String
  rows : List Row

def Table.read (path : System.FilePath) : IO Table := do
  let header :: lines := ((← IO.FS.readFile path).splitOn "\n").filter (!·.isEmpty)
    | throw (IO.userError s!"Empty table {path}")
  let fields := header.splitOn "\t"
  unless fields.eraseDups == fields && !fields.contains "" do throw (IO.userError s!"Invalid header of {path}")
  let rows ← lines.zipIdx.mapM fun (line,index) => do
    let cells := line.splitOn "\t"
    if cells.length != fields.length then throw (IO.userError s!"Wrong field count in {path} at line {index+2}")
    return fields.zip cells
  return ⟨fields,rows⟩

def Table.tsv (t : Table) : String :=
  let line := fun (fields : List String) => "\t".intercalate fields ++ "\n"
  line t.fields ++ String.join (t.rows.map fun r => line (t.fields.map (value r)))

def listDir (repo : System.FilePath) := repo / "specs/051-workflow-invariants"
def formal (repo : System.FilePath) := repo / "spec-kit/workflows/formal"

def moduleOf (repo : System.FilePath) (name : String) : IO String := do
  let candidates := (← (formal repo).readDir).toList.filter fun file => file.fileName.toLower == name ++ ".lean"
  let [file] := candidates | throw (IO.userError s!"No unique Lean module for {name}")
  return (file.fileName.dropEnd 5).toString

def functions (source file : String) : IO (List String) := do
  let context := Parser.mkInputContext source file
  let (header, start, errors) ← Parser.parseHeader context
  let (env, messages) ← Elab.processHeader header {} errors context
  let mut state := start
  let mut log := messages
  let mut names := #[]
  repeat
    let (cmd, next, found) := Parser.parseCommand context { env, options := {} } state log
    log := found
    state := next
    if Parser.isTerminalCommand cmd then break
    if !cmd.isOfKind ``Parser.Command.declaration then continue
    let some definition := cmd.find? (·.isOfKind ``Parser.Command.definition) | continue
    let some decl := definition.find? (·.isOfKind ``Parser.Command.declId) | continue
    let id := decl[0].getId
    if !id.isAnonymous then names := names.push id.toString
  if log.hasErrors then
    for msg in log.toList do IO.eprintln (← msg.toString)
    throw (IO.userError s!"Cannot identify the declarations of {file}")
  return names.toList

def slice (functions : List String) (first last : String) : Except String (List String) := do
  if first.isEmpty && last.isEmpty then return functions
  let some left := functions.idxOf? first | throw s!"Missing declaration {first}"
  let some right := functions.idxOf? last | throw s!"Missing declaration {last}"
  if left > right then throw s!"{last} precedes {first}"
  return (functions.drop left).take (right + 1 - left)

def named (module name : String) (row : Row) : Bool :=
  !(value row "merged_from").startsWith "reviews/" &&
    [value row "program",value row "live_function"].contains (module ++ "." ++ name)

def columns := ["function","line","severity","covered_by","property"]

def review (repo : System.FilePath) (name scope first last : String) : IO Unit := do
  unless ["all","unnamed"].contains scope do throw (IO.userError "Expected all or unnamed")
  let module ← moduleOf repo name
  let path := formal repo / (module ++ ".lean")
  let source ← IO.FS.readFile path
  let defs ← functions source path.toString
  let entries ← Table.read (listDir repo / "invariants.tsv")
  let known := entries.rows.map (value · "id")
  let names ← IO.ofExcept (slice defs first last)
  let wanted := names.filter fun id => scope == "all" || !entries.rows.any (named module id)
  let file := listDir repo / "reviews" / (name ++ (if first.isEmpty then "" else "-" ++ first) ++ ".tsv")
  if !(← file.pathExists) then
    IO.println (Json.mkObj [("path",toJson file.toString),("required",toJson wanted)]).compress
    throw (IO.userError s!"No review table {file}")
  let table ← Table.read file
  unless table.fields == columns || table.fields == columns ++ ["law"] do
    throw (IO.userError s!"Expected {columns} and optional law in {file}")
  let lines := (source.splitOn "\n").map (·.trimAscii.toString)
  let functions := table.rows.map (value · "function")
  let mut errors := (wanted.filter (!functions.contains ·)).map (· ++ " has no row.")
  let mut added := 0
  for (row,index) in table.rows.zipIdx do
    let id := value row "function"
    let cites := words (value row "covered_by")
    let place := s!"Line {index+2}, {id}. "
    if !defs.contains id then errors := errors ++ [place ++ "No such declaration."]
    if cites == ["new"] || cites == ["none"] then
      if (words (value row "property")).length < 5 then errors := errors ++ [place ++ "State the property."]
    else if cites.isEmpty || !cites.all known.contains then
      errors := errors ++ [place ++ "Use new, none or known entry IDs for covered_by."]
    if cites == ["new"] then
      added := added+1
      let laws := ((row.lookup "law").getD "program").splitOn " "
      unless laws == ["program"] || laws.all (fun l => Laws.Law.all.any (fun k => l == "L" ++ toString k.number)) do
        errors := errors ++ [place ++ "Give valid workflow law IDs or program."]
      if (value row "line").isEmpty || !lines.contains (value row "line") then
        errors := errors ++ [place ++ "Cite an exact source line."]
      unless ["stops-work","wrong-resource-use","loses-or-duplicates-work","false-claim","minor"].contains
          (value row "severity") do errors := errors ++ [place ++ "Unknown severity."]
  unless errors.isEmpty do throw (IO.userError ("\n".intercalate errors))
  IO.println (Json.mkObj [("module",toJson module),("rows",toJson table.rows.length),("new",toJson added)]).compress

def addReviews (repo : System.FilePath) (entries : List Row) : IO (List Row) := do
  let mut rows := entries.toArray
  let mut last := entries.foldl (fun n entry =>
    let id := value entry "id"
    if id.startsWith "R-" then max n ((id.drop 2).toString.toNat?.getD 0) else n) 0
  let names := (← (listDir repo / "reviews").readDir).map (·.fileName)
  for file in names.qsort (· < ·) do
    if !file.endsWith ".tsv" then continue
    let module ← moduleOf repo (((file.dropEnd 4).toString.splitOn "-").headD "")
    let review ← Table.read (listDir repo / "reviews" / file)
    unless review.fields == columns || review.fields == columns ++ ["law"] do
      throw (IO.userError s!"Invalid columns of {file}")
    for (row,i) in review.rows.zipIdx do
      let origin := s!"reviews/{file} line {i+2}"
      if value row "covered_by" != "new" || rows.any (fun r => value r "merged_from" == origin) then continue
      last := last + 1
      let number := toString last
      let id := "R-" ++ String.ofList (List.replicate (3-number.length) '0') ++ number
      let law := value row "law"
      rows := rows.push [("id",id),("law",if law.isEmpty then "program" else law),("mark","open"),
        ("reason","not-stated"),("kind","program"),("program",module ++ "." ++ value row "function"),
        ("severity",value row "severity"),("statement",value row "property"),
        ("evidence",s!"{module}.lean: `{value row "line"}`"),
        ("sources_read",module ++ ".lean"),("merged_from",origin)]
  return rows.toList

def mark (proof : String) (row : Row) : Row :=
  let proofs := words (value row "proofs")
  [("mark","proved"),("reason",""),("proofs"," ".intercalate (proofs ++ [proof]).eraseDups)] ++ row

def admitted (env : Environment) (live : NameSet) (name : Name) : Bool :=
  (Coverage.defect env live name).isNone && (Coverage.axiomsOf env [name]).isEmpty

theorem admitted_proof {env : Environment} {live : NameSet} {name : Name}
    (allowed : admitted env live name = true) :
    Coverage.about env live name = true ∧ Coverage.axiomsOf env [name] = [] := by
  simp [admitted, Coverage.defect] at allowed
  refine ⟨?_, allowed.2⟩
  split at allowed
  · simpa using allowed.1
  · simp at allowed

def update (env : Environment) (running : NameSet) (files repairs : List String) (r : Row) :
    Except String Row := do
  let id := value r "id"
  let name := Coverage.declaration `OpenMath.Invariants id
  if files.contains (id.replace "-" "_") then
    unless admitted env running name do throw s!"{name} needs a proof about a live declaration with permitted axioms"
    return mark name.toString r
  if value r "reason" == "false" && repairs.contains (value r "unit") then
    return ("reason","not-stated") :: r
  return r

def counts (entries : List Row) : Json :=
  let kind := fun (kind : String) (rows : List Row) => rows.countP (fun row => value row "kind" == kind)
  let summary := fun (rows : List Row) => Json.mkObj [
    ("total",toJson rows.length),("proved",toJson (rows.countP (fun r => value r "mark" == "proved"))),
    ("program",toJson (kind "program" rows)),("general",toJson (kind "class" rows)),
    ("law",toJson (kind "law" rows)),("false",toJson (rows.countP (fun r => value r "reason" == "false")))]
  let laws := (entries.flatMap fun r => words (value r "law")).eraseDups
  let reasons := ((entries.map (value · "reason")).filter (!·.isEmpty)).eraseDups
  Json.mkObj [("total",summary entries),
    ("open",Json.mkObj (reasons.map fun key => (key,summary (entries.filter fun r => value r "reason" == key)))),
    ("laws",Json.mkObj (laws.map fun key => (key,summary (entries.filter fun r => (words (value r "law")).contains key))))]

def record (repo : System.FilePath) (write : Bool) : IO Unit := do
  let files := (← System.FilePath.readDir "Invariants").toList.filterMap fun entry =>
    if entry.fileName.endsWith ".lean" then some (entry.fileName.dropEnd 5).toString else none
  let imports := #[{module := `Flow},{module := `Assurance},{module := `Goals},
      {module := `UnitLifeProof},{module := `PublishProof},{module := `TurnProof}] ++
    (files.map fun file => {module := `Invariants ++ .mkSimple file : Import}).toArray
  let env ← importModules imports {}
  let running := Coverage.live env
  let repairs := (← OpenUnits.catalog repo "HEAD").filterMap fun unit => do
    guard (Wire.get unit "done" == .bool true)
    let task := Wire.get (Wire.get unit "contract") "task"
    guard (Plan.field (Wire.get task "brief") "kind" == "repair")
    return Plan.field unit "task"
  let path := listDir repo / "invariants.tsv"
  let current ← Table.read path
  let entries ← addReviews repo current.rows
  let rows ← IO.ofExcept (entries.mapM (update env running files repairs))
  let result := ({ current with rows } : Table).tsv
  let proposed ← IO.ofExcept (Coverage.entries result)
  let issues := proposed.flatMap (Coverage.entryDefects env running) ++ Coverage.lawDefects proposed
  unless issues.isEmpty do throw (IO.userError ("\n".intercalate issues))
  let totals := counts rows
  if write then
    unless (← IO.FS.readFile path) == current.tsv do throw (IO.userError s!"{path} changed while recording")
    if result != current.tsv then IO.FS.writeFile path result
    IO.FS.writeFile (listDir repo / "counts.json") (totals.pretty ++ "\n")
  IO.println totals.compress

end OpenMath.Inventory

open OpenMath.Inventory in
unsafe def main (args : List String) : IO UInt32 := do
  initSearchPath (← findSysroot)
  try
    if args[1]? == some "review" then enableInitializersExecution
    match args with
    | [repo,"review",name] => review repo name "all" "" ""
    | [repo,"review",name,scope] => review repo name scope "" ""
    | [repo,"review",name,scope,first,last] => review repo name scope first last
    | [repo,"record"] => record repo true
    | [repo,"counts"] => record repo false
    | _ => throw (IO.userError "Use Inventory.lean REPO (review NAME [all|unnamed [FIRST LAST]] | record | counts)")
    return 0
  catch error =>
    IO.eprintln error
    return 1
