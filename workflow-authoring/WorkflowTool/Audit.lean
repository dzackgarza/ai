import WorkflowTool.Library
open Lasso
/- The report: each entry of the library, asked of one workflow. -/
namespace WorkflowTool

/-- The events of a reported run, read back from its states. -/
def answers {D : Decls} (run : List (State D × Nat)) : List D.Answer := run.tail.filterMap (·.1.got)

/-- A run of the workflow that satisfies `φ`, if there is one. -/
def someRun (w : Workflow) (φ : F w.decls) : Option (List (State w.decls × Nat)) :=
  match ask w (.not φ) with
  | .nonEmpty run _ => some run
  | .empty _ => none

def Workflow.roleRefs (w : Workflow) : List w.decls.Role := List.finRange w.decls.roles.length
/-- Every pair of roles once. -/
def Workflow.pairs (w : Workflow) : List (w.decls.Role × w.decls.Role) :=
  w.roleRefs.flatMap fun a => (w.roleRefs.filter (· < a)).map (a, ·)
/-- The same workflow with every role a party of its own, except that the roles of `but` may be the same party. -/
def Workflow.allApart (w : Workflow) (but : Option (w.decls.Role × w.decls.Role) := none) : Workflow :=
  {w with
    apart := w.pairs.filter fun p => some p != but
    distinct := by
      intro p h; simp only [Workflow.pairs, List.mem_flatMap, List.mem_map, List.mem_filter] at h
      obtain ⟨⟨a, _, b, ⟨_, hb⟩, rfl⟩, _⟩ := h
      intro e; simp at e; subst e; simp at hb}

inductive Verdict (w : Workflow)
  | satisfied
  | broken (run : List (State w.decls × Nat))
  | doesNotApply
  /-- The time for the question was over. This says nothing about the workflow. -/
  | notFinished

/-- The answers "there is another item", in the order of the text. -/
def Workflow.moreItems (w : Workflow) : List w.decls.Answer := w.steps.flatMap fun s => match w.decls.act s with
  | .another _ => (List.finRange (w.decls.count s)).filterMap fun r => if r.val == 0 then some ⟨s, r⟩ else none
  | _ => []
/-- A run that breaks `φ` and has at most two items in its lists, if there is one. A run that satisfies "`φ`, or there
is another item" says nothing about `φ`, but one that breaks it breaks `φ` without that item. -/
def shortest (w : Workflow) (φ : F w.decls) : Option (List (State w.decls × Nat)) :=
  let more := w.moreItems
  ([0, 1, 2].filter (· < more.length)).findSome? fun n => match ask w (.or φ (.eventually (anyOf ((more.drop n).map
      fun a => ev {kind := .answer, answer := some a})))) with
    | .nonEmpty run _ => some run
    | .empty _ => none

/-- Asks with all roles apart, then with each pair in turn as the same party, so that a report names equal parties only
where they matter. -/
def breaking (w : Workflow) (φ : F w.decls) : Option (List (State w.decls × Nat)) :=
  match ask w φ with
  | .empty _ => none
  | .nonEmpty run _ =>
    let pairs := w.pairs.filter fun (a, b) => !w.apart.contains (a, b) && !w.apart.contains (b, a)
    let try_ (but : Option (w.decls.Role × w.decls.Role)) (_ : Unit) : Option (List (State w.decls × Nat)) :=
      match ask (w.allApart but) φ with
      | .nonEmpty run _ => some ((shortest (w.allApart but) φ).getD run)
      | .empty _ => none
    some (((try_ none :: pairs.map fun p => try_ (some p)).findSome? (· ())).getD ((shortest w φ).getD run))

def Entry.verdict (e : Entry) (w : Workflow) : Verdict w :=
  if (e.applies w).all fun φ => (someRun w φ).isNone then .doesNotApply else match (e.says w).findSome? (breaking w) with
    | none => .satisfied
    | some run => .broken run

/-- Shows a block that repeats as `(block) x n`, so that a loop with a large maximum stays readable. -/
partial def folded (l : List String) : List String :=
  let rec reps (block rest : List String) (n : Nat) : Nat × List String :=
    if rest.take block.length == block then reps block (rest.drop block.length) (n+1) else (n, rest)
  match l with
  | [] => []
  | x :: xs =>
    let found := (List.range 12).findSome? fun k =>
      let block := l.take (k+1)
      if block.length ≤ k then none else
        let (n, rest) := reps block (l.drop (k+1)) 1
        if n ≥ 3 then some (block, n, rest) else none
    match found with
    | some (block, n, rest) => s!"({"; ".intercalate block}) x {n}" :: folded rest
    | none => x :: folded xs

/-- One event for a reader: the author's line, the step and its result if it could have had another. -/
def shown (w : Workflow) (a : w.decls.Answer) : String :=
  let s := w.decls.steps.get a.1
  s!"{s.line} {s.name}" ++ if w.decls.count a.1 > 1 then s!" = {(w.decls.result a).1}" else ""

def sameParty (w : Workflow) (run : List (State w.decls × Nat)) : String := match run with
  | [] => ""
  | (s, _) :: _ =>
    let groups := (List.range w.decls.roles.length).filterMap fun p =>
      let rs := w.roleRefs.filter fun r => s.who[r.val]? == some p
      if rs.length > 1 then some (" = ".intercalate (rs.map w.decls.roles.get)) else none
    if groups.isEmpty then "" else s!" (if these are the same party: {", ".intercalate groups})"

def Entry.line (e : Entry) (w : Workflow) : Verdict w → String
  | .satisfied => s!"  satisfied       {e.law} {e.name}"
  | .doesNotApply => s!"  does not apply  {e.law} {e.name}"
  | .notFinished => s!"  not finished    {e.law} {e.name}"
  | .broken run => s!"  NOT satisfied   {e.law} {e.name}{sameParty w run}\n      {"; ".intercalate (folded ((answers run).map (shown w)))}"

def assumptions : String :=
"Each verdict covers every run of the workflow, on two assumptions:
  1. A step that starts returns one of its declared results. A step that crashes ends the run there.
  2. A role is one party for the whole run.
In a run, the number before a step is its line in the file."
end WorkflowTool
