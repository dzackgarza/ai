import WorkflowTool.Object
import WorkflowTool.Binding
import Lean
open Lean Elab Command Term Meta
/-
The author's text. Lean elaborates it into a value of `Workflow`. Every reference becomes an index with a proof that
it is in range, so an error in this file cannot produce a dangling reference.
-/
namespace WorkflowTool
declare_syntax_cat wfCond
declare_syntax_cat wfStep
syntax wfBlock := withPosition((colGe wfStep)+)
syntax ident " is " ident : wfCond
syntax "(" wfCond ")" : wfCond
syntax:60 "not " wfCond:60 : wfCond
syntax:50 wfCond:51 " and " wfCond:50 : wfCond
syntax:40 wfCond:41 " or " wfCond:40 : wfCond
syntax wfWords := sepBy1(ident, " | ")
syntax wfOutcome := " succeeds " wfWords (" fails " wfWords)?
syntax ident ": " ident " writes " ident (wfOutcome)? (ppSpace str)? : wfStep
syntax ident ": " ident " delivers " ident (wfOutcome)? (ppSpace str)? : wfStep
syntax ident ": " ident " judges " ident (" against " ident)? (" overruling " ident,+)?
  " accepts " wfWords " rejects " wfWords (ppSpace str)? : wfStep
syntax ident ": " ident " answers " wfWords (ppSpace str)? : wfStep
syntax "finish" : wfStep
syntax "give_up" (ppSpace str)? : wfStep
syntax ident ": " "give_up" (ppSpace str)? : wfStep
syntax withPosition("if " wfCond " then" ppLine wfBlock (colGe "else" ppLine wfBlock)?) : wfStep
syntax withPosition("at_most " num " times" ppLine wfBlock colGe "until " wfCond) : wfStep
syntax withPosition("for_each " ident " at_most " num (" with " ident,+)? ppLine wfBlock) : wfStep
syntax wfApart := "apart " ident " from " ident
syntax wfGiven := "given " ident " by " ident
syntax wfGoal := "goal " ident
/-- A workflow. The README of the package describes the language. -/
syntax (name := workflowCmd) "workflow " ident " where" ppLine "roles " ident,+ wfApart*
  "documents " ident,+ wfGiven* wfGoal* "steps" ppLine wfBlock : command

namespace Language
structure Ctx where
  parties : Array Name
  docs : Array (Name × Nat)
  pre : String := ""
structure St where
  scope : Array (Name × Nat × Array Name) := #[]
  made : Array (TSyntax `term) := #[]
  docs : Array String
  appeals : Array (Nat × Nat) := #[]
abbrev M := StateT St CommandElabM

/-- Names go into file names, step ids and conditions of other formats, so they are plain words. -/
def word (i : TSyntax `ident) : CommandElabM Name := do
  let s := i.getId.toString (escape := false)
  unless s.all (fun c => c.isAlphanum || c == '_') && s.any Char.isAlphanum do
    throwErrorAt i "'{s}' is not a name here: use letters without accents, digits and underscores"
  return i.getId
def distinct (what : String) (xs : Array (TSyntax `ident)) : CommandElabM (Array Name) := do
  let mut seen : Array Name := #[]
  for i in xs do
    let n ← word i
    if seen.any (·.toString.toLower == n.toString.toLower) then
      throwErrorAt i "the {what} '{n}' is declared twice (upper and lower case count as the same)"
    seen := seen.push n
  return seen
def find (what : String) (xs : Array Name) (i : TSyntax `ident) : M Nat := do
  let some k := xs.findIdx? (· == i.getId) | throwErrorAt i "no {what} named '{i.getId}'; declared: {xs}"
  return k
def Ctx.doc (c : Ctx) (i : TSyntax `ident) : M Nat := do
  let some (_, k) := c.docs.reverse.find? (·.1 == i.getId)
    | throwErrorAt i "no document named '{i.getId}'; declared: {c.docs.map (·.1)}"
  return k
def fin (k : Nat) : M (TSyntax `term) := `(⟨$(quote k), by decide +kernel⟩)
def lineOf (s : Syntax) : M Nat := do
  return ((← getFileMap).toPosition (s.getPos?.getD 0)).line
def new (c : Ctx) (at_ : Syntax) (n : String) (act : TSyntax `term) (text : Option (TSyntax `str)) : M Nat := do
  let ln ← lineOf at_
  let s ← `(Step.mk $(quote ln) $(quote (c.pre ++ n)) $act $(quote (text.map (·.getString) |>.getD "")))
  modify fun st => {st with made := st.made.push s}; return (← get).made.size - 1
def add (c : Ctx) (i : TSyntax `ident) (results : Array Name) (act : TSyntax `term) (text : Option (TSyntax `str)) :
    M Nat := do
  let n ← word i
  if (← get).scope.any (·.1 == n) then throwErrorAt i "a step named '{n}' exists already"
  let k ← new c i n.toString act text
  modify fun s => {s with scope := s.scope.push (n, k, results)}; return k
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
      `(Cond.last ⟨$(← fin k), $(← fin (← find "declared result" rs r))⟩)
  | _ => throwUnsupportedSyntax
def words : TSyntax ``wfWords → M (Array (TSyntax `ident))
  | `(wfWords| $rs|*) => return rs.getElems
  | _ => throwUnsupportedSyntax
def wordsT (ns : List Name) : M (TSyntax `term) := match ns.map (·.toString (escape := false)) with
  | [] => throwError "no result"
  | n :: ns => `(Words.mk $(quote n) $(quote ns))
/-- The results of a writing or a delivery. Without a line there is one, `done`. -/
def outcome : Option (TSyntax ``wfOutcome) → M (Array Name × TSyntax `term × TSyntax `term)
  | none => return (#[`done], ← `({first := "done"}), ← `([]))
  | some o => do
    let `(wfOutcome| succeeds $yes $[fails $no]?) := o | throwUnsupportedSyntax
    let yes ← words yes
    let no ← match no with | some no => words no | none => pure #[]
    let ns ← distinct "result" (yes ++ no)
    let texts (l : Array Name) : List String := l.toList.map (·.toString (escape := false))
    return (ns, ← wordsT (ns.toList.take yes.size), quote (texts (ns.drop yes.size)))
mutual
partial def block (c : Ctx) (b : TSyntax ``wfBlock) : M (TSyntax `term) := do
  let `(wfBlock| $ss:wfStep*) := b | throwUnsupportedSyntax
  let ts ← ss.mapM (step c)
  ts.pop.foldrM (fun a b => `(Prog.seq $a $b)) ts.back!
partial def step (c : Ctx) (s : TSyntax `wfStep) : M (TSyntax `term) := do
  let act (k : Nat) : M (TSyntax `term) := do `(Prog.act $(← fin k))
  match s with
  | `(wfStep| $i:ident : $r writes $d $[$o:wfOutcome]? $[$t:str]?) => do
      let (ns, yes, no) ← outcome o
      act (← add c i ns (← `(Act.write $(← fin (← find "role" c.parties r)) $(← fin (← c.doc d)) $yes $no)) t)
  | `(wfStep| $i:ident : $r delivers $d $[$o:wfOutcome]? $[$t:str]?) => do
      let (ns, yes, no) ← outcome o
      act (← add c i ns (← `(Act.deliver $(← fin (← find "role" c.parties r)) $(← fin (← c.doc d)) $yes $no)) t)
  | `(wfStep| $i:ident : $r judges $d $[against $g]? $[overruling $os,*]? accepts $ya rejects $no $[$t:str]?) => do
      let r ← fin (← find "role" c.parties r); let d ← fin (← c.doc d)
      let g ← match g with | none => `(none) | some g => do `(some $(← fin (← c.doc g)))
      let os ← (os.map (·.getElems) |>.getD #[]).mapM fun o => return (← earlier o).1
      let ya ← words ya
      let ns ← distinct "result" (ya ++ (← words no))
      let k ← add c i ns (← `(Act.judge $r $d $g $(← wordsT (ns.toList.take ya.size)) $(← wordsT (ns.toList.drop ya.size)))) t
      modify fun s => {s with appeals := s.appeals ++ os.map (k, ·)}
      act k
  | `(wfStep| $i:ident : $r answers $rs $[$t:str]?) => do
      let r ← fin (← find "role" c.parties r); let ns ← distinct "result" (← words rs)
      act (← add c i ns (← `(Act.answer $r $(← wordsT ns.toList))) t)
  | `(wfStep| finish) => do act (← new c s "finish" (← `(Act.finish)) none)
  | `(wfStep| give_up $[$t:str]?) => do act (← new c s "give_up" (← `(Act.giveUp)) t)
  | `(wfStep| $i:ident : give_up $[$t:str]?) => do act (← add c i #[`done] (← `(Act.giveUp)) t)
  | `(wfStep| if $q then $p $[else $e]?) => do
      let q ← cond q; let p ← block c p
      let e ← match e with | some e => block c e | none => `(Prog.skip)
      `(Prog.ite $q $p $e)
  | `(wfStep| at_most $n times $b until $q) => do
      if n.getNat == 0 then throwErrorAt n "a loop runs at least once"
      let b ← block c b; let q ← cond q; let k ← new c s "limit_reached" (← `(Act.limit)) none
      `(Prog.loop $(quote (n.getNat - 1)) $b $q $(← fin k))
  | `(wfStep| for_each $x at_most $n $[with $ds,*]? $b) => do
      -- one copy of the body for each item, with documents of its own; an answer says whether there is another item
      let item ← word x
      if c.parties.contains item then throwErrorAt x "'{item}' is already the name of a role"
      let ds : Array Name ← distinct "document" (ds.map (·.getElems) |>.getD #[])
      let mut copies := #[]
      for i in [1 : n.getNat + 1] do
        let st ← get
        let c' := {c with docs := c.docs ++ ds.mapIdx (fun j d => (d, st.docs.size + j)), pre := c.pre ++ s!"{item} {i}: "}
        set {st with docs := st.docs ++ ds.map fun (d : Name) => c'.pre ++ d.toString}
        let k ← new c' x "is_there_one" (← `(Act.another $(quote item.toString))) none
        let b ← block c' b
        modify fun s => {s with scope := st.scope}
        copies := copies.push (← fin k, b)
      copies.foldrM (init := ← `(Prog.skip)) fun (k, b) r =>
        `(Prog.seq (.act $k) (.ite (.last ⟨$k, ⟨0, by decide +kernel⟩⟩) (.seq $b $r) .skip))
  | _ => throwUnsupportedSyntax
end
end Language

open Language in
@[command_elab workflowCmd] def elabWorkflow : CommandElab
  | `(workflow $n where roles $rs,* $aps:wfApart* documents $ds,* $gs:wfGiven* $goals:wfGoal* steps $b) => do
      let _ ← word n
      let docs ← distinct "document" ds.getElems
      let c : Ctx := {parties := ← distinct "role" rs.getElems, docs := docs.mapIdx fun i d => (d, i)}
      let go : M (TSyntax `term × Array (TSyntax `term) × Array (TSyntax `term) × Array (TSyntax `term)) := do
        let gv : Array (TSyntax `term) ← gs.mapM fun
          | `(wfGiven| given $d by $r) => do
              let act ← `(Act.given $(← fin (← find "role" c.parties r)) $(← fin (← c.doc d)))
              `(Prog.act $(← fin (← new c d s!"{d.getId}_is_given" act none)))
          | _ => throwUnsupportedSyntax
        let p ← block c b
        let p ← gv.foldrM (fun a b => `(Prog.seq $a $b)) p
        let ap : Array (TSyntax `term) ← aps.mapM fun
          | `(wfApart| apart $a from $b) => do
              let x ← find "role" c.parties a; let y ← find "role" c.parties b
              if x == y then throwErrorAt b "a role cannot be apart from itself"
              `(($(← fin x), $(← fin y)))
          | _ => throwUnsupportedSyntax
        let goals : Array (TSyntax `term) ← goals.mapM fun
          | `(wfGoal| goal $d) => do fin (← c.doc d)
          | _ => throwUnsupportedSyntax
        let appeals ← (← get).appeals.mapM fun (a, b) => do `(($(← fin a), $(← fin b)))
        return (p, ap, goals, appeals)
      let ((p, ap, goals, appeals), st) ← go.run {docs := docs.map (·.toString)}
      let dn := mkIdentFrom n (n.getId ++ `decls)
      let strs (xs : Array String) : TSyntax `term := quote xs.toList
      elabCommand (← `(def $dn : Decls := Decls.mk $(strs (c.parties.map (·.toString))) $(strs st.docs) [$(st.made),*]))
      if (← get).messages.hasErrors then return
      elabCommand (← `(def $n : Workflow := Workflow.mk $(quote (toString n.getId)) $dn [$ap,*] [$goals,*] [$appeals,*] $p
        (by decide +kernel) (by decide +kernel) (by decide +kernel)))
  | _ => throwUnsupportedSyntax

/-! The binding: who performs a role when the workflow runs in Spec Kit. -/
declare_syntax_cat wfPerformer (behavior := both)
syntax &"person" : wfPerformer
syntax wfJson := &" json"
/-- `json`: the output is a JSON value, which Spec Kit keeps. `timeout`: the seconds after which the run fails. -/
syntax &"program" str (wfJson)? (&" timeout" num)? : wfPerformer
syntax &"agent" str (&" model" str)? : wfPerformer
declare_syntax_cat wfBind (behavior := both)
/-- For a role, for a list or, before both, for one step. -/
syntax ident " is " wfPerformer : wfBind
/-- A given document that is an input of the run, with the question that asks for it. -/
syntax ident " is " &"input" str : wfBind
syntax ident &" in " str : wfBind
/-- Inputs of the run that no step reads. -/
syntax &"more" &" inputs " ident,+ : wfBind
/-- A person can answer `reject`, and the question stays open. -/
syntax &"reject" &" asks" &" again" : wfBind
syntax &"title" str : wfBind
syntax &"version" str : wfBind
syntax &"about" str : wfBind
/-- Who performs each role in Spec Kit, and in which files the documents are. -/
syntax (name := specKitCmd) "spec_kit " ident " where" withPosition((ppLine colGe wfBind)+) : command

def performer : TSyntax `wfPerformer → CommandElabM (TSyntax `term)
  | `(wfPerformer| person) => `(Performer.person)
  | `(wfPerformer| program $s:str $[$j:wfJson]? $[timeout $n:num]?) => do
      if let some n := n then if n.getNat == 0 then throwErrorAt n "a program has at least one second"
      let n ← match n with | some n => `(some $n) | none => `(none)
      `(Performer.program $s $(quote j.isSome) $n)
  | `(wfPerformer| agent $s:str $[model $m:str]?) => match m with
      | some m => `(Performer.agent $s (some $m)) | none => `(Performer.agent $s none)
  | _ => throwUnsupportedSyntax

@[command_elab specKitCmd] unsafe def elabSpecKit : CommandElab
  | `(spec_kit $n where $bs:wfBind*) => do
      let full ← liftCoreM <| realizeGlobalConstNoOverloadWithInfo n
      let D ← liftCoreM <| evalConstCheck Decls ``Decls (full ++ `decls)
      let lists := (D.steps.filterMap fun (s : Step ..) => match s.act with | .another l => some l | _ => none).eraseDups
      let mut rs : Array Term := #[]; let mut items : Array Term := #[]; let mut files : Array Term := #[]
      let mut seen : Array Name := #[]; let mut own : Array Term := #[]; let mut inputs : Array Term := #[]
      let mut more : Array String := #[]; let mut other : Array (Ident × Term) := #[]
      let last (n : String) := (n.splitOn ": ").getLast?.getD ""
      let ref := fun (k : Nat) => `(⟨$(quote k), by decide +kernel⟩)
      for b in bs do match b with
        | `(wfBind| $i:ident is input $ask:str) =>
            let before := D.steps.filterMap fun (s : Step ..) => match s.act with | .given _ d => some d.val | _ => none
            let some k := before.find? (D.docs[·]? == some (toString i.getId))
              | throwErrorAt i "'{i.getId}' is not a document that is given before the work starts"
            inputs := inputs.push (← `(($(← ref k), $ask)))
        | `(wfBind| more inputs $ns,*) => more := more ++ ns.getElems.map (toString ·.getId)
        | `(wfBind| reject asks again) =>
            for s in D.steps do
              if s.act.results.any fun r => ["reject", "abort"].contains r.1.toLower then
                throwErrorAt b "the step '{s.name}' declares 'reject' or 'abort' as a result of its own"
            other := other.push (mkIdent `openOnReject, ← `(true))
        | `(wfBind| title $s:str) => other := other.push (mkIdent `title, s)
        | `(wfBind| version $s:str) => other := other.push (mkIdent `version, s)
        | `(wfBind| about $s:str) => other := other.push (mkIdent `about, s)
        | `(wfBind| $i:ident is $p) =>
            if seen.contains i.getId then throwErrorAt i "'{i.getId}' has a performer already"
            seen := seen.push i.getId
            let p₀ := p; let p ← performer p
            let r := toString i.getId
            let named := D.steps.zipIdx.filter fun ((s : Step ..), _) => last s.name == r
            let mine : List (Step ..) := if named.isEmpty then
              D.steps.filter fun s => s.act.role.any (D.roles[·] == r) else named.map (·.1)
            if let `(wfPerformer| program $_ $_:wfJson $[timeout $_]?) := p₀ then
              if let some s := mine.find? (·.act.results.length > 1) then
                throwErrorAt i "the step '{s.name}' has more than one result, so the program has to say which one it is: `json` is for steps with one result"
            if !named.isEmpty then
              if D.roles.contains r || lists.contains r then throwErrorAt i "'{r}' is a step and also a role or a list"
              for (_, k) in named do own := own.push (← `(($(← ref k), $p)))
            else if let some k := D.roles.findIdx? (· == r) then
              rs := rs.push (← `((⟨$(quote k), by decide +kernel⟩, $p)))
            else if lists.contains r then items := items.push (← `(($(quote r), $p)))
            else throwErrorAt i "no role, list or step named '{r}'; declared: {D.roles ++ lists ++ (D.steps.map (last ·.name)).eraseDups}"
        | `(wfBind| $i:ident in $f:str) =>
            let path := TSyntax.getString f
            let mut any := false
            for (d, k) in D.docs.zipIdx do
              let parts := d.splitOn ": "
              if parts.getLast? == some (toString i.getId) then
                any := true
                -- a document of a list item gets the number of the item in its file name
                let nums := parts.dropLast.map fun p => (p.splitOn " ").getLast?.getD ""
                files := files.push (← `((⟨$(quote k), by decide +kernel⟩, $(quote (numbered path nums)))))
            unless any do throwErrorAt i "no document named '{i.getId}'; declared: {D.docs}"
        | _ => throwUnsupportedSyntax
      let base ← `((Binding.of $n [$rs,*] [$items,*] [$own,*] [$files,*] [$inputs,*] $(quote more.toList) : Binding))
      let whole ← other.foldlM (fun (b : Term) (x, v) => `(({$b with $x:ident := $v} : Binding))) base
      elabCommand (← `(command| def $(mkIdentFrom n (n.getId ++ `spec_kit)) : Binding := $whole))
  | _ => throwUnsupportedSyntax
end WorkflowTool
