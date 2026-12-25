import Coverage

/-!
`lake env lean --run Check.lean REPO` checks the assurance register, the list of invariants, the
goals and the proofs in `Invariants/`. With identifiers after REPO it checks these entries only.
The proofs are compiled before, by `lake build`.
-/

open Lean

open OpenMath Coverage in
def main : List String → IO UInt32
  | repo :: ids => do
    initSearchPath (← findSysroot)
    let proofs := (← System.FilePath.readDir "Invariants").toList.map (·.fileName)
      |>.filterMap fun name => if name.endsWith ".lean" then some (name.dropEnd 5).toString else none
    let wanted := fun (id : String) => ids.isEmpty || ids.contains id
    let files := proofs.filter fun file => wanted (file.replace "_" "-")
    let imports := #[{ module := `Flow }, { module := `Assurance }, { module := `Goals },
        { module := `UnitLifeProof }, { module := `PublishProof }, { module := `TurnProof }]
      ++ (files.map fun file => { module := `Invariants ++ .mkSimple file : Import }).toArray
    let env ← importModules imports {}
    let listed ← IO.ofExcept (entries (← IO.FS.readFile
      (System.FilePath.mk repo / "specs/051-workflow-invariants/invariants.tsv")))
    let running := live env
    let chosen := listed.filter (wanted ·.id)
    let stated := match env.getModuleIdx? `Goals with
      | some index => env.header.moduleData[index.toNat]!.constNames.toList.filter fun (name : Name) =>
          name.getPrefix == `OpenMath.Goals && !name.isInternal
            && (name.getString!.toList.headD 'a').isUpper
      | none => []
    let goals := stated.filter fun name => chosen.any (declaration `OpenMath.Goals ·.id == name)
    let register := if ids.isEmpty then Assurance.register else []
    let stray := stated.filter fun (name : Name) => !listed.any (declaration `OpenMath.Goals ·.id == name)
    let cited := register.flatMap (fun row => row.theorems ++ row.model) ++ chosen.flatMap (·.proofs)
      ++ files.map fun file => `OpenMath.Invariants ++ .mkSimple file
    let axioms := axiomsOf env cited
    let absent := (ids.filter fun id => !listed.any (·.id == id)).map (s!"There is no invariant " ++ ·)
    let missing := files.filterMap fun file =>
      if (env.find? (`OpenMath.Invariants ++ .mkSimple file)).any (· matches .thmInfo _) then none
      else some s!"Invariants/{file}.lean has no theorem OpenMath.Invariants.{file}"
    let found := absent ++ missing ++ register.flatMap (rowDefects env running) ++ chosen.flatMap (entryDefects env running)
      ++ (if ids.isEmpty then lawDefects listed ++ registerDefects listed register else [])
      ++ goals.flatMap (goalDefects env running) ++ stray.map (s!"{·} belongs to no entry of the list")
      ++ axioms.map fun name => s!"A cited theorem depends on {name}. `sorry` and new axioms prove nothing."
    for line in found do IO.eprintln line
    unless found.isEmpty do return 1
    IO.println s!"{register.length} register rows and {chosen.length} invariants checked: {(chosen.filter (·.mark == "proved")).length} proved, {goals.length} goals stated"
    return 0
  | [] => do
    IO.eprintln "usage: lake env lean --run Check.lean REPO [ID ...]"
    return 2
