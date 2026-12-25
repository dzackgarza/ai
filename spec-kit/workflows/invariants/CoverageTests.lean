import Coverage
import Flow

/-!
`Coverage` refuses each way to mark an entry proved without a proof about the running program.
-/

open Lean OpenMath.Coverage

namespace OpenMath.Goals
def T_1 : Prop := ∀ s : String, Decide.quote s = Decide.quote s
def T_2 : Prop := ∀ n : Nat, n = n
end OpenMath.Goals

namespace OpenMath.Invariants
theorem T_1 : ∀ s : String, Decide.quote s = Decide.quote s := fun _ => rfl
set_option warn.sorry false in
theorem T_3 : Goals.T_1 := by sorry
end OpenMath.Invariants

private def refuses (label : String) (found : List String) : CoreM Unit :=
  if found.isEmpty then throwError "{label} is not refused" else pure ()

private def accepts (label : String) (found : List String) : CoreM Unit :=
  unless found.isEmpty do throwError "{label} is refused: {found}"

run_cmd Elab.Command.liftCoreM do
  let env ← getEnv
  let running := live env
  let live' := `OpenMath.Collect.busy_unasked
  let model := `OpenMath.Ordered.no_skip
  let helper := `OpenMath.Supervision.delivery_credit
  let row := fun theorems model => rowDefects env running ⟨1, "", "", theorems, model⟩
  accepts "A theorem about a live function" (row [live'] [])
  accepts "A model theorem cited as one" (row [] [model])
  refuses "A model theorem cited as a proof" (row [model] [])
  refuses "A theorem that names only a live accessor" (row [helper] [])
  refuses "A live theorem cited as a model" (row [] [live'])
  let entry := fun mark proofs => entryDefects env running ⟨"W0-000", "", ["program"], mark, proofs⟩
  accepts "An open entry" (entry "open" [])
  accepts "An entry with a live proof" (entry "proved" [live'])
  refuses "A proved entry without a theorem" (entry "proved" [])
  refuses "A proved entry with a model theorem" (entry "proved" [model])
  refuses "A proved entry with an unknown theorem" (entry "proved" [`OpenMath.Ordered.absent])
  refuses "A proof whose statement is not the goal" (entryDefects env running ⟨"T-1", "", ["program"], "open", []⟩)
  refuses "A goal about no live function" (goalDefects env running `OpenMath.Goals.T_2)
  refuses "A proof by `sorry`" ((axiomsOf env [`OpenMath.Invariants.T_3]).map toString)
  accepts "The axioms of Lean's library" ((axiomsOf env [live', model]).map toString)
  let serving := fun laws => (⟨"W0-000", "", laws, "open", []⟩ : Entry)
  let every := serving (OpenMath.Laws.Law.all.map fun l => s!"L{l.number}")
  accepts "A list with an entry for each law" (lawDefects [every, serving ["program"]])
  refuses "A law without an entry" (lawDefects [serving ["L1"]])
  refuses "An entry that names no law" (lawDefects [every, serving []])
  refuses "An entry that names an unknown law" (lawDefects [every, serving ["L1", "L99"]])
  let about := fun program mark => (⟨"W2-140", program, ["program"], mark, []⟩ : Entry)
  let requirement := fun id => OpenMath.Assurance.register.filter (·.id == id)
  accepts "A requirement that names its open invariant"
    (registerDefects [about "Assurance row 104 `text`" "open"] (requirement 104))
  refuses "A needed invariant that the list does not hold" (registerDefects [] (requirement 104))
  refuses "An open invariant about a requirement that does not name it"
    (registerDefects [about "register row 103 (Assurance.md)" "open"] (requirement 103))
  accepts "A proved invariant about a requirement"
    (registerDefects [about "register row 103 (Assurance.md)" "proved"] (requirement 103))
  accepts "An invariant about another requirement"
    (registerDefects [about "register row 10 (Assurance.md)" "open"] (requirement 103))
