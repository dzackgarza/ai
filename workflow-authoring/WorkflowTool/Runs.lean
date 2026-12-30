import WorkflowTool.SpecKit
import Lean.Data.Json
open Lean (Json)
/-
The runs that an exported file is compared with. Large maxima are lowered for the comparison, in the workflow here and
in the exported file by the program that replays it. The declared maxima are compared as numbers.
-/
namespace WorkflowTool

structure Replay (D : Decls) where
  why : String
  events : List D.Answer
  last : String

/-- Every situation that a run can be in, how it is first reached, and what can happen in it. Who stands behind a role
changes nothing here, so one seating is enough. -/
structure Situations (D : Decls) where
  parent : Array (Nat × Option D.Answer)
  next : Array (List (D.Answer × Nat))

def Workflow.situations (w : Workflow) : Situations w.decls := Id.run do
  let same (s : State w.decls) := {s with got := none}
  let some start := w.start.head? | return ⟨#[], #[]⟩
  let mut states := #[same start]
  let mut index : Std.HashMap (State w.decls) Nat := {(same start, 0)}
  let mut parent : Array (Nat × Option w.decls.Answer) := #[(0, none)]
  let mut next := #[]
  let mut i := 0
  while h : i < states.size do
    let mut out := []
    for (_, t) in step [] states[i] do
      let some a := t.got | continue
      let t := same t
      match index[t]? with
      | some j => out := out ++ [(a, j)]
      | none =>
        out := out ++ [(a, states.size)]
        index := index.insert t states.size
        states := states.push t; parent := parent.push (i, some a)
    next := next.push out
    i := i + 1
  return ⟨parent, next⟩

/-- Runs that together take every step from every situation in which it can be taken. The memory of an exported file is
the same in the same situation, so an exported condition over the same results that sends a run the wrong way, from any
situation, shows in one of them. -/
def Situations.cover {D : Decls} (s : Situations D) : List (List D.Answer) := Id.run do
  let mut seen : Std.HashSet (Nat × D.Answer) := {}
  let mut out := []
  for i in List.range s.next.size do
    for (a, _) in s.next[i]! do
      if seen.contains (i, a) then continue
      let mut path := []
      let mut at_ := i
      while at_ ≠ 0 do
        let (p, a) := s.parent[at_]!
        seen := match a with | some a => seen.insert (p, a) | none => seen
        path := a.toList ++ path; at_ := p
      let mut now := i
      let mut choice := some a
      while choice.isSome do
        let some a := choice | break
        seen := seen.insert (now, a); path := path ++ [a]
        let here := now
        now := ((s.next[here]!.find? (·.1 == a)).map (·.2)).getD 0
        let steps := s.next[now]!
        let there := now
        choice := ((steps.find? fun (b, _) => !seen.contains (there, b)) <|> steps.head?).map (·.1)
      out := out ++ [path]
  return out

/-- Results that no run contains. -/
def Workflow.never (w : Workflow) : List w.decls.Answer :=
  let seen := w.situations.next.toList.flatMap (·.map (·.1))
  (w.steps.flatMap fun s => (List.finRange (w.decls.count s)).map fun r => (⟨s, r⟩ : w.decls.Answer)).filter
    fun a => !seen.contains a

def ending {D : Decls} (l : List D.Answer) : String := match l.getLast?.map fun a => (D.act a.1).kind with
  | some .finish => "finished" | some .giveUp => "gave up" | _ => "neither"

def Workflow.chosen (w : Workflow) (verdicts : List (Entry × Verdict w)) : List (Replay w.decls) :=
  let breaks := verdicts.filterMap fun (e, v) => match v with
    | .broken run => let l := answers run; some ⟨s!"breaks {e.law}", l, ending l⟩
    | _ => none
  breaks ++ ((w.situations.cover.filter fun l => !breaks.any (·.events == l)).map fun l => ⟨"covers", l, ending l⟩)

def Prog.maxima {D : Decls} : Prog D → List (D.StepRef × Nat)
  | .skip | .act _ => []
  | .seq p q | .ite _ p q => p.maxima ++ q.maxima
  | .loop n b _ l => b.maxima ++ [(l, n + 1)]

/-- Loops are replayed with at most this many rounds. -/
def replayedRounds : Nat := 3
def runsJson (b : Binding) (verdicts : List (Entry × Verdict b.workflow)) : Json :=
  let w := b.workflow
  let small := w.lowered replayedRounds
  let smaller := verdicts.map fun (e, _) => (e, e.verdict small)
  let maxima (w' : Workflow) := Json.mkObj (w'.prog.maxima.map fun (l, n) => (s!"{b.ids.getD l.val ""}__loop", Json.num n))
  let run (r : Replay small.decls) := Json.mkObj [
    ("why", r.why),
    ("events", Json.arr (r.events.map fun a => Json.arr #[b.ids.getD a.1.val "", small.resultWord a]).toArray),
    ("end", r.last)]
  let lost := (verdicts.zip smaller).filterMap fun ((e, v), _, v') => match v, v' with
    | .broken _, .broken _ => none
    | .broken _, _ => some (Json.str s!"the run that breaks {e.law}: it needs more than {replayedRounds} rounds of a loop")
    | _, _ => none
  let asked := w.steps.filter fun s => match (w.decls.act s).kind with
    | .finish | .giveUp | .limit => false | _ => (b.input s).isNone
  -- a step that says nothing by ending has its one result, and the inputs that a run cannot start without
  let silent := w.steps.filterMap fun s => if SpecKit.silent b s then (w.resultWords s).head?.map fun r => (b.id s, Json.str r) else none
  Json.mkObj [("workflow", w.name), ("asked", Json.arr (asked.map (Json.str ∘ b.id)).toArray), ("silent", Json.mkObj silent),
    ("inputs", Json.arr (b.inputs.map fun (d, _) => Json.str (w.decls.docs.get d)).toArray), ("maxima", maxima w), ("replayed_maxima", maxima small),
    ("not_replayed", Json.arr lost.toArray), ("runs", Json.arr ((small.chosen smaller).map run).toArray)]
end WorkflowTool
