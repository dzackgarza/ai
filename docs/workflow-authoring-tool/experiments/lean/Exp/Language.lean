import Exp.Model
import Lean
open Lean Elab Command Term Meta Lasso
/- Experiment: the author's text, elaborated by Lean into the object that `ask` takes. -/
namespace W
declare_syntax_cat wfCond
declare_syntax_cat wfStep
syntax wfBlock := withPosition((colGe wfStep)+)
syntax ident " is " ident : wfCond
syntax "(" wfCond ")" : wfCond
syntax:60 "not " wfCond:60 : wfCond
syntax:50 wfCond:51 " and " wfCond:50 : wfCond
syntax:40 wfCond:41 " or " wfCond:40 : wfCond
syntax wfWords := sepBy1(ident, " | ")
syntax ident ": " ident " writes " ident : wfStep
syntax ident ": " ident " delivers " ident : wfStep
syntax ident ": " ident " judges " ident (" against " ident)? (" overruling " ident,+)?
  " accepts " wfWords " rejects " wfWords : wfStep
syntax ident ": " ident " answers " wfWords : wfStep
syntax "finish" : wfStep
syntax "give_up" : wfStep
syntax withPosition("if " wfCond " then" ppLine wfBlock (colGe "else" ppLine wfBlock)?) : wfStep
syntax withPosition("at_most " num " times" ppLine wfBlock colGe "until " wfCond) : wfStep
syntax withPosition("for_each " ident " at_most " num (" with " ident,+)? ppLine wfBlock) : wfStep
syntax wfApart := "apart " ident " from " ident
syntax wfGiven := "given " ident " by " ident
syntax wfGoal := "goal " ident
syntax (name := wfCmd) "workflow " ident " where" ppLine "roles " ident,+ wfApart*
  "documents " ident,+ wfGiven* wfGoal* "steps" ppLine wfBlock : command

structure Ctx where
  rs : Array Name
  ds : Array (Name × Nat)
  pre : String := ""
structure St where
  scope : Array (Name × Nat × Array Name) := #[]
  table : Array (String × Array String) := #[]
  docs : Nat
abbrev M := StateT St CommandElabM
def find (what : String) (xs : Array Name) (i : TSyntax `ident) : M Nat := do
  let some k := xs.findIdx? (· == i.getId) | throwErrorAt i "no {what} named '{i.getId}'; declared: {xs}"
  return k
def Ctx.doc (c : Ctx) (i : TSyntax `ident) : M Nat := do
  let some (_, k) := c.ds.reverse.find? (·.1 == i.getId)
    | throwErrorAt i "no document named '{i.getId}'; declared: {c.ds.map (·.1)}"
  return k
def new (c : Ctx) (n : String) (rs : Array String) : M Nat := do
  modify fun s => {s with table := s.table.push (c.pre ++ n, rs)}; return (← get).table.size - 1
def add (c : Ctx) (i : TSyntax `ident) (rs : Array Name) : M Nat := do
  if (← get).scope.any (·.1 == i.getId) then throwErrorAt i "a step named '{i.getId}' exists already"
  let k ← new c (toString i.getId) (rs.map toString)
  modify fun s => {s with scope := s.scope.push (i.getId, k, rs)}; return k
def lineOf (s : Syntax) : M Nat := do
  return ((← getFileMap).toPosition (s.getPos?.getD 0)).line
def earlier (s : TSyntax `ident) : M (Nat × Array Name) := do
  let some (_, r) := (← get).scope.find? (·.1 == s.getId) | throwErrorAt s "no earlier step named '{s.getId}'"
  return r
partial def cond : TSyntax `wfCond → M (TSyntax `term)
  | `(wfCond| not $c) => do `(Cond.no $(← cond c))
  | `(wfCond| ($c)) => cond c
  | `(wfCond| $c and $d) => do `(Cond.both $(← cond c) $(← cond d))
  | `(wfCond| $c or $d) => do `(Cond.either $(← cond c) $(← cond d))
  | `(wfCond| $s:ident is $r:ident) => do
      let (k, rs) ← earlier s
      `(Cond.last $(quote k) $(quote (← find "declared result" rs r)))
  | _ => throwUnsupportedSyntax
def words : TSyntax ``wfWords → M (Array (TSyntax `ident))
  | `(wfWords| $rs|*) => return rs.getElems
  | _ => throwUnsupportedSyntax
def qSome (o : Option Nat) : CommandElabM (TSyntax `term) := match o with
  | none => `(none) | some k => `(some $(quote k))
mutual
partial def block (c : Ctx) (b : TSyntax ``wfBlock) : M (TSyntax `term) := do
  let `(wfBlock| $ss:wfStep*) := b | throwUnsupportedSyntax
  let ts ← ss.mapM (stepT c)
  ts.pop.foldrM (fun a b => `(Prog.seq $a $b)) ts.back!
partial def stepT (c : Ctx) (s : TSyntax `wfStep) : M (TSyntax `term) := do
  let ln := quote (← lineOf s)
  match s with
  | `(wfStep| $i:ident : $r writes $d) => do
      let r ← find "role" c.rs r; let d ← c.doc d; let k ← add c i #[`done]
      `(Prog.act {line := $ln, id := ($(quote k)), kind := .write, role := (some $(quote r)), «doc» := (some $(quote d))})
  | `(wfStep| $i:ident : $r delivers $d) => do
      let r ← find "role" c.rs r; let d ← c.doc d; let k ← add c i #[`done]
      `(Prog.act {line := $ln, id := ($(quote k)), kind := .deliver, role := (some $(quote r)), «doc» := (some $(quote d))})
  | `(wfStep| $i:ident : $r judges $d $[against $g]? $[overruling $os,*]? accepts $ya rejects $no) => do
      let r ← find "role" c.rs r; let d ← c.doc d; let g ← g.mapM c.doc
      let os : Array (TSyntax `term) ← (os.map (·.getElems) |>.getD #[]).mapM fun o => do return quote (← earlier o).1
      let ya ← words ya; let no ← words no
      let ns := (ya ++ no).map (·.getId)
      if ns.toList.eraseDups.length != ns.size then throwErrorAt i "a result is declared twice"
      let k ← add c i ns
      let ms ← ya.mapM (fun _ => `(Meaning.accepts)); let ns ← no.mapM (fun _ => `(Meaning.rejects))
      `(Prog.act {line := $ln, id := ($(quote k)), kind := .judge, role := (some $(quote r)), «doc» := (some $(quote d)), standard := $(← qSome g), overrules := [$os,*], results := [$(ms ++ ns),*]})
  | `(wfStep| $i:ident : $r answers $rs) => do
      let r ← find "role" c.rs r; let n := (← words rs).map (·.getId); let k ← add c i n
      `(Prog.act {line := $ln, id := ($(quote k)), kind := .answer, role := (some $(quote r)), results := List.replicate $(quote n.size) .plain})
  | `(wfStep| finish) => do
      `(Prog.act {line := $ln, id := $(quote (← new c "finish" #["done"])), kind := .finish})
  | `(wfStep| give_up) => do
      `(Prog.act {line := $ln, id := $(quote (← new c "give_up" #["done"])), kind := .giveUp})
  | `(wfStep| if $q then $p $[else $e]?) => do
      let q ← cond q; let p ← block c p
      let e ← match e with | some e => block c e | none => `(Prog.skip)
      `(Prog.ite $q $p $e)
  | `(wfStep| at_most $n times $b until $q) => do
      if n.getNat == 0 then throwErrorAt n "a loop runs at least once"
      let b ← block c b; let q ← cond q; let k ← new c "limit reached" #["done"]
      `(Prog.loop $(quote (n.getNat - 1)) $b $q {line := $ln, id := ($(quote k)), kind := .limit})
  | `(wfStep| for_each $x at_most $n $[with $ds,*]? $b) => do
      -- one copy of the body for each item, with documents of its own; an answer says whether there is another item
      let ds := (ds.map (·.getElems) |>.getD #[]).map (·.getId)
      let mut copies := #[]
      for i in [1 : n.getNat + 1] do
        let st ← get
        let c' := {c with ds := c.ds ++ ds.mapIdx (fun j d => (d, st.docs + j)), pre := c.pre ++ s!"{x.getId} {i}: "}
        set {st with docs := st.docs + ds.size}
        let k ← new c' "is there one" #["yes", "no"]
        let b ← block c' b
        modify fun s => {s with scope := st.scope}
        copies := copies.push (quote k, b)
      copies.foldrM (init := ← `(Prog.skip)) fun (k, b) r =>
        `(Prog.seq (.act {line := $ln, id := $k, kind := .answer, results := [.plain, .plain]})
          (.ite (.last $k 0) (.seq $b $r) .skip))
  | _ => throwUnsupportedSyntax
end
@[command_elab wfCmd] def elabWf : CommandElab
  | `(workflow $n where roles $rs,* $aps:wfApart* documents $ds,* $gs:wfGiven* $goals:wfGoal* steps $b) => do
      let ds := ds.getElems.mapIdx fun i d => (d.getId, i)
      let c : Ctx := ⟨rs.getElems.map (·.getId), ds, ""⟩
      let go : M (TSyntax `term × Array (TSyntax `term) × Array (TSyntax `term)) := do
        let gv : Array (TSyntax `term) ← gs.mapM fun
          | `(wfGiven| given $d by $r) => do
              let k ← new c s!"{d.getId} is given" #["done"]
              `(Prog.act {line := $(quote (← lineOf d)), id := ($(quote k)), kind := .write, role := (some $(quote (← find "role" c.rs r))), «doc» := (some $(quote (← c.doc d)))})
          | _ => throwUnsupportedSyntax
        let p ← block c b
        let p ← gv.foldrM (fun a b => `(Prog.seq $a $b)) p
        let ap : Array (TSyntax `term) ← aps.mapM fun
          | `(wfApart| apart $a from $b) => do
              let x ← find "role" c.rs a; let y ← find "role" c.rs b
              if x == y then throwErrorAt b "a role cannot be apart from itself"
              `(($(quote x), $(quote y)))
          | _ => throwUnsupportedSyntax
        let goals : Array (TSyntax `term) ← goals.mapM fun
          | `(wfGoal| goal $d) => return quote (← c.doc d)
          | _ => throwUnsupportedSyntax
        return (p, ap, goals)
      let ((p, ap, goals), st) ← go.run {docs := ds.size}
      elabCommand (← `(def $n : Workflow :=
        {«roles» := ($(quote c.rs.size)), «apart» := [$ap,*], docs := ($(quote st.docs)), «goals» := [$goals,*], prog := $p, roleNames := $(quote (c.rs.map toString)), «steps» := $(quote st.table)}))
  | _ => throwUnsupportedSyntax
end W
