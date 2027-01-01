import Wire

open Lean OpenMath.Wire

namespace OpenMath.Records

def field (record : Json) (key : String) := text (get record key)

def object (path : System.FilePath) : IO Json := do
  let value ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
  unless value.getObj?.isOk do throw (IO.userError s!"Expected a JSON object in {path}")
  return value

def readRequest (path : System.FilePath) : IO (List Json) := do
  let lines := (← IO.FS.readFile path).splitOn "\n" |>.filter (!blank ·)
  let records ← lines.mapM fun line => do
    let row ← IO.ofExcept (Json.parse line)
    match field row "kind" with
    | "message" | "authority" =>
      if blank (field row "text") then throw (IO.userError s!"Missing text in {path}")
    | "baseline" =>
      if blank (field row "revision") || !(get row "status").getArr?.isOk ||
          !(get row "sources").getArr?.isOk then
        throw (IO.userError s!"Record revision, status and sources in {path}")
    | "binding" =>
      unless (get row "binding").getObj?.isOk && !blank (field row "revision") do
        throw (IO.userError s!"Missing bound authority in {path}")
    | _ => throw (IO.userError s!"Unknown request record in {path}")
    pure row
  unless records.any (fun row => field row "kind" != "baseline") do
    throw (IO.userError s!"The assignment is missing in {path}")
  return records

def requestText (path : System.FilePath) : IO String := do
  let rows ← readRequest path
  return "\n".intercalate (rows.filterMap fun row =>
    if ["message","authority"].contains (field row "kind") then some (field row "text") else none)

structure Evidence where
  kind : String
  locator : String
  revision : Option String := none
  deriving FromJson, ToJson, BEq, Repr

def Evidence.valid (item : Evidence) : Bool :=
  !blank item.kind && !blank item.locator && (item.kind != "commit" || item.revision.any (!blank ·))

def evidence (value : Json) : Except String (List Evidence) := do
  let items ← value.getObjValAs? (List Evidence) "evidence"
  unless items.all Evidence.valid do throw "Expected evidence with a kind and locator, plus a revision for commits"
  return items

def current (place result : String) (work : Json) : Bool :=
  field work "occurrence" == place && field work "outcome" == result &&
    !blank (field work "next_action") && (evidence work).toOption.any (!·.isEmpty)

theorem current_bound {place result : String} {work : Json} (ok : current place result work = true) :
    field work "occurrence" = place ∧ field work "outcome" = result ∧
    ∃ items, evidence work = .ok items ∧ items ≠ [] := by
  simp only [current, Bool.and_eq_true, beq_iff_eq] at ok
  refine ⟨ok.1.1.1, ok.1.1.2, ?_⟩
  have present := ok.2
  cases h : evidence work with
  | error msg => simp [h, Except.toOption] at present
  | ok items =>
    refine ⟨items, rfl, ?_⟩
    intro empty
    simp [h, empty, Except.toOption] at present

def oversized (path : System.FilePath) (tasks : List String) : IO Unit := do
  let report ← object path
  unless get report "tasks" == toJson tasks && !blank (field report "reason") &&
      (evidence report).toOption.any (!·.isEmpty) do
    throw (IO.userError s!"Record the assigned tasks, reason and evidence in {path}")

def research (file : String) (data : Json) : Bool :=
  match file with
  | "scout.json" => ["sources", "routes"].all (fun key => (get data key).getArr?.isOk)
  | "falsification.json" => !blank (field data "conclusion") && !(rows (get data "evidence")).isEmpty
  | "attempts.json" =>
    let attempts := rows data
    !attempts.isEmpty && attempts.all fun entry =>
      (get entry "attempt").getNat?.isOk && !blank (field entry "error") &&
        ["missing_lemma","wrong_route","new_obstruction","tooling_defect"].contains (field entry "cause")
  | _ => false

def check (run file : String) : IO UInt32 := do
  unless !run.isEmpty && run.all (fun c => c.isAlphanum || c == '-' || c == '_') &&
      ["scout.json","falsification.json","attempts.json"].contains file do throw (IO.userError "Unknown run record")
  let path := System.FilePath.mk ".specify/workflows/runs" / run / file
  let data ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
  unless research file data do throw (IO.userError s!"Incomplete research record in {path}")
  return 0

end OpenMath.Records
