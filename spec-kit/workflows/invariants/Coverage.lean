import Lean
import Assurance
import Laws

/-!
Which theorems are about the program that runs.

`flow` and `clerk` are the programs. A constant is live when the body of `main` reaches it without
passing through the generator, which writes the definitions and decides nothing for a run. A theorem is
about the program when its statement names a live function that decides something. A theorem about
a definition that no command reaches holds for a model only, whatever its name says, and does not
show that the running workflow has the property.
-/

open Lean

namespace OpenMath.Coverage

def local? (env : Environment) (name : Name) : Bool :=
  match env.getModuleIdxFor? name with
  | some index => !([`Init, `Std, `Lean, `Lake].contains env.header.moduleNames[index.toNat]!.getRoot)
  | none => true

/-- Accessors of JSON values and tests for a nonempty text. Many theorems name them; none of them
decides anything for a run. -/
def vocabulary (env : Environment) (name : Name) : Bool :=
  match env.getModuleIdxFor? name with
  | some index => env.header.moduleNames[index.toNat]! == `Wire || name == `OpenMath.Management.supplied
      || (privateToUserName name).getString! == "present"
  | none => false

def callees (env : Environment) (name : Name) : List Name :=
  let own := match env.find? name with
    | some (.defnInfo d) => d.value.getUsedConstants.toList
    | some (.opaqueInfo d) => d.value.getUsedConstants.toList
    | _ => []
  own ++ [name ++ `_unsafe_rec].filter env.contains ++ (Compiler.getImplementedBy? env name).toList

partial def reached (env : Environment) (skipped : List Name) (seen : NameSet) : List Name → NameSet
  | [] => seen
  | name :: rest =>
    if seen.contains name || skipped.contains name || !local? env name then reached env skipped seen rest
    else reached env skipped (seen.insert name) (callees env name ++ rest)

/-- The constants that `clerk`, or a command of `flow` other than the generator, reaches, and the functions of
the generator itself, which `flow workflows check` runs. What the generator writes from is a model. -/
def live (env : Environment) : NameSet :=
  let running := reached env [`OpenMath.Generate.main] {} [`main, `OpenMath.Clerk.serve, `OpenMath.Clerk.reviewDesk]
  match env.getModuleIdx? `Generate with
  | some index => env.header.moduleData[index.toNat]!.constNames.foldl NameSet.insert running
  | none => running

/-- The functions and predicates of the package that a statement names. Types and projections of
records say nothing about a decision and do not count. -/
def subjects (env : Environment) (statement : Expr) : List Name :=
  statement.getUsedConstants.toList.filter fun name =>
    local? env name && !vocabulary env name && (env.getProjectionFnInfo? name).isNone
      && match env.find? name with
      | some (.defnInfo d) => !d.type.getForallBody.isSort || d.type.getForallBody.isProp
      | some (.opaqueInfo _) => true
      | some (.inductInfo d) => d.type.getForallBody.isProp
      | _ => false

def permittedAxioms : List Name := [``propext, ``Quot.sound, ``Classical.choice]

/-- The statement that a proof is about: a goal stands for its value. -/
def statement (env : Environment) (type : Expr) : Expr :=
  match type with
  | .const name _ => match env.find? name with
    | some (.defnInfo d) => if (`OpenMath.Goals).isPrefixOf name then d.value else type
    | _ => type
  | _ => type

def about (env : Environment) (running : NameSet) (name : Name) : Bool :=
  match env.find? name with
  | some (.thmInfo info) => (subjects env (statement env info.type)).any running.contains
  | _ => false

/-- What is wrong with a theorem that is cited as a proof about the running program. -/
def defect (env : Environment) (running : NameSet) (name : Name) : Option String :=
  match env.find? name with
  | some (.thmInfo info) =>
    if about env running name then none
    else some s!"{name} is about {subjects env (statement env info.type)}; no command of `flow` or `clerk` runs one of them"
  | _ => some s!"{name} is not a theorem"

/-- The axioms, other than the permitted ones, that the proofs of the given theorems use. -/
def axiomsOf (env : Environment) (names : List Name) : List Name := Id.run do
  let mut seen : Std.HashSet Name := {}
  let mut open' := names.toArray
  let mut found : List Name := []
  while !open'.isEmpty do
    let name := open'.back!
    open' := open'.pop
    if seen.contains name then continue
    seen := seen.insert name
    if let some info := env.find? name then
      if info.isAxiom && !permittedAxioms.contains name then found := found ++ [name]
      open' := open' ++ info.type.getUsedConstants
      if let some value := info.value? (allowOpaque := true) then open' := open' ++ value.getUsedConstants
      if let .inductInfo d := info then open' := open' ++ d.ctors.toArray
  return found

/-- A row cites a theorem as proof exactly when the theorem is about the running program. -/
def rowDefects (env : Environment) (running : NameSet) (row : Assurance.Finding) : List String :=
  (row.theorems.filterMap (defect env running)).map (s!"Register row {row.id}: " ++ · ++ ". Cite it in `model`.")
    ++ (row.model.filter (about env running)).map
      fun name => s!"Register row {row.id}: {name} is about the running program. Cite it in `theorems`."

structure Entry where
  id : String
  /-- The program, or the row of the register, that the entry is about. -/
  program : String
  /-- The laws that the entry serves, or `program` where it is ordinary correctness of one program. -/
  laws : List String
  mark : String
  proofs : List Name

def entries (text : String) : Except String (List Entry) := do
  let header :: rows := (text.splitOn "\n").filter (!·.isEmpty) | throw "The list of invariants is empty"
  let columns := header.splitOn "\t"
  let at' := fun (column : String) => match columns.idxOf? column with
    | some index => .ok index
    | none => .error s!"The list of invariants has no column {column}"
  let (id, law, mark, proofs) := (← at' "id", ← at' "law", ← at' "mark", ← at' "proofs")
  let program ← at' "program"
  return rows.map fun row =>
    let cells := row.splitOn "\t"
    { id := cells.getD id "", mark := cells.getD mark "", program := cells.getD program "",
      laws := ((cells.getD law "").splitOn " ").filter (!·.isEmpty),
      proofs := ((cells.getD proofs "").splitOn " ").filter (!·.isEmpty) |>.map String.toName }

/-- The register calls no requirement proved while the list holds an open entry about that row. -/
def registerDefects (listed : List Entry) (rows : List Assurance.Finding) : List String :=
  rows.flatMap fun row =>
    let unknown := row.needs.filter fun id => !listed.any (·.id == id)
    let about := listed.filter fun entry => entry.mark != "proved" && !row.needs.contains entry.id
      && [s!"Assurance row {row.id} ", s!"register row {row.id} "].any fun (row : String) =>
        (entry.program ++ " ").startsWith row
    unknown.map (fun id => s!"Register row {row.id}: the list of invariants has no entry {id}.")
      ++ about.map fun entry =>
        s!"Register row {row.id}: the open invariant {entry.id} is about it. Name it in `Assurance.needs`."

/-- The declaration of the proof of an entry, and its goal: `W1-022` is `W1_022`. -/
def declaration (space : Name) (id : String) : Name := space ++ .mkSimple (id.replace "-" "_")

/-- An entry is marked proved exactly when it cites proofs about the running program, and a goal
of the entry is proved in its own words. -/
def entryDefects (env : Environment) (running : NameSet) (entry : Entry) : List String :=
  let goal := declaration `OpenMath.Goals entry.id
  let proof := declaration `OpenMath.Invariants entry.id
  let stated := env.contains goal
  let named := s!"Invariant {entry.id}: "
  (entry.proofs.filterMap (defect env running)).map (named ++ ·)
    ++ (if entry.mark == "proved" && entry.proofs.isEmpty then [named ++ "it is marked proved and cites no theorem"] else [])
    ++ (if entry.mark != "proved" && !entry.proofs.isEmpty then [named ++ "it cites a proof and is marked open"] else [])
    ++ (if stated && entry.mark == "proved" && !entry.proofs.contains proof then
        [named ++ s!"it has the goal {goal}; its proof is {proof} in Invariants/{entry.id.replace "-" "_"}.lean"] else [])
    ++ (match env.find? proof with
      | some info => if stated && info.type == .const goal [] then [] else
        [named ++ s!"the type of {proof} is not {goal}"]
      | none => [])

/-- An invariant that serves no law shows a missing law, unless it is ordinary correctness of one
program. A law that no entry serves is a wish: nothing says what would keep it. -/
def lawDefects (listed : List Entry) : List String :=
  let laws := Laws.Law.all.map fun l => s!"L{l.number}"
  (listed.filterMap fun entry =>
    if entry.laws == ["program"] || (!entry.laws.isEmpty && entry.laws.all laws.contains) then none
    else some s!"Invariant {entry.id}: the column `law` holds {entry.laws}. Name the laws of docs/workflow-laws.md that it serves, or `program`.")
  ++ (laws.filter fun law => !listed.any (·.laws.contains law)).map
    (s!"No invariant serves the law " ++ ·)

/-- A goal must be a proposition about a live function. Otherwise its proof would prove a model. -/
def goalDefects (env : Environment) (running : NameSet) (goal : Name) : List String :=
  match env.find? goal with
  | some (.defnInfo d) =>
    if !d.type.isProp then [s!"{goal} is not a proposition"]
    else if (subjects env d.value).any running.contains then []
    else [s!"{goal} is about {subjects env d.value}; no command of `flow` or `clerk` runs one of them"]
  | _ => [s!"{goal} is not a definition"]

theorem marked_has_proof {env : Environment} {running : NameSet} {entry : Entry}
    (valid : entryDefects env running entry = []) (proved : entry.mark = "proved") :
    entry.proofs ≠ [] := by
  intro missing
  simp [entryDefects, proved, missing] at valid

theorem only_proved_cite {env : Environment} {running : NameSet} {entry : Entry}
    (valid : entryDefects env running entry = []) (present : entry.proofs ≠ []) :
    entry.mark = "proved" := by
  by_cases equal : entry.mark = "proved"
  · exact equal
  · simp [entryDefects, present, equal] at valid

theorem register_citations {env : Environment} {running : NameSet} {row : Assurance.Finding}
    (valid : rowDefects env running row = []) :
    (∀ theoremName ∈ row.theorems, defect env running theoremName = none) ∧
    (∀ model ∈ row.model, about env running model = false) := by
  simpa [rowDefects, List.filterMap_eq_nil_iff, List.filter_eq_nil_iff] using valid

theorem every_law_served {listed : List Entry} (valid : lawDefects listed = []) {law : Laws.Law}
    (member : law ∈ Laws.Law.all) : ∃ entry ∈ listed, s!"L{law.number}" ∈ entry.laws := by
  simp [lawDefects, List.filter_eq_nil_iff] at valid
  exact valid.2 law member

theorem needs_covered {listed : List Entry} {row : Assurance.Finding}
    (valid : registerDefects listed [row] = []) {id : String} (needed : id ∈ row.needs) :
    ∃ entry ∈ listed, entry.id = id := by
  simp [registerDefects, List.filter_eq_nil_iff] at valid
  exact valid.1 id needed

end OpenMath.Coverage
