import Extension

namespace OpenMath.Extension

def requiredKeys (p : Program) : List String :=
  p.inputs.filterMap fun i => match i with | .required key => some key | _ => none

def typedCall (ps : List Program) (target : String) (args : Fields) : Bool :=
  let keys := args.map Prod.fst
  ps.any fun callee =>
    (callee.id == target) && decide keys.Nodup &&
    keys.all (fun k => (callee.inputs.map Input.key).contains k) &&
    (requiredKeys callee).all keys.contains

def callsValid (ps : List Program) : Bool :=
  ps.all fun owner => owner.nodes.all fun n => match n with
    | .call _ target args => typedCall ps target args
    | _ => true

theorem call_binding {ps : List Program} (ok : callsValid ps = true) {p : Program}
    (owner : p ∈ ps) {id target : String} {args : Fields} (edge : Node.call id target args ∈ p.nodes) :
    ∃ callee ∈ ps, callee.id = target ∧ (args.map Prod.fst).Nodup ∧
      (∀ k ∈ args.map Prod.fst, k ∈ callee.inputs.map Input.key) ∧
      (∀ k ∈ requiredKeys callee, k ∈ args.map Prod.fst) := by
  have h : typedCall ps target args = true :=
    List.all_eq_true.mp (List.all_eq_true.mp ok p owner) _ edge
  simpa [typedCall, List.any_eq_true, List.all_eq_true, and_assoc] using h

def launches (ns : List Node) : List String :=
  ns.filterMap fun n => match n with | .fanOut k .. => some k | _ => none

def joined (ns : List Node) : List String :=
  ns.flatMap fun n => match n with | .fanIn _ waits => waits | _ => []

def balanced (ns : List Node) : Bool :=
  let out := launches ns
  let waits := joined ns
  decide out.Nodup && decide waits.Nodup && out.all waits.contains && waits.all out.contains

theorem joins_exact {ns : List Node} (ok : balanced ns = true) :
    (launches ns).Nodup ∧ (joined ns).Nodup ∧ (∀ k, k ∈ launches ns ↔ k ∈ joined ns) := by
  simp [balanced, List.all_eq_true] at ok
  exact ⟨ok.1.1.1, ok.1.1.2, fun k => ⟨ok.1.2 k, ok.2 k⟩⟩

private structure Scope where
  visible : List Node := []
  carried : List Node := []
  pending : List String := []
  item : Bool := false

private def visibleNodes (ns : List Node) : List Node :=
  let hidden := ns.flatMap fun n => match n with
    | .fanOut _ _ _ child => child.nodes.map Node.id
    | _ => []
  ns.filter fun n => !hidden.contains n.id

private def tokenChar (c : Char) : Bool := c.isAlphanum || c == '-' || c == '_' || c == '.'

private def references (ps : List Program) (p : Program) (ctx : Scope)
    (site value : String) : Except String Unit := do
  let failAt := fun (msg : String) => s!"{p.id}/{site}: {msg}"
  let parts := value.splitOn "{{"
  for part in parts.drop 1 do
    let expr :: [_] := part.splitOn "}}" | throw (failAt "unclosed template")
    if expr.trimAscii.isEmpty then throw (failAt "empty template")
    for word in expr.splitToList (!tokenChar ·) do
      match word.splitOn "." with
      | ["inputs", k] =>
        unless (p.inputs.map Input.key).contains k do throw (failAt s!"unknown input {k}")
      | ["context", "run_id"] => pure ()
      | "item" :: _ => unless ctx.item do throw (failAt "item outside a fan-out")
      | "steps" :: k :: path =>
        let find := fun (nodes : List Node) => nodes.find? (·.id == k)
        let producer ← match find ctx.visible with
          | some source => pure source
          | none => do
            let some source := find ctx.carried | throw (failAt s!"step {k} out of scope")
            for suffix in (expr.splitOn word).drop 1 do
              let tail := suffix.dropWhile (fun c => c.isWhitespace || c == ')')
              unless tail.startsWith "| default(" || tail.trimAscii == "| to_json".toSlice do
                throw (failAt s!"loop-carried {word} requires an initial default")
            pure source
        if ctx.pending.contains k then throw (failAt s!"reading {k} before fan-in")
        match path with
        | ["status"] | ["output"] => pure ()
        | "output" :: field :: _ =>
          match producer with
          | .call _ target _ =>
            let some child := ps.find? (·.id == target) | throw (failAt s!"unknown child {target}")
            unless (child.outputs.map Prod.fst).contains field do throw (failAt s!"unknown output {word}")
          | .fanOut .. => unless field == "results" do throw (failAt s!"unknown fan-out output {word}")
          | .shell _ sh => if field == "data" && !sh.json then throw (failAt s!"non-JSON output {word}")
          | _ => pure ()
        | _ => throw (failAt s!"unsupported reference {word}")
      | ["steps"] | ["inputs"] | ["context"] => throw (failAt s!"incomplete reference {word}")
      | _ :: _ :: _ => throw (failAt s!"unknown reference {word}")
      | _ => pure ()

private def block (ps : List Program) (p : Program) :
    Nat → Scope → List Node → Except String Scope
  | 0, _, _ => throw s!"{p.id}: invalid nesting"
  | depth+1, outer, nodes => do
    unless balanced nodes do throw s!"{p.id}: fan-out and fan-in must pair once in the same block"
    let mut ctx := outer
    for n in nodes do
      let id := n.id
      let check := references ps p ctx id
      let failAt := fun (msg : String) => s!"{p.id}/{id}: {msg}"
      let fields := fun (xs : Fields) => do
        unless decide (xs.map Prod.fst).Nodup do throw (failAt "duplicate field")
        for (_, v) in xs do check v
      let recurse := block ps p depth
      match n with
      | .shell _ s =>
        check s.run
        fields s.env
        if s.run.trimAscii.isEmpty || s.timeout == some 0 then throw (failAt "invalid shell")
      | .command _ c =>
        check c.command
        check c.integration
        fields c.input
        if c.command.trimAscii.isEmpty || c.timeout == 0 then throw (failAt "invalid command")
      | .call _ target args =>
        unless typedCall ps target args do throw (failAt s!"invalid call or bindings to {target}")
        let some child := ps.find? (·.id == target) | throw (failAt s!"unknown child {target}")
        for input in child.inputs do
          if let .optional key _ choices := input then
            if let some value := args.lookup key then
              unless choices.isEmpty || value.contains "{{" || choices.contains value do
                throw (failAt s!"unknown choice for {target}/{key}")
        fields args
      | .fanOut _ items concurrency child =>
        if concurrency == 0 then throw (failAt "invalid concurrency")
        match items with
        | .expression text =>
          if text.trimAscii.isEmpty then throw (failAt "invalid fan-out expression")
          check text
        | .literal values =>
          if values.isEmpty then throw (failAt "invalid fan-out list")
          for v in values do check v
        let _ ← recurse {ctx with item := true} [child]
        ctx := {ctx with pending := id :: ctx.pending}
      | .fanIn _ waits =>
        if waits.isEmpty || !waits.all ctx.pending.contains then throw (failAt "missing earlier fan-out")
        ctx := {ctx with pending := ctx.pending.filter (!waits.contains ·)}
      | .branch _ guard yes no =>
        check guard
        let _ ← recurse ctx yes
        let _ ← recurse ctx no
      | .switch _ expr arms fallback =>
        check expr
        unless !arms.isEmpty && decide (arms.map Prod.fst).Nodup do throw (failAt "invalid switch")
        for (_, branch) in arms do
          let _ ← recurse ctx branch
        let _ ← recurse ctx fallback
      | .loop _ guard count body =>
        if body.isEmpty || count == 0 then throw (failAt "invalid loop")
        let after ← recurse {ctx with carried := visibleNodes (Node.forest body) ++ ctx.carried} body
        references ps p after id guard
      | .whileLoop _ guard count body =>
        if body.isEmpty || count == 0 then throw (failAt "invalid while loop")
        let withCarry := {ctx with carried := visibleNodes (Node.forest body) ++ ctx.carried}
        references ps p withCarry id guard
        let _ ← recurse withCarry body
      let additions := visibleNodes n.nodes
      ctx := {ctx with visible := additions ++ ctx.visible}
    return ctx

private def checkScopes (ps : List Program) : Except String Unit := do
  unless !ps.isEmpty && decide (ps.map Program.id).Nodup do throw "empty or duplicate workflow catalog"
  for p in ps do
    let ids := p.nodes.map Node.id
    unless !ids.isEmpty && decide ids.Nodup && ids.all (!·.isEmpty) && !p.id.isEmpty do
      throw s!"{p.id}: empty or duplicate node"
    unless decide (p.inputs.map Input.key).Nodup && decide (p.outputs.map Prod.fst).Nodup do
      throw s!"{p.id}: duplicate input or output"
    for i in p.inputs do
      if let .optional key initial choices := i then
        unless choices.isEmpty || choices.contains initial do throw s!"{p.id}: invalid default {key}"
    let ctx ← block ps p (ids.length+1) {} p.steps
    for (key, value) in p.outputs do references ps p ctx key value

def checkPrograms (ps : List Program) : Except String Unit :=
  match checkScopes ps with
  | .error e => .error e
  | .ok _ =>
    if callsValid ps && ps.all (fun p => balanced p.nodes) && decide (ps.map Program.id).Nodup then .ok ()
    else .error "invalid child call, duplicate workflow or unbalanced joins"

theorem checked_interfaces {ps : List Program} (ok : checkPrograms ps = .ok ()) :
    callsValid ps = true ∧ (ps.map Program.id).Nodup ∧
    ∀ p ∈ ps, (launches p.nodes).Nodup ∧ (joined p.nodes).Nodup ∧
      (∀ k, k ∈ launches p.nodes ↔ k ∈ joined p.nodes) := by
  unfold checkPrograms at ok
  split at ok
  · contradiction
  split at ok
  · rename_i h
    simp [List.all_eq_true] at h
    exact ⟨h.1.1, h.2, fun p hp => joins_exact (h.1.2 p hp)⟩
  · contradiction

theorem checked_calls {ps : List Program} (ok : checkPrograms ps = .ok ()) {p : Program}
    (owner : p ∈ ps) {id target : String} {args : Fields} (edge : Node.call id target args ∈ p.nodes) :
    ∃ callee ∈ ps, callee.id = target ∧ (args.map Prod.fst).Nodup ∧
      (∀ k ∈ args.map Prod.fst, k ∈ callee.inputs.map Input.key) ∧
      (∀ k ∈ requiredKeys callee, k ∈ args.map Prod.fst) :=
  call_binding (checked_interfaces ok).1 owner edge

end OpenMath.Extension
