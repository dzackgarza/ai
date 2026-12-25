import Exp.Model
import Lean
open Lean Elab Command Term Meta Lasso
/- Throwaway experiment: the author's text, elaborated by Lean into the object that `ask` takes. -/
namespace W
declare_syntax_cat wfCond
declare_syntax_cat wfStep
syntax wfBlock := withPosition((colGe wfStep)+)
syntax ident " is " ident : wfCond
syntax "not " wfCond : wfCond
syntax ident ": " ident " writes " ident : wfStep
syntax ident ": " ident " judges " ident " as " sepBy1(ident, " | ") : wfStep
syntax ident ": " ident " answers " sepBy1(ident, " | ") : wfStep
syntax "deliver " ident : wfStep
syntax "finish" : wfStep
syntax "give_up" : wfStep
syntax withPosition("if " wfCond " then" ppLine wfBlock (colGe "else" ppLine wfBlock)?) : wfStep
syntax withPosition("at_most " num " times" ppLine wfBlock colGe "until " wfCond) : wfStep
syntax wfApart := "apart " ident " from " ident
syntax (name := wfCmd) "workflow " ident " where" ppLine "roles " ident,+ wfApart*
  "documents " ident,+ "steps" ppLine wfBlock : command

structure Ctx where
  rs : Array Name
  ds : Array Name
abbrev M := StateT (Array (Name × Array Name)) CommandElabM
def find (what : String) (xs : Array Name) (i : TSyntax `ident) : M (TSyntax `term) := do
  let some k := xs.findIdx? (· == i.getId) | throwErrorAt i "no {what} named '{i.getId}'; declared: {xs}"
  return quote k
def add (i : TSyntax `ident) (rs : Array Name) : M Nat := do
  if (← get).any (·.1 == i.getId) then throwErrorAt i "a step named '{i.getId}' exists already"
  modify (·.push (i.getId, rs)); return (← get).size - 1
def lineOf (s : Syntax) : M Nat := do
  return ((← getFileMap).toPosition (s.getPos?.getD 0)).line
partial def cond : TSyntax `wfCond → M (TSyntax `term)
  | `(wfCond| not $c) => do `(Cond.no $(← cond c))
  | `(wfCond| $s:ident is $r:ident) => do
      let some k := (← get).findIdx? (·.1 == s.getId) | throwErrorAt s "no earlier step named '{s.getId}'"
      `(Cond.last $(quote k) $(← find "declared result" (← get)[k]!.2 r))
  | _ => throwUnsupportedSyntax
mutual
partial def block (c : Ctx) (b : TSyntax ``wfBlock) : M (TSyntax `term) := do
  let `(wfBlock| $ss:wfStep*) := b | throwUnsupportedSyntax
  let ts ← ss.mapM (stepT c)
  ts.pop.foldrM (fun a b => `(Prog.seq $a $b)) ts.back!
partial def stepT (c : Ctx) (s : TSyntax `wfStep) : M (TSyntax `term) := do
  let ln := quote (← lineOf s)
  match s with
  | `(wfStep| $i:ident : $r writes $d) => do
      let r ← find "role" c.rs r; let d ← find "document" c.ds d; let k ← add i #[`done]
      `(Prog.act {line := $ln, id := $(quote k), kind := .write, role := $r, art := $d})
  | `(wfStep| $i:ident : $r judges $d as $rs|*) => do
      let r ← find "role" c.rs r; let d ← find "document" c.ds d
      let n := rs.getElems.map (·.getId); let k ← add i n
      `(Prog.act {line := $ln, id := $(quote k), kind := .judge, role := $r, art := $d, results := $(quote n.size)})
  | `(wfStep| $i:ident : $r answers $rs|*) => do
      let r ← find "role" c.rs r; let n := rs.getElems.map (·.getId); let k ← add i n
      `(Prog.act {line := $ln, id := $(quote k), kind := .ask, role := $r, results := $(quote n.size)})
  | `(wfStep| deliver $d) => do
      let d ← find "document" c.ds d; let k ← add (mkIdent (Name.mkSimple s!"deliver:{← lineOf s}")) #[]
      `(Prog.act {line := $ln, id := $(quote k), kind := .deliver, art := $d})
  | `(wfStep| finish) => do
      let k ← add (mkIdent (Name.mkSimple s!"finish:{← lineOf s}")) #[]
      `(Prog.act {line := $ln, id := $(quote k), kind := .finish})
  | `(wfStep| give_up) => do
      let k ← add (mkIdent (Name.mkSimple s!"give_up:{← lineOf s}")) #[]
      `(Prog.act {line := $ln, id := $(quote k), kind := .giveUp})
  | `(wfStep| if $q then $p $[else $e]?) => do
      let q ← cond q; let p ← block c p
      let e ← match e with | some e => block c e | none => `(Prog.skip)
      `(Prog.ite $q $p $e)
  | `(wfStep| at_most $n times $b until $q) => do
      let b ← block c b; let q ← cond q; `(Prog.loop $n $b $q)
  | _ => throwUnsupportedSyntax
end
@[command_elab wfCmd] def elabWf : CommandElab
  | `(workflow $n where roles $rs,* $aps:wfApart* documents $ds,* steps $b) => do
      let c : Ctx := ⟨rs.getElems.map (·.getId), ds.getElems.map (·.getId)⟩
      let go : M (TSyntax `term × Array (TSyntax `term)) := do
        let p ← block c b
        let ap ← aps.mapM fun
          | `(wfApart| apart $a from $b) => do `(($(← find "role" c.rs a), $(← find "role" c.rs b)))
          | _ => throwUnsupportedSyntax
        return (p, ap)
      let ((p, ap), st) ← go.run #[]
      elabCommand (← `(def $n : Workflow :=
        ⟨$(quote c.rs.size), [$ap,*], $(quote st.size), $p⟩))
  | _ => throwUnsupportedSyntax

/- three library entries, functions of the workflow alone -/
def ev (k : Kind) (person : Option Nat := none) (art : Option Nat := none) (result : Option Nat := none) :
    Formula Pat := .atom ⟨k, person, art, result⟩
def notBefore (q p : Formula Pat) : Formula Pat := .or (.always (.not p)) (.until (.not p) q)
def all (n : Nat) (f : Nat → Formula Pat) : Formula Pat := (List.range n).foldr (fun i g => .and (f i) g) .tt
def Prog.docs : Prog → Nat
  | .skip => 0 | .act a => a.art + 1 | .seq p q | .ite _ p q => max p.docs q.docs | .loop _ b _ => b.docs
structure Entry where
  name : String
  says : Workflow → Formula Pat
def library : List Entry := [
  ⟨"what is delivered was approved as it stands", fun w => all w.prog.docs fun a =>
    .always (.implies (ev .write none a) (notBefore (ev .judge none a (some 0)) (ev .deliver none a)))⟩,
  ⟨"nobody judges what they wrote", fun w => all w.prog.docs fun a => all w.«roles» fun r =>
    .always (.implies (ev .write (some r) a) (.always (.not (ev .judge (some r) a))))⟩,
  ⟨"every run ends by finishing or giving up", fun _ => .eventually (.or (ev .finish) (ev .giveUp))⟩]
def lines (stem : List (State × Nat)) : List Nat :=
  (stem.zip stem.tail).filterMap fun (s, _) => match s.1.stack with
    | .run (.act a) :: _ => some a.line | _ => none
def audit (name : String) (w : Workflow) : IO Unit := do
  IO.println name
  for e in library do
    IO.println <| match ask (e.says w) w with
      | .empty _ => s!"  satisfied      {e.name}"
      | .nonEmpty stem _ => s!"  not satisfied  {e.name}: lines {lines stem}"
end W
open W

workflow design_review where
  roles author, reviewer
  apart author from reviewer
  documents design
  steps
    at_most 3 times
      draft: author writes design
      review: reviewer judges design as approve | reject
    until review is approve
    if review is approve then
      deliver design
      finish
    else
      give_up

workflow late_polish where
  roles author, reviewer
  documents design
  steps
    at_most 3 times
      draft: author writes design
      review: reviewer judges design as approve | reject
    until review is approve
    if review is approve then
      polish: author writes design
      deliver design
      finish

#eval audit "design_review" design_review
#eval audit "late_polish" late_polish

workflow bad_name where
  roles author
  documents design
  steps
    draft: autor writes design
workflow bad_result where
  roles author
  documents design
  steps
    review: author judges design as approve | reject
    if review is aproved then
      finish
workflow no_max where
  roles author
  documents design
  steps
    at_most times
      draft: author writes design
    until draft is done
