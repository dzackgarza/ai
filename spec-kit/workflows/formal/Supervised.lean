import RegisterDesk
import SpeckitBase

open Lean
open OpenMath.Wire

/-! The gates at which a supervisor states what it saw of a worker. The statement is an entry of the clerk for this
occurrence of the gate, so a gate that comes again takes a new one. -/

namespace OpenMath.Supervised

def forms : List (String × Laws.Form) :=
  [("ground", Forms.opening), ("look", Forms.visit), ("settle", Forms.settlement)]

def formAt (state gate : Json) : Option Laws.Form :=
  if get state "workflow_id" != .str "drive-agent" then none
  else forms.findSome? fun (id, form) => if ((text (get gate "step_id")).splitOn ":").contains id then some form else none

/-- Hands the statement on the input to the clerk, for the gate at which the run waits, and shows the entry. -/
def file (run : String) : IO Json := do
  let state ← Speckit.current run
  let gate := get state "gate"
  let some form := formAt state gate
    | Clerk.refused s!"The gate {Speckit.occurrence gate} of {run} takes no statement of a supervisor."
  let answer ← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd))
  let token ← Clerk.handed "supervise" "statement" (Json.mkObj [("run", .str run),
    ("place", .str (Speckit.occurrence gate)), ("kind", .str form.id), ("answer", answer)])
  Clerk.opened (← Clerk.trusted.get) token

/-- What the answer of the gate rests on. `settled` also takes the reviewer's verdict on each commit of the session,
as the clerk entered it. An answer `not_done` rests on nothing. -/
def require (run result : String) (state gate : Json) : IO Unit := do
  if result == "not_done" then return
  let some form := formAt state gate | return
  let place := Speckit.occurrence gate
  let register ← Clerk.readRegister
  let some entry := register.reverse.find? fun entry => get entry "form" == .str "supervision" && get entry "run" == .str run
      && get entry "place" == .str place && get entry "kind" == .str form.id
    | Clerk.refused (s!"The register has no {form.id} for {place} of {run}. File it with speckit-flow file {run}, "
      ++ s!"with {", ".intercalate (form.fields.map (·.key))} as JSON on its input.")
  if form.id == Forms.settlement.id then
    let commits := rows (get entry "commits")
    let open_ := commits.filter (get · "outcome" != .str "aligned")
    if commits.isEmpty then Clerk.refused "The session left no commit, so nothing of it was accepted. Submit not_done."
    if !open_.isEmpty then
      Clerk.refused (s!"Without an accepted review: {", ".intercalate (open_.map fun row => text (get row "commit"))}. "
        ++ s!"Have them reviewed through the run that made them and file the settlement again, or submit not_done.")

end OpenMath.Supervised
