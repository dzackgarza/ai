/-
The formal object. A workflow is one value of the type `Workflow`. Roles, documents, steps and results are
referred to by an index into the declarations, so a reference to something that is not declared cannot be written.
Names and instructions are text. No check reads them.
-/
namespace WorkflowTool

/-- What a declared result means. The author declares it. No check reads the word. `failed` is a result of a writing or
a delivery that did not succeed. -/
inductive Meaning | accepts | rejects | plain | failed
  deriving DecidableEq, Hashable, Repr, Inhabited

/-- The names of one or more results. A step without a result could not be left. -/
structure Words where
  first : String
  rest : List String := []
  deriving DecidableEq, Repr, Inhabited
def Words.all (w : Words) : List String := w.first :: w.rest

inductive Kind | write | judge | answer | deliver | finish | giveUp | limit
  deriving DecidableEq, Hashable, Repr, Inhabited

/-- What a step does. `given` is a document that exists before the run, from the role that supplied it.
`another` is the question whether a list has another item. `limit` records that a loop ended at its maximum. -/
inductive Act (roles docs : Nat)
  | given (role : Fin roles) (doc : Fin docs)
  | write (role : Fin roles) (doc : Fin docs) (succeeds : Words) (fails : List String)
  | judge (role : Fin roles) (doc : Fin docs) (standard : Option (Fin docs)) (accepts rejects : Words)
  | answer (role : Fin roles) (results : Words)
  | deliver (role : Fin roles) (doc : Fin docs) (succeeds : Words) (fails : List String)
  | another (list : String)
  | finish
  | giveUp
  | limit
  deriving Repr

namespace Act
variable {roles docs : Nat}
def results : Act roles docs → List (String × Meaning)
  | judge _ _ _ yes no => yes.all.map (·, .accepts) ++ no.all.map (·, .rejects)
  | answer _ rs => rs.all.map (·, .plain)
  | write _ _ yes no | deliver _ _ yes no => yes.all.map (·, .plain) ++ no.map (·, .failed)
  | another _ => [("yes", .plain), ("no", .plain)]
  | _ => [("done", .plain)]
def kind : Act roles docs → Kind
  | given .. | write .. => .write
  | judge .. => .judge
  | answer .. | another _ => .answer
  | deliver .. => .deliver
  | finish => .finish
  | giveUp => .giveUp
  | limit => .limit
def role : Act roles docs → Option (Fin roles)
  | given r _ | write r .. | judge r .. | answer r _ | deliver r .. => some r
  | _ => none
def doc : Act roles docs → Option (Fin docs)
  | given _ d | write _ d .. | judge _ d .. | deliver _ d .. => some d
  | _ => none
def standard : Act roles docs → Option (Fin docs)
  | judge _ _ s .. => s
  | _ => none
/-- Every step can be left. -/
theorem results_pos (a : Act roles docs) : 0 < a.results.length := by
  cases a <;> simp [results, Words.all] <;> omega
end Act

/-- One declared step. `line` is where the author wrote it, `text` the instructions for whoever performs it. -/
structure Step (roles docs : Nat) where
  line : Nat
  name : String
  act : Act roles docs
  text : String := ""
  deriving Repr

structure Decls where
  roles : List String
  docs : List String
  steps : List (Step roles.length docs.length)

namespace Decls
abbrev Role (D : Decls) := Fin D.roles.length
abbrev Doc (D : Decls) := Fin D.docs.length
abbrev StepRef (D : Decls) := Fin D.steps.length
def act (D : Decls) (s : D.StepRef) : Act D.roles.length D.docs.length := (D.steps.get s).act
/-- The number of results that the step declares. -/
def count (D : Decls) (s : D.StepRef) : Nat := (D.act s).results.length
/-- One declared result of one declared step. -/
abbrev Answer (D : Decls) := (s : D.StepRef) × Fin (D.count s)
def result (D : Decls) (a : D.Answer) : String × Meaning := (D.act a.1).results.get a.2
end Decls

/-- `last a` holds when `a` is the latest result of its step. It does not hold for a step that has not run. -/
inductive Cond (D : Decls)
  | last (a : D.Answer)
  | no (c : Cond D)
  | both (c d : Cond D)
  | either (c d : Cond D)
  deriving DecidableEq

/-- A loop runs its body once and then at most `more` times. Ending at the maximum is an event of its own, `limit`. -/
inductive Prog (D : Decls)
  | skip
  | act (s : D.StepRef)
  | seq (p q : Prog D)
  | ite (c : Cond D) (p q : Prog D)
  | loop (more : Nat) (body : Prog D) (until_ : Cond D) (limit : D.StepRef)
  deriving DecidableEq

def Prog.steps {D : Decls} : Prog D → List D.StepRef
  | .skip => []
  | .act s => [s]
  | .seq p q | .ite _ p q => p.steps ++ q.steps
  | .loop _ b _ l => b.steps ++ [l]
/-- Limits stand at loops and nowhere else. -/
def Prog.limitsAtLoops {D : Decls} : Prog D → Bool
  | .skip => true
  | .act s => (D.act s).kind != .limit
  | .seq p q | .ite _ p q => p.limitsAtLoops && q.limitsAtLoops
  | .loop _ b _ l => b.limitsAtLoops && (D.act l).kind == .limit

/-- `apart` holds the pairs of roles that are different parties, `goals` the documents that a finished run has
delivered, `appeals` the pairs of an appeal and the judgement that it can overrule. -/
structure Workflow where
  name : String
  decls : Decls
  apart : List (decls.Role × decls.Role) := []
  goals : List decls.Doc := []
  appeals : List (decls.StepRef × decls.StepRef) := []
  prog : Prog decls
  /-- No role is kept apart from itself, so the roles can always be filled. -/
  distinct : ∀ p ∈ apart, p.1 ≠ p.2 := by decide
  /-- Every declared step stands at one place, in the order of the declarations. -/
  inOrder : prog.steps = List.finRange decls.steps.length := by decide +kernel
  limits : prog.limitsAtLoops = true := by decide +kernel

def Workflow.steps (w : Workflow) : List w.decls.StepRef := List.finRange w.decls.steps.length
def Workflow.judges (w : Workflow) : List w.decls.StepRef := w.steps.filter fun s => (w.decls.act s).kind == .judge

end WorkflowTool
