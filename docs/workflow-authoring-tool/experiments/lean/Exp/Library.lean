import Exp.Model
open Lasso
/- Experiment: library entries. Each is a function of the workflow alone. -/
namespace W
def Prog.acts : Prog → List Act
  | .skip => [] | .act a => [a] | .seq p q | .ite _ p q => p.acts ++ q.acts | .loop _ b _ l => b.acts ++ [l]
def Workflow.judges (w : Workflow) : List Act := w.prog.acts.filter (·.kind == .judge)

abbrev F := Formula Pat
def ev (p : Pat) : F := .atom p
/-- No `p` before the first `q`. -/
def notBefore (q p : F) : F := .or (.always (.not p)) (.until (.not p) q)
def any (l : List F) : F := l.foldr .or .ff
def wrote (d : Nat) : F := ev {kind := .write, doc := some d}
def delivered (d : Nat) : F := ev {kind := .deliver, doc := some d}
def Act.said (a : Act) (m : Meaning) : F := ev {kind := .judge, step := some a.id, means := some m}
def ended : F := .or (ev {kind := .finish}) (ev {kind := .giveUp})
/-- `f` holds from the position after each `p`. -/
def onceAfter (p f : F) : F := .always (.implies p (.next f))

/-- `applies` holds of the runs that the property says something about. If no run does, the report says "does not apply".
`says` is a list: the property is the conjunction, and each member is asked by itself, because one automaton for all of them
grows exponentially with their number. -/
structure Entry where
  law : String
  name : String
  applies : Workflow → F
  says : Workflow → List F

def L1 : Entry := ⟨"L1", "nobody judges a document that they wrote",
  fun w => .eventually (any (w.judges.map fun j => .or (j.said .accepts) (j.said .rejects))),
  fun w => (List.range w.docs).flatMap fun d => (List.range w.roles).map fun r =>
    onceAfter (ev {kind := .write, person := some r, doc := some d})
      (.always (.not (ev {kind := .judge, person := some r, doc := some d})))⟩
def L2 : Entry := ⟨"L2", "nobody writes a document that they judged",
  L1.applies,
  fun w => (List.range w.docs).flatMap fun d => (List.range w.roles).map fun r =>
    onceAfter (ev {kind := .judge, person := some r, doc := some d})
      (.always (.not (ev {kind := .write, person := some r, doc := some d})))⟩
def L9 : Entry := ⟨"L9", "after a standard changes, nothing written before is judged against it",
  fun w => .eventually (any (w.judges.filterMap fun j => j.standard.map wrote)),
  fun w => w.judges.map fun j => match j.standard, j.doc with
    | some g, some d => onceAfter (wrote d) (onceAfter (wrote g)
        (notBefore (wrote d) (.or (j.said .accepts) (j.said .rejects))))
    | _, _ => .tt⟩
def L10 : Entry := ⟨"L10", "nothing is delivered before somebody accepted it as it stands",
  fun w => .eventually (any ((List.range w.docs).map delivered)),
  fun w => (List.range w.docs).flatMap fun d =>
    let yes := any ((w.judges.filter (·.doc == some d)).map (·.said .accepts))
    [notBefore yes (delivered d), onceAfter (wrote d) (notBefore yes (delivered d))]⟩
def L11 : Entry := ⟨"L11", "an acceptance is renewed by the same role after a change of the document or its standard",
  fun w => .and (L10.applies w) (.eventually (any (w.judges.map (·.said .accepts)))),
  fun w => w.judges.map fun j => match j.doc with
    | none => .tt
    | some d =>
      let again := any ((w.judges.filter fun k => k.doc == some d && k.role == j.role).map (·.said .accepts))
      let change := match j.standard with | some g => .or (wrote d) (wrote g) | none => wrote d
      onceAfter (j.said .accepts) (onceAfter change (notBefore again (delivered d)))⟩
def L12 : Entry := ⟨"L12", "after a rejection, no delivery before a change or a successful appeal",
  fun w => .and (L10.applies w) (.eventually (any (w.judges.map (·.said .rejects)))),
  fun w => w.judges.map fun j => match j.doc with
    | none => .tt
    | some d =>
      let appeal := any ((w.judges.filter (·.overrules.contains j.id)).map (·.said .accepts))
      onceAfter (j.said .rejects) (notBefore (.or (wrote d) appeal) (delivered d))⟩
def L16 : Entry := ⟨"L16", "a run that finishes has delivered every goal",
  fun w => if w.goals.isEmpty then .ff else .eventually (ev {kind := .finish}),
  fun w => w.goals.map fun d => notBefore (delivered d) (ev {kind := .finish})⟩
def L17 : Entry := ⟨"L17", "after a loop ends at its limit, no finish before an acceptance",
  fun _ => .eventually (ev {kind := .limit}),
  fun w => [onceAfter (ev {kind := .limit})
    (notBefore (any (w.judges.map (·.said .accepts))) (ev {kind := .finish}))]⟩
def ends : Entry := ⟨"", "every run ends by finishing or giving up", fun _ => .tt, fun _ => [.eventually ended]⟩
def library : List Entry := [L1, L2, L9, L10, L11, L12, L16, L17, ends]

/-- The events of a reported run: line, step and result, read back from its states. -/
def events (w : Workflow) (stem : List (State × Nat)) : List String :=
  (stem.zip stem.tail).filterMap fun ((s, _), (t, _)) => match s.stack with
    | .run (.act a) :: _ | .again _ _ _ a :: _ =>
        let (n, rs) := w.steps[a.id]?.getD ("?", #[])
        let shown := if rs.size > 1 then s!" = {rs[t.got]?.getD "?"}" else ""
        some s!"{a.line} {n}{shown}"
    | _ => none
def parties (w : Workflow) (stem : List (State × Nat)) : String := match stem with
  | [] => "" | (s, _) :: _ =>
    let g := (List.range w.roles).filterMap fun p =>
      let rs := (List.range w.roles).filter fun r => s.who[r]? == some p
      if rs.length > 1 then some (" = ".intercalate (rs.map fun r => w.roleNames[r]?.getD "?")) else none
    if g.isEmpty then "" else s!" (same party: {", ".intercalate g})"
/-- Asks first with every role a party of its own, so that a report names equal parties only where they matter. -/
def askApart (w : Workflow) (φ : F) : Option (List (State × Nat)) :=
  let pairs := (List.range w.roles).flatMap fun a => (List.range a).map (a, ·)
  match ask φ {w with apart := pairs} with
  | .nonEmpty s _ => some s
  | .empty _ => match ask φ w with | .nonEmpty s _ => some s | .empty _ => none
def reach (w : Workflow) : List String := w.prog.acts.filterMap fun a =>
  match ask (.not (.eventually (ev {kind := a.kind, step := some a.id}))) w with
  | .empty _ => some s!"{a.line} {(w.steps[a.id]?.getD ("?", #[])).1}" | .nonEmpty .. => none
def audit (name : String) (w : Workflow) : IO Unit := do
  IO.println name
  for e in library do
    let label := s!"{e.law} {e.name}"
    match ask (.not (e.applies w)) w with
    | .empty _ => IO.println s!"  does not apply  {label}"
    | .nonEmpty .. => match (e.says w).findSome? (askApart w) with
      | none => IO.println s!"  satisfied       {label}"
      | some stem =>
        IO.println s!"  NOT satisfied   {label}{parties w stem}\n      {"; ".intercalate (events w stem)}"
  match reach w with
  | [] => IO.println "  satisfied       every step is reached in some run"
  | l => IO.println s!"  NOT satisfied   every step is reached in some run: never {"; ".intercalate l}"
end W
