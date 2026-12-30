import Std.Data.HashMap
import WorkflowTool.Object
/- Who performs a workflow in Spec Kit, and what else its file says. It is separate from the workflow, and no check
reads it. -/
namespace WorkflowTool

/-- `program` is a shell command, `agent` an integration of Spec Kit such as `claude`. With `json`, the output of the
program is a JSON value, which Spec Kit keeps for later programs. `seconds` is the time after which the run fails. -/
inductive Performer
  | person
  | program (command : String) (json : Bool := false) (seconds : Option Nat := none)
  | agent (integration : String) (model : Option String)
  deriving Repr, DecidableEq, Inhabited

def slug (s : String) : String :=
  "_".intercalate ((s.map fun c => if c.isAlphanum then c else ' ').splitOn " " |>.filter (· ≠ ""))
/-- The names of the steps in Spec Kit, which programs of the user can read: the author's name with `-` for `_`. A name
that stands at several steps, such as `finish`, gets the index in front, and so does one that looks as if it had it. -/
def Workflow.kitIds (w : Workflow) : Array String :=
  let names := (w.decls.steps.map fun s => (slug s.name).replace "_" "-").toArray
  let count := names.foldl (fun (m : Std.HashMap String Nat) n => m.insert n.toLower (m.getD n.toLower 0 + 1)) {}
  let indexed (n : String) := n.startsWith "s" && ((n.drop 1).takeWhile Char.isDigit).toString.length > 0 &&
    ((n.drop 1).dropWhile Char.isDigit).startsWith "-"
  names.mapIdx fun i n => if count.getD n.toLower 0 > 1 || indexed n.toLower then s!"s{i}-{n}" else n

/-- `steps` holds the steps that are not performed by the performer of their role, and `lists` answers the question
whether a list has another item. Whatever is not bound is done by a person. `inputs` holds the given documents that are
an input of the run, with the question that asks for it, and `more` the inputs that no step reads. With `openOnReject`,
a person can answer `reject`, and the question stays open. -/
structure Binding where
  workflow : Workflow
  roles : List (workflow.decls.Role × Performer) := []
  lists : List (String × Performer) := []
  steps : List (workflow.decls.StepRef × Performer) := []
  files : List (workflow.decls.Doc × String) := []
  inputs : List (workflow.decls.Doc × String) := []
  more : List String := []
  openOnReject : Bool := false
  title : String := workflow.name
  version : String := "1.0.0"
  about : String := s!"Exported from the workflow {workflow.name}. Change the source, not this file."
  ids : Array String := workflow.kitIds

namespace Binding
/-- What a `spec_kit` block writes. The rest has its defaults. -/
def of (w : Workflow) (roles : List (w.decls.Role × Performer)) (lists : List (String × Performer))
    (steps : List (w.decls.StepRef × Performer)) (files inputs : List (w.decls.Doc × String)) (more : List String) :
    Binding := {«workflow» := w, roles, lists, steps, files, inputs, more}
def id (b : Binding) (s : b.workflow.decls.StepRef) : String := b.ids.getD s.val ""
def file (b : Binding) (d : b.workflow.decls.Doc) : Option String := (b.files.find? (·.1 == d)).map (·.2)
def performer (b : Binding) (s : b.workflow.decls.StepRef) : Performer :=
  ((b.steps.find? (·.1 == s)).map (·.2)).getD <| match b.workflow.decls.act s with
  | .another l => ((b.lists.find? (·.1 == l)).map (·.2)).getD .person
  | a => (a.role.bind fun r => (b.roles.find? (·.1 == r)).map (·.2)).getD .person
/-- The input that a step reads, if the step is the supplying of a document that is an input of the run. -/
def input (b : Binding) (s : b.workflow.decls.StepRef) : Option String := match b.workflow.decls.act s with
  | .given _ d => if b.inputs.any (·.1 == d) then some (b.workflow.decls.docs.get d) else none
  | _ => none
/-- The input by which the answer to a step of a person can be given. -/
def answerInput (b : Binding) (s : b.workflow.decls.StepRef) : String := (b.id s).replace "-" "_" ++ "_result"
end Binding

/-- `docs/change.md` for item 2 is `docs/change-2.md`. -/
def numbered (path : String) (items : List String) : String :=
  if items.isEmpty then path else
    let mark := "".intercalate (items.map ("-" ++ ·))
    let parts := path.splitOn "/"
    let name := parts.getLast?.getD ""
    let name := match name.splitOn "." with
      | [] => mark
      | [n] => n ++ mark
      | n :: ext => n ++ mark ++ "." ++ ".".intercalate ext
    "/".intercalate (parts.dropLast ++ [name])
end WorkflowTool
