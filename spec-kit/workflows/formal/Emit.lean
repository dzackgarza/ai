import Collect
import Joins
import Obligations
import Load
import FlowProof
import Refinement
import Completion
import Fleet
import Assurance
import SystemModel
import Discharge
import Fan
import Lower
import ExtensionGraphs
import Upstream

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
  let write := fun k v => if keys.contains k then "env' = " ++ update k (Refinement.literal atoms k v) else "UNCHANGED env"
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

private def joinedProof (graphs : List (String × Code)) (links : List Join) (namespaces : List String) : Except String String := do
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
  let imports := namespaces.map fun m => "import Definitions." ++ m
  let workflows := String.intercalate ", " (namespaces.map fun m => "Definitions." ++ m ++ ".workflow")
  return String.intercalate "\n" (imports ++ [
    "import Fleet", "import System", "import Auxiliary", "open OpenMath", "namespace NativeWorkflows",
    "set_option maxRecDepth 16384", "set_option maxHeartbeats 15000000",
    "def links : List Join := Workflow.dependencies ([" ++ workflows ++ "] ++ Auxiliary.workflows)", "def level : String → Nat"] ++ levels ++ [
    "  | _ => 0",
    "theorem acyclic : WellFounded (Depends links) :=",
    "  waits_wellFounded (level := level) (by decide)",
    "theorem progress {ι : Type} (workflow : ι → String) (states : ι → State) (waits : ι → ι → Prop)",
    "    (bound : ∀ i j, waits i j → Depends links (workflow j) (workflow i) ∧ (states j).stack ≠ [])",
    "    (unfinished : ∃ i, (states i).stack ≠ []) : ∃ i, CanAdvance states waits i :=",
    "  tree_progress acyclic workflow states waits bound unfinished",
    "theorem managed {ι : Type} {s : Fleet.Family ι} {w : Fleet.Waits ι}",
    "    (stable : ∀ i, Management.Stable (s i)) (bound : Fleet.Bound links s w)",
    "    (unfinished : ¬ Fleet.Finished s) (a e : String)",
    "    (ha : Management.supplied a) (he : Management.supplied e) : ∃ i, Fleet.Ready s w i :=",
    "  Fleet.enabled acyclic stable bound unfinished a e ha he",
    "theorem live {ι : Type} {indices : List ι} (finite : ∀ i, i ∈ indices)",
    "    {r : Nat → Fleet.Family ι} {w : Nat → Fleet.Waits ι}",
    "    (initial : ∀ i, Management.Stable (r 0 i)) (bound : ∀ n, Fleet.Bound links (r n) (w n))",
    "    (valid : ∀ n, Fleet.Interleaved (r n) (r (n+1)) (w n)) (fair : Fleet.Fair r w)",
    "    (a e : String) (ha : Management.supplied a) (he : Management.supplied e) :",
    "    ∃ n, Fleet.Finished (r n) := Fleet.live acyclic finite initial bound valid fair a e ha he",
    "theorem conditionalSessionProgress {ι : Type} {birth : ι → Nat}",
    "    {r : Nat → Fleet.Family ι} {w : Nat → Fleet.Waits ι}",
    "    (system : Fleet.OpenSystem links birth r w) (a e : String)",
    "    (ha : Management.supplied a) (he : Management.supplied e) (i : ι) :",
    "    ¬ TLA.Infinitely (fun n => (r n i).cursor.current.stack ≠ []) :=",
    "  Fleet.no_starvation acyclic system a e ha he i",
    "end NativeWorkflows", ""])


private def certificate (ns : String) (w : Workflow) (completion : String) (extra : Bool) : String :=
  String.intercalate "\n" [
    (if extra then "import Auxiliary" else "import Definitions." ++ ns), "import FlowProof", "import Obligations", "import Refinement", "import Completion", "import Discharge",
    "open OpenMath " ++ (if extra then "Auxiliary." else "OpenMath.Definitions.") ++ ns,
    "namespace NativeWorkflows." ++ ns,
    "set_option maxRecDepth 16384", "set_option maxHeartbeats 15000000",
    (if extra then "" else s!"def templates : Flow.Reads := {repr w.reads}\ntheorem inScope : Flow.checked workflow.code templates := by decide +kernel"),
    "theorem mandatory : workflow.mandates := by decide +kernel",
    "theorem tested : ∀ p ∈ workflow.code.atoms, p.2 ≠ \"\" := by",
    "  have h : workflow.code.atoms.all (fun p => decide (p.2 ≠ \"\")) := by decide +kernel",
    "  exact fun p hp => of_decide_eq_true (List.all_eq_true.mp h p hp)",
    "theorem initial (env : Env) : Refinement.Valid workflow.code.atoms.eraseDups",
    "    ⟨[.run workflow.code], env⟩ := Refinement.start_valid _ env tested",
    completion,
    "theorem certifiedClosure {s t : Ordered.State} {q : Ordered.Request} {r : Ordered.Receipt}",
    "    (step : System.applyRequest [workflow] s q = some t) (close : q.op = .close r) :",
    "    r.definition.code = workflow.code ∧ Evidence.Accepted r.subject r.evidence ∧ s.head = some q.item :=",
    "  System.single_closure step close",
    "theorem discharge {c : Discharge.Cycle} {t : Ordered.State}",
    "    (step : Discharge.step [workflow] c = some t) : Discharge.Certified workflow c t :=",
    "  Discharge.single step",
    "end NativeWorkflows." ++ ns, ""]

private def entry (w : Workflow) : Lean.Json :=
  Lean.Json.mkObj [
    ("document", w.document), ("parameters", Lean.toJson w.parameters),
    ("inputOrder", Lean.toJson (w.inputs.map Input.key)),
    ("research", Lean.toJson w.research), ("prose", Lean.toJson w.prose),
    ("guarded", Lean.toJson w.guarded),
    ("clerkReviews", Lean.toJson (w.reviews true)), ("sessionReviews", Lean.toJson (w.reviews false)),
    ("recovery", Lean.toJson w.recovery),
    ("exhaustion", Lean.toJson w.exhaustion), ("steps", Lean.toJson w.code.ids),
    ("cost", Lean.toJson w.code.cost)]

deriving instance Repr for Condition, Input, Brief, Gate, Shell, Instruction, Workflow

private def auxiliary (ext : List (String × Extension.Program)) (ws : List (String × Workflow)) : String :=
  let imports := ext.map fun (m,_) => "import Extensions." ++ m
  let programs := String.intercalate ", " (ext.map fun (m,_) => "Extensions." ++ m ++ ".program")
  let checks := ext.flatMap fun (m,_) =>
    ["theorem capacity" ++ m ++ " : ∀ cap ∈ Extensions." ++ m ++ ".program.capacities, Fan.Correct cap := by",
     "  have h : Extensions." ++ m ++ ".program.capacities.all (fun n => decide (0 < n)) := by decide +kernel",
     "  exact fun _ hm => Fan.correct (of_decide_eq_true (List.all_eq_true.mp h _ hm))"]
  let declarations := ws.map fun (m,w) =>
    "def " ++ m ++ ".workflow : Workflow :=\n  " ++ (reprStr w).replace "\n" "\n  "
  let names := String.intercalate ", " (ws.map fun (m,_) => m ++ ".workflow")
  String.intercalate "\n" (imports ++ [
    "import Lower", "import Fan", "import ExtensionChecks", "open OpenMath", "namespace Auxiliary",
    "set_option maxRecDepth 32768", "set_option maxHeartbeats 75000000",
    "def programs : List Extension.Program := [" ++ programs ++ "]",
    "theorem typed : Extension.callsValid programs = true := by decide +kernel",
    "theorem paired : (programs.all (fun p => Extension.balanced p.nodes)) = true := by decide +kernel"] ++ checks ++ declarations ++ [
    "def workflows : List Workflow := [" ++ names ++ "]", "end Auxiliary", ""])

def lowerOthers (ext : List (String × Extension.Program)) (vendor : Lean.Json) :
    Except String (List (String × Workflow)) := do
  let ps := ext.map Prod.snd
  discard <| Extension.checkedDepth ps
  let lowered ← ext.mapM fun (m,p) => do pure ("Mr" ++ m, ← p.lower)
  return ("UpstreamSpeckit", ← upstream vendor) :: lowered

def compileWorkflows (shared : List (String × Workflow)) (ext : List (String × Extension.Program))
    (others : List (String × Workflow)) (dest : String) : IO Unit := do
  let sources := shared ++ others
  let workflows := sources.map Prod.snd
  let graphs := workflows.map fun w => (w.id, w.code)
  unless (graphs.map Prod.fst).Nodup && (sources.map Prod.fst).Nodup do
    throw (IO.userError "workflow identifier collision")
  for (_,w) in shared do
    IO.ofExcept w.validate
    IO.ofExcept (checkWorkflowFlow w)
    unless w.mandates do throw (IO.userError s!"{w.id} permits a mandatory step to be skipped")
    if let some broken := w.guarantees.find? (!·.held w.code) then
      throw (IO.userError s!"{w.id} can complete a run in which this does not hold: {broken.says} {broken.counterexample w.code}")
  let native := shared.map Prod.snd
  let routes := native.flatMap fun w => w.recovery.map fun step => (w.id, step)
  let research := (native.filter (·.research)).map (·.id)
  unless routes.all Collect.gates.contains && Collect.gates.all routes.contains
      && research.all Collect.research.contains && Collect.research.all research.contains do
    throw (IO.userError "Collect.gates or Collect.research differs from the authored workflows")
  let decoded ← IO.ofExcept (OpenMath.load (Lean.toJson (native.map Workflow.document)))
  unless decide (native.map (fun w => (w.id, w.code)) = decoded) do
    throw (IO.userError "native graph differs from authored control flow")
  let links := Workflow.dependencies workflows
  let proof ← IO.ofExcept (joinedProof graphs links (shared.map Prod.fst))
  IO.FS.createDirAll dest
  IO.FS.writeFile (dest ++ "/Auxiliary.lean") (auxiliary ext others)
  IO.FS.writeFile (dest ++ "/NativeWorkflows.lean") proof
  IO.FS.writeFile (dest ++ "/OrderedSystem.tla") System.tla
  IO.FS.writeFile (dest ++ "/Assurance.md") Assurance.markdown
  IO.FS.writeFile (dest ++ "/catalog.json") (Lean.toJson (native.map entry)).compress
  IO.FS.writeFile (dest ++ "/extension.json") (Lean.toJson (ext.map fun (_,p) => p.document)).compress
  IO.println s!"{links.length} cross-workflow dependencies"
  for (ns,w) in sources do
    let c := w.code
    let completion ← IO.ofExcept (Completion.certificate w)
    let extra := others.any (fun (m,_) => m == ns)
    IO.FS.writeFile (dest ++ "/Certificate" ++ ns ++ ".lean") (certificate ns w completion extra)
    let name := "W_" ++ w.id.replace "-" "_"
    let path := dest ++ "/" ++ name
    IO.FS.writeFile (path ++ ".tla") (moduleText name c)
    IO.FS.writeFile (path ++ ".cfg") "SPECIFICATION Spec\nINVARIANTS NoDeadlock Progress\nPROPERTY Terminates\n"
    IO.FS.writeFile (path ++ "_Local.cfg") "SPECIFICATION BoundarySpec\nINVARIANT Progress\nCONSTRAINT AtEntry\n"
    IO.println s!"{w.id} {c.ids.length} steps, {c.cost} control moves at most"
