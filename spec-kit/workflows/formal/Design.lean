import Orchestrator

open Lean

namespace OpenMath.Design

open Wire Orchestrator

def refused {α : Type} (message : String) : IO α := throw (IO.userError message)

def record (name : String) : System.FilePath := System.FilePath.mk ".specify/workflows/runs" / name

def heading (source title : String) : Except String String :=
  match source.splitOn title with
  | _ :: rest@(_ :: _) => .ok (strip (((title ++ title.intercalate rest).splitOn "\n## ").headD ""))
  | _ => .error s!"The source has no section {title}"

def authority (name : String) : IO Json := do
  let request := strip (← IO.FS.readFile (record name / "request.md"))
  let home := (← IO.getEnv "HOME").getD ""
  let rules ← IO.FS.readFile (home ++ "/ai/opencode/skills/procedure-enforcement/SKILL.md")
  let laws ← IO.FS.readFile (home ++ "/ai/docs/workflow-laws.md")
  let constitution ← IO.FS.readFile ".specify/memory/constitution.md"
  if request.isEmpty then refused "Record the original request, starting revision and corrections"
  return Json.mkObj [("request", .str request),
    ("recovery", .str (← IO.ofExcept (heading rules "## Repair procedure"))),
    ("questions", .str (← IO.ofExcept (heading laws "## Before you write a step"))),
    ("validation", .str (← IO.ofExcept (heading rules "## Validation checklist"))),
    ("principles", .str (← IO.ofExcept (heading constitution "## Core Principles")))]

def studied (unit : String) : Except String String :=
  let usage := "Use design:specs/FEATURE:INTERVENTION for the process under study"
  match unit.splitOn ":" with
  | scheme :: feature :: rest@(_ :: _) =>
    if scheme == "design" && !blank (":".intercalate rest) && feature.startsWith "specs/"
        && !(feature.splitOn "/").contains ".." then .ok feature else .error usage
  | _ => .error usage

theorem studied_specs {unit feature : String} (found : studied unit = .ok feature) :
    feature.startsWith "specs/" = true := by
  unfold studied at found
  split at found
  · split at found
    · simp_all
    · cases found
  · cases found

def git (arguments : Array String) : IO String := do
  let out ← IO.Process.output { cmd := "git", args := arguments }
  if out.exitCode != 0 then
    refused s!"git {" ".intercalate arguments.toList} exited {out.exitCode}: {strip out.stderr}"
  return out.stdout

def document (name file : String) : IO (List (String × Json)) := do
  let state ← IO.ofExcept (Json.parse (← IO.FS.readFile (record name / "state.json")))
  let feature ← IO.ofExcept (studied (text (get (get state "inputs") "work_unit")))
  let path := feature ++ "/" ++ file
  let revision := strip (← git #["rev-parse", "HEAD"])
  let content ← git #["show", s!"{revision}:{path}"]
  if blank content || content != (← IO.FS.readFile path) then refused s!"Commit the current {path} before continuing"
  return [("path", .str path), ("revision", .str revision), ("content", .str content)]

def stated (label : String) (allowed : Char → Bool) (notes : String) : List String :=
  (notes.splitOn "\n").filterMap fun line =>
    let value := String.ofList (line.toList.drop label.length)
    if line.startsWith label && !value.isEmpty && value.all allowed then some value else none

def wordy (c : Char) : Bool := c.isAlphanum || c == '_' || c.toNat > 127

def cites (item source : String) : Bool :=
  let pieces := (source.splitOn item).toArray
  (List.range (pieces.size - 1)).any fun index =>
    let before := pieces[index]!
    let after := pieces[index + 1]!
    let previous := if before.isEmpty then (if index == 0 then none else item.toList.getLast?) else before.toList.getLast?
    let next := if after.isEmpty then (if index + 2 == pieces.size then none else item.toList.head?) else after.toList.head?
    !(previous.any wordy) && !(next.any wordy)

def one (label : String) (allowed : Char → Bool) (notes : String) : IO String := do
  match stated label allowed notes with
  | [value] => return value
  | found => refused s!"work.md states {found.length} lines that start with {label}; state one"

def home : IO String := do return (← IO.getEnv "HOME").getD ""

def definitionOf (name : String) : IO String := do return (← home) ++ "/ai/spec-kit/workflows/" ++ name ++ ".yml"

partial def stepNamed (decision : String) : List Json → Option Json
  | [] => none
  | step :: rest =>
    if get step "id" == .str decision then some step
    else stepNamed decision (rows (get step "steps") ++ rows (get step "then") ++ rows (get step "else") ++ rest)

def stepOf (name decision : String) : IO (Option Json) := do
  let definition ← definitionOf name
  if !(← System.FilePath.pathExists definition) then return none
  let out ← IO.Process.output { cmd := "yq", args := #["-o=json", "-I=0", ".", definition] }
  if out.exitCode != 0 then refused s!"yq could not read {definition}: {strip out.stderr}"
  let workflow ← IO.ofExcept (Json.parse out.stdout)
  if get (get workflow "workflow") "id" != .str name then refused "The installed workflow ID differs from the assignment"
  return stepNamed decision (rows (get workflow "steps"))

def decisionText (name decision : String) : IO String := do
  match ← stepOf name decision with
  | some step => return (Json.mkObj ((entries step).filter fun field => !["steps", "then", "else"].contains field.1)).pretty
  | none => return ""

def proposal (name file research : String) : IO Json := do
  let plan ← document name file
  let content := text ((plan.lookup "content").getD .null)
  let notes ← IO.FS.readFile (record name / "work.md")
  let findings := stated "Finding: " (fun c => !space c) notes
  let observed ← IO.FS.readFile research
  if findings.isEmpty || findings.any (fun item => !cites item observed || !cites item content) then
    refused "Cite the same finding IDs in the observations, plan and decision"
  let workflow ← one "Workflow: " (fun c => c.isLower || c.isDigit || c == '-') notes
  let decision ← one "Decision: " (fun c => c.isAlphanum || c == '_' || c == '-') notes
  let sentence := fun (_ : Char) => true
  let identifier := fun (c : Char) => c.isAlphanum || c == '_' || c == '-'
  let shortcut ← one "Shortcut: " sentence notes
  let refusal ← one "Refused by: " identifier notes
  let retreat ← one "Not done: " identifier notes
  let standard ← one "Standard: " sentence notes
  let before ← decisionText workflow decision
  return Json.mkObj (plan ++ [("findings", toJson findings), ("name", .str workflow), ("decision", .str decision),
    ("before", .str before), ("digest", .str (← sha256 before)),
    ("shortcut", .str shortcut), ("refused_by", .str refusal), ("not_done", .str retreat),
    ("standard", .str standard)])

/-- What the plan says about an agent that skips the work is a claim about the installed definition,
so it is read there. `none` is the statement that the step has no such check or no such result.
`reject` is no answer for "not done": it repeats the step and keeps nothing. -/
def unmet (decision : String) (step refusing : Option Json) (refusal retreat : String) : Option String :=
  if refusal != "none" && (refusing.map (get · "type")) != some "shell" then
    some s!"No program step {refusal} exists to refuse the shortcut. Name the step that does, or none"
  else if retreat != "none" && (retreat == "reject" || !(rows (get (step.getD .null) "options")).contains (.str retreat)) then
    some s!"The step {decision} has no result {retreat}. Name one of its results, or none"
  else none

def installed (name decision digest route refusal retreat : String) : IO Json := do
  let after ← decisionText name decision
  if after.isEmpty then refused "Install the planned decision before resuming"
  if route == "change" && (← sha256 after) == digest then
    refused "The planned decision is unchanged. Deliver the workflow change and resume this check"
  if let some reason := unmet decision (← stepOf name decision) (← stepOf name refusal) refusal retreat then
    refused reason
  return Json.mkObj [("name", .str name), ("decision", .str decision), ("after", .str after),
    ("sha256", .str (← fileDigest (← definitionOf name)))]

def command : List String → IO Json
  | ["authority", name] => authority name
  | ["document", name, file] => do return Json.mkObj (← document name file)
  | ["proposal", name, file, research] => proposal name file research
  | ["installed", name, decision, digest, route, refusal, retreat] =>
    installed name decision digest route refusal retreat
  | _ => refused ("usage: flow design authority RUN | document RUN FILE | proposal RUN FILE RESEARCH"
      ++ " | installed NAME DECISION DIGEST ROUTE REFUSED_BY NOT_DONE")

def main (arguments : List String) : IO UInt32 := do
  try
    IO.println (← command arguments).compress
    return 0
  catch error =>
    IO.eprintln error
    return 1

end OpenMath.Design
