import ExtensionChecks

open Lean
namespace OpenMath.Extension

def Program.children (p : Program) : List String :=
  (p.nodes.filterMap fun n => match n with
    | .call _ target _ => some target
    | _ => none).eraseDups.mergeSort

def callDepth (catalog : List Program) : Nat → List String → Program → Except String Nat
  | 0, _, p => .error s!"Workflow calls exceed the native limit of 16 at {p.id}"
  | fuel+1, ancestors, p => do
    if ancestors.contains p.id then throw s!"Recursive workflow call to {p.id}"
    let mut depth := 1
    for target in p.children do
      let some child := catalog.find? (·.id == target) | throw s!"Unknown workflow {target}"
      depth := max depth (1 + (← callDepth catalog fuel (p.id :: ancestors) child))
    return depth

def checkedDepth (catalog : List Program) : Except String Nat :=
  match checkPrograms catalog with
  | .error e => .error e
  | .ok _ =>
    match catalog.mapM (callDepth catalog 16 []) with
    | .error e => .error e
    | .ok depths =>
      let deepest := depths.foldl max 0
      if deepest ≤ 16 then .ok deepest else .error "The native workflow call limit is 16"

theorem depth_bounded {catalog : List Program} {depth : Nat}
    (ok : checkedDepth catalog = .ok depth) : depth ≤ 16 := by
  unfold checkedDepth at ok
  split at ok
  · contradiction
  split at ok
  · contradiction
  dsimp only at ok
  split at ok
  · cases ok
    assumption
  · contradiction

abbrev Diagram := StateT (Array String) (Except String)

def emit (line : String) : Diagram Unit := modify (·.push ("  " ++ line))

def quote (value : String) : String := (toJson value).compress

def arrow (fromId toId : String) (label := "") : Diagram Unit :=
  emit s!"{quote fromId} -> {quote toId} [label={quote label}];"

def shape (n : Node) : String :=
  match n with
  | .branch .. | .switch .. | .loop .. | .whileLoop .. => "diamond"
  | _ => "box"

def caption (n : Node) : String :=
  let kind := match n with
    | .shell .. => "shell"
    | .command .. => "command"
    | .call _ child _ => "workflow\n" ++ child
    | .branch .. => "if"
    | .switch .. => "switch"
    | .loop _ _ count _ => s!"do-while\nmax {count}"
    | .whileLoop _ _ count _ => s!"while\nmax {count}"
    | .fanOut .. => "fan-out"
    | .fanIn .. => "fan-in"
  n.id ++ "\n" ++ kind

def sequence : Nat → List Node → String → String → Diagram String
  | 0, _, _, _ => throw "The diagram is deeper than the workflow"
  | fuel+1, nodes, next, path => do
    let mut entry := next
    for n in nodes.reverse do
      let id := path ++ "/" ++ n.id
      emit s!"{quote id} [label={quote (caption n)},shape={shape n}];"
      match n with
      | .branch _ condition yes no =>
        let left ← sequence fuel yes entry (id ++ "/then")
        let right ← sequence fuel no entry (id ++ "/else")
        arrow id left condition
        arrow id right "otherwise"
      | .switch _ _ cases fallback =>
        for (label,arm) in cases do
          arrow id (← sequence fuel arm entry (id ++ "/" ++ label)) label
        arrow id (← sequence fuel fallback entry (id ++ "/default")) "default"
      | .loop _ condition _ body | .whileLoop _ condition _ body =>
        let start ← sequence fuel body id (id ++ "/body")
        arrow id start condition
        arrow id entry "false or native limit"
        if let .loop .. := n then
          entry := start
          continue
      | .fanOut _ _ count child =>
        arrow id (← sequence fuel [child] entry (id ++ "/item")) s!"each item; concurrency {count}"
        arrow id entry "empty collection"
      | _ => arrow id entry
      entry := id
    return entry

def Program.diagram (p : Program) : Except String String := do
  let finish := p.id ++ "/end"
  let draw : Diagram Unit := do
    emit "rankdir=TB;"
    emit "node [shape=box];"
    emit s!"label={quote p.id};"
    emit s!"{quote finish} [label=\"Native return\",shape=doublecircle];"
    let first ← sequence (p.nodes.length + 1) p.steps finish p.id
    emit "start [shape=circle,label=\"Start\"];"
    arrow "start" first
  let (_,lines) ← draw.run #["digraph workflow {"]
  return "\n".intercalate (lines.toList ++ ["}",""])

def diagrams (catalog : List Program) (folder : Option System.FilePath) : IO Unit := do
  let depth ← IO.ofExcept (checkedDepth catalog)
  if let some path := folder then
    IO.FS.createDirAll path
    let mut calls := #["digraph calls {","  rankdir=TB;"]
    for p in catalog.mergeSort (fun a b => a.id ≤ b.id) do
      IO.FS.writeFile (path / (p.id ++ ".dot")) (← IO.ofExcept p.diagram)
      calls := calls.push s!"  {quote p.id};"
      for name in p.children do calls := calls.push s!"  {quote p.id} -> {quote name};"
    IO.FS.writeFile (path / "workflow-calls.dot") ("\n".intercalate (calls.toList ++ ["}",""]))
  IO.println (Json.mkObj [("native_definitions_valid",toJson catalog.length),
    ("maximum_workflow_call_depth",toJson depth),("cross_workflow_exports_valid",.bool true)]).compress

end OpenMath.Extension
