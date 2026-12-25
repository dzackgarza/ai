import WorkflowTool.Audit
/- Names in exported files. Each starts with the index of what it names, so two names never clash. -/
namespace WorkflowTool
def slug (s : String) : String :=
  "_".intercalate ((s.map fun c => if c.isAlphanum then c else ' ').splitOn " " |>.filter (· ≠ ""))
def Workflow.stepId (w : Workflow) (s : w.decls.StepRef) : String := s!"s{s.val}_{slug (w.decls.steps.get s).name}"
def Workflow.roleId (w : Workflow) (r : w.decls.Role) : String := s!"r{r.val}_{slug (w.decls.roles.get r)}"
def Workflow.docId (w : Workflow) (d : w.decls.Doc) : String := s!"d{d.val}_{slug (w.decls.docs.get d)}"
def Workflow.resultWord (w : Workflow) (a : w.decls.Answer) : String := (w.decls.result a).1
def Workflow.resultWords (w : Workflow) (s : w.decls.StepRef) : List String := (w.decls.act s).results.map (·.1)
def Kind.word : Kind → String
  | .write => "write" | .judge => "judge" | .answer => "answer" | .deliver => "deliver"
  | .finish => "finish" | .giveUp => "give_up" | .limit => "limit"
def Meaning.word : Meaning → String
  | .accepts => "accepts" | .rejects => "rejects" | .plain => "plain"
end WorkflowTool
