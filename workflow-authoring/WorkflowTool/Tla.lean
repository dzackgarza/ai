import WorkflowTool.Names
open Lasso
/-
The TLA+ output. It holds only data: the generic modules `WorkflowRun` and `Property` in `tla/` say what a run is and
what a property means. Each entry of the library becomes one configuration file.
-/
namespace WorkflowTool.Tla

def tuple (l : List String) : String := s!"<<{", ".intercalate l}>>"
def set (l : List String) : String := "{" ++ ", ".intercalate l ++ "}"
def str (s : String) : String := s!"\"{s}\""

def cond (w : Workflow) : Cond w.decls → String
  | .last a => s!"[op |-> \"is\", step |-> {str (w.stepId a.1)}, result |-> {str (w.resultWord a)}]"
  | .no c => s!"[op |-> \"not\", arg |-> {cond w c}]"
  | .both c d => s!"[op |-> \"and\", left |-> {cond w c}, right |-> {cond w d}]"
  | .either c d => s!"[op |-> \"or\", left |-> {cond w c}, right |-> {cond w d}]"

structure Table where
  nodes : Array String := #[]
  loops : Nat := 0
abbrev M := StateM Table
def add (s : String) : M Nat := do
  modify fun t => {t with nodes := t.nodes.push s}; return (← get).nodes.size
/-- Writes the nodes of `p`, which is followed by node `next`, and returns the first one. 0 is the end. -/
def prog (w : Workflow) (next : Nat) : Prog w.decls → M Nat
  | .skip => return next
  | .act s => add s!"[op |-> \"event\", step |-> {str (w.stepId s)}, next |-> {next}]"
  | .seq p q => do prog w (← prog w next q) p
  | .ite c p q => do
      let no ← prog w next q; let yes ← prog w next p
      add s!"[op |-> \"test\", cond |-> {cond w c}, yes |-> {yes}, no |-> {no}]"
  | .loop more body until_ limit => do
      let limit ← add s!"[op |-> \"event\", step |-> {str (w.stepId limit)}, next |-> {next}]"
      let loop := (← get).loops + 1
      modify fun t => {t with loops := loop}
      let again ← add ""
      let body ← prog w again body
      modify fun t => {t with nodes := t.nodes.set! (again - 1) s!"[op |-> \"again\", loop |-> {loop}, max |-> {more + 1}, until |-> {cond w until_}, body |-> {body}, done |-> {next}, limit |-> {limit}]"}
      add s!"[op |-> \"enter\", loop |-> {loop}, body |-> {body}]"

def pat (w : Workflow) (p : Pat w.decls) : Except String String :=
  let part {α} (f : α → String) (o : Option α) := str ((o.map f).getD "any")
  if p.answer.isSome then .error "a property about one exact result has no TLA+ form yet" else
  .ok s!"Ev({str p.kind.word}, {part w.stepId p.step}, {part w.roleId p.person}, {part w.docId p.doc}, {part Meaning.word p.means})"

def formula (w : Workflow) : F w.decls → Except String String
  | .tt => .ok "True"
  | .ff => .ok "False"
  | .atom p => pat w p
  | .not p => return s!"Not({← formula w p})"
  | .and p q => return s!"And(\{{← formula w p}, {← formula w q}})"
  | .or p q => return s!"Or(\{{← formula w p}, {← formula w q}})"
  | .implies p q => return s!"Or(\{Not({← formula w p}), {← formula w q}})"
  | .iff p q => do
      let p ← formula w p; let q ← formula w q
      return s!"Or(\{And(\{{p}, {q}}), And(\{Not({p}), Not({q})})})"
  | .next p => return s!"Next_({← formula w p})"
  | .until p q => return s!"Until({← formula w p}, {← formula w q})"
  | .release p q => return s!"Not(Until(Not({← formula w p}), Not({← formula w q})))"
  | .eventually p => return s!"Eventually({← formula w p})"
  | .always p => return s!"Always({← formula w p})"

/-- One question to TLC: `name.cfg`, and whether TLC has to find a run that breaks it. -/
structure Question where
  name : String
  breaks : Bool

def questions (w : Workflow) (verdicts : List (Entry × Verdict w)) : List Question :=
  verdicts.flatMap fun (e, v) => match v with
    | .notFinished => []
    | .doesNotApply => [⟨e.law ++ "_applies", false⟩]
    | .satisfied => [⟨e.law ++ "_applies", true⟩, ⟨e.law, false⟩]
    | .broken _ => [⟨e.law ++ "_applies", true⟩, ⟨e.law, true⟩]

def module (w : Workflow) (es : List Entry) : Except String String := do
  let D := w.decls
  let (first, t) := (prog w 0 w.prog).run {}
  let step s :=
    let a := D.act s
    let of (m : Meaning) := set ((a.results.filter (·.2 == m)).map (str ·.1))
    s!"  {w.stepId s} |-> [kind |-> {str a.kind.word}, role |-> {str ((a.role.map w.roleId).getD "none")}, doc |-> {str ((a.doc.map w.docId).getD "none")}, results |-> {tuple ((w.resultWords s).map str)}, accepts |-> {of .accepts}, rejects |-> {of .rejects}, fails |-> {of .failed}]"
  let asks ← es.mapM fun e => do
    let says ← (e.says w).mapM (formula w)
    let applies ← (e.applies w).mapM fun φ => return s!"Not({← formula w φ})"
    let ask (l : List String) := s!"Ask({set (if l.isEmpty then ["True"] else l)})"
    return s!"\\* {e.name}\n{e.law} == {ask says}\n\\* \"No run is one that this property speaks about.\"\n{e.law}_applies == {ask applies}\n"
  return s!"---- MODULE {w.name} ----
\\* Written by the workflow tool. Change the source of the workflow, not this file.
EXTENDS Naturals, Sequences, Property
VARIABLES at, round, last, who, event, owed
Steps_ == [
{",\n".intercalate (w.steps.map step)}]
Nodes_ == <<
{",\n".intercalate (t.nodes.toList.map ("  " ++ ·))}>>
INSTANCE WorkflowRun WITH
  Roles <- {tuple (w.roleRefs.map (str ∘ w.roleId))},
  Apart <- {set (w.apart.map fun (a, b) => tuple [str (w.roleId a), str (w.roleId b)])},
  Steps <- Steps_, Nodes <- Nodes_, First <- {first}, Loops <- {t.loops}

{"\n".intercalate asks}====
"
def config (name : String) : String := s!"INIT {name}\nNEXT Next\nINVARIANT Satisfied\nCHECK_DEADLOCK FALSE\n"
end WorkflowTool.Tla
