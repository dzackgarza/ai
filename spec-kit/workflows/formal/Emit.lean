import Joins
import Obligations
import Load

open OpenMath

private def quote (s : String) := (Lean.Json.str s).compress

private def setOfStrings (xs : List String) : String :=
  "{" ++ String.intercalate ", " (xs.eraseDups.map quote) ++ "}"

private def codeKey : Code → String
  | .skip => "#skip"
  | .seq a _ => "#then:" ++ codeKey a
  | .branch k .. | .gate k .. | .shell k _ | .halt k | .loop k .. => k

private def label : Frame → String
  | .run c => codeKey c
  | .test k .. => "#test:" ++ k

private def symbol (f : Frame) (feedback := false) : String :=
  let n := match f with
    | .test _ _ n _ => if feedback then "Head(stack)[2] - 1" else toString n
    | _ => "0"
  "<<" ++ quote (label f) ++ ", " ++ n ++ ">>"

private def frames (c : Code) : List Frame :=
  .run c :: match c with
    | .seq a b | .branch _ _ a b => frames a ++ frames b
    | .loop k g n a => [.test k g 0 a] ++ (if n == 0 then [] else [.test k g 1 a]) ++ frames a
    | _ => []

abbrev Atoms := List (String × String)

private def update (key value : String) : String :=
  "[env EXCEPT ![" ++ quote key ++ "] = " ++ quote value ++ "]"

private def choices (atoms : Atoms) (keys : List String) (initial : Bool) : String :=
  let allKeys := (atoms.map Prod.fst).eraseDups
  let values := keys.zipIdx.map fun (k,i) =>
    let vals := (atoms.filter (fun (p : String × String) => p.1 == k)).map Prod.snd
    ("v" ++ toString i, k, setOfStrings ("" :: vals))
  let quant := values.map fun (v,_,domain) => "\\E " ++ v ++ " \\in " ++ domain ++ " : "
  let env := if initial then "[k \\in " ++ setOfStrings ("$failed" :: allKeys) ++ " |-> \"\"]" else "env"
  let assignments := values.map fun (v,k,_) => "![" ++ quote k ++ "] = " ++ v
  let rhs := if assignments.isEmpty then env else "[" ++ env ++ " EXCEPT " ++ String.intercalate ", " assignments ++ "]"
  "(" ++ String.join quant ++ (if initial then "env" else "env'") ++ " = " ++ rhs ++ ")"

private def condition (f : Frame) :=
  let suffix := match f with
    | .test _ _ 0 _ => " /\\ Head(stack)[2] = 0"
    | .test .. => " /\\ Head(stack)[2] > 0"
    | _ => ""
  "Head(stack)[1] = " ++ quote (label f) ++ suffix

private def ruleText (atoms : Atoms) (f : Frame) (r : Rule) : String :=
  let keys := (atoms.map Prod.fst).eraseDups
  let write := fun k v => if keys.contains k then "env' = " ++ update k v else "UNCHANGED env"
  let test := fun (g : Guard) (v : Bool) => (if v then "" else "~") ++ "(" ++ g.tla "env" ++ ") /\\ "
  let action := match r.1 with
    | .silent => "UNCHANGED env"
    | .fail k => "env' = " ++ update "$failed" k
    | .choose k v => write ("steps." ++ k ++ ".output.choice") v
    | .success k => choices atoms (keys.filter (·.startsWith ("steps." ++ k ++ ".output."))) false
    | .branch k g b => test g b ++ write ("steps." ++ k ++ ".output.condition_result") (toString b)
    | .repeatIf g b => test g b ++ "UNCHANGED env"
  let feedback := match f with | .test .. => true | _ => false
  let stack := match r.1 with
    | .fail _ => "<<>>"
    | _ => "<<" ++ String.intercalate ", " (r.2.map (symbol · feedback)) ++ ">> \\o Tail(stack)"
  "(" ++ condition f ++ " /\\ " ++ action ++ " /\\ stack' = " ++ stack ++ ")"

private def boundary (atoms : Atoms) (f : Frame) : String :=
  let tests : Atoms := match f with
    | .run (.branch _ g ..) | .test _ g .. => g.atoms
    | _ => []
  "(stack = <<" ++ symbol f ++ ">> /\\ " ++ choices atoms (tests.map Prod.fst).eraseDups true ++ ")"

private def moduleText (name : String) (c : Code) : String :=
  let fs := (frames c).eraseDupsBy fun a b => condition a == condition b
  let atoms := c.atoms.eraseDups
  let inputs := ((atoms.map Prod.fst).filter (·.startsWith "inputs.")).eraseDups
  let waits := fs.filterMap fun f => match f with
    | .run (.shell k _) | .run (.gate k ..) => some k
    | _ => none
  let rules := fs.flatMap fun f => f.rules.map (ruleText atoms f)
  String.intercalate "\n" [
    "---- MODULE " ++ name ++ " ----",
    "EXTENDS Naturals, Sequences",
    "VARIABLES stack, env, held",
    "vars == <<stack, env, held>>",
    "Init == /\\ stack = <<" ++ symbol (.run c) ++ ">>",
    "        /\\ held = FALSE /\\ " ++ choices atoms inputs true,
    "Finished == stack = <<>>",
    "Advance == /\\ ~Finished /\\ held = FALSE /\\ held' = FALSE",
    "           /\\ (" ++ String.intercalate "\n               \\/ " rules ++ ")",
    "Suspend == /\\ ~Finished /\\ held = FALSE /\\ Head(stack)[1] \\in " ++ setOfStrings waits,
    "           /\\ held' = TRUE /\\ UNCHANGED <<stack,env>>",
    "Release == held /\\ held' = FALSE /\\ UNCHANGED <<stack,env>>",
    "Next == Advance \\/ Suspend \\/ Release \\/ (Finished /\\ UNCHANGED vars)",
    "Spec == Init /\\ [][Next]_vars /\\ SF_vars(Advance) /\\ WF_vars(Release)",
    "NoDeadlock == Finished \\/ ENABLED <<Next>>_vars",
    "Progress == Finished \\/ held \\/ ENABLED <<Advance>>_vars",
    "Terminates == <>Finished",
    "Boundary == held = FALSE /\\ (" ++ String.intercalate "\n    \\/ " (fs.map (boundary atoms)) ++ ")",
    "AtEntry == Len(stack) = 1",
    "BoundarySpec == Boundary /\\ [][Next]_vars",
    "====", ""]

private def joinedProof (graphs : List (String × Code)) (links : List Join) : Except String String := do
  let names := graphs.map Prod.fst
  for (owner, site, target) in links do
    let some graph := graphs.lookup owner | throw s!"missing parent {owner}"
    unless site ∈ graph.ids && target ∈ names do throw s!"invalid call {owner}/{site} -> {target}"
  let mut remaining := names
  let mut order := []
  for _ in names do
    if remaining.isEmpty then break
    let (leaves, rest) := remaining.partition fun w =>
      !(links.any fun (p,_,c) => p == w && remaining.contains c)
    if leaves.isEmpty then throw s!"cyclic workflow waits among {remaining}"
    order := order ++ leaves
    remaining := rest
  let levels := order.zipIdx.map fun (w,i) => s!"  | {repr w} => {i}"
  return String.intercalate "\n" ([
    "import Joins", "open OpenMath", "namespace NativeWorkflows",
    s!"def links : List Join := {repr links}", "def level : String → Nat"] ++ levels ++ [
    "  | _ => 0",
    "theorem acyclic : WellFounded (Depends links) :=",
    "  waits_wellFounded (level := level) (by decide)",
    "theorem progress {ι : Type} (workflow : ι → String) (states : ι → State) (waits : ι → ι → Prop)",
    "    (bound : ∀ i j, waits i j → Depends links (workflow j) (workflow i) ∧ (states j).stack ≠ [])",
    "    (unfinished : ∃ i, (states i).stack ≠ []) : ∃ i, CanAdvance states waits i :=",
    "  tree_progress acyclic workflow states waits bound unfinished",
    "end NativeWorkflows", ""])

def main (args : List String) : IO Unit := do
  let [dest, owners] := args | throw (IO.userError "expected output directory and commission owners")
  let raw ← (← IO.getStdin).readToEnd
  let docs ← IO.ofExcept (Lean.Json.parse raw)
  let workflows ← IO.ofExcept (OpenMath.load docs)
  let owners ← IO.ofExcept (Lean.Json.parse (← IO.FS.readFile owners) >>= Lean.fromJson? (α := List String))
  let calls ← IO.ofExcept (gateCalls docs)
  let links := calls ++ [("research-task", "await-plan", "research-plan"),
    ("research-task", "bind-lean-proof", "research-plan")] ++
    owners.map (fun w => ("systemic-investigation", "verify-enforcement", w))
  IO.ofExcept (checkObligations workflows)
  IO.FS.createDirAll dest
  let proof ← IO.ofExcept (joinedProof workflows links)
  IO.FS.writeFile (dest ++ "/NativeWorkflows.lean") proof
  IO.println s!"{links.length} cross-workflow dependencies"
  for (id,c) in workflows do
    let name := "W_" ++ id.replace "-" "_"
    let path := dest ++ "/" ++ name
    IO.FS.writeFile (path ++ ".tla") (moduleText name c)
    IO.FS.writeFile (path ++ ".cfg") "SPECIFICATION Spec\nINVARIANTS NoDeadlock Progress\nPROPERTY Terminates\n"
    IO.FS.writeFile (path ++ "_Local.cfg") "SPECIFICATION BoundarySpec\nINVARIANT Progress\nCONSTRAINT AtEntry\n"
    IO.println s!"{id} {c.ids.length} steps, {c.cost} control moves at most"
