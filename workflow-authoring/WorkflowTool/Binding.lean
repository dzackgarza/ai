import WorkflowTool.Object
/- Who performs a workflow in Spec Kit. It is separate from the workflow, and no check reads it. -/
namespace WorkflowTool

/-- `program` is a shell command, `agent` an integration of Spec Kit such as `claude`. -/
inductive Performer
  | person
  | program (command : String)
  | agent (integration : String) (model : Option String)
  deriving Repr, DecidableEq, Inhabited

/-- `lists` answers the question whether a list has another item. Whatever is not bound is done by a person. -/
structure Binding where
  workflow : Workflow
  roles : List (workflow.decls.Role × Performer) := []
  lists : List (String × Performer) := []
  files : List (workflow.decls.Doc × String) := []

namespace Binding
def file (b : Binding) (d : b.workflow.decls.Doc) : Option String := (b.files.find? (·.1 == d)).map (·.2)
def performer (b : Binding) (s : b.workflow.decls.StepRef) : Performer :=
  match b.workflow.decls.act s with
  | .another l => ((b.lists.find? (·.1 == l)).map (·.2)).getD .person
  | a => (a.role.bind fun r => (b.roles.find? (·.1 == r)).map (·.2)).getD .person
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
