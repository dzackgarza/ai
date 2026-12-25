import Exp.Model
open Lasso
/- Throwaway experiment. Verdicts, breaking runs and cost for five workflows and three properties. -/
namespace W
/- library entries: formulas over parameters -/
def ev (k : Kind) (person : Option Nat := none) (art : Option Nat := none) (result : Option Nat := none) :
    Formula Pat := .atom ⟨k, person, art, result⟩
/-- `p` does not happen before `q` does -/
def before (q p : Formula Pat) : Formula Pat := .or (.always (.not p)) (.until (.not p) q)
/-- nothing is delivered after a hand-in until that version is approved -/
def verdictCovers (a : Nat) : Formula Pat :=
  .always (.implies (ev .write none a) (before (ev .judge none a (some 0)) (ev .deliver none a)))
/-- nobody judges what they wrote -/
def noSelfJudge (roles a : Nat) : Formula Pat := (List.range roles).foldr (fun r f =>
  .and (.always (.implies (ev .write (some r) a) (.always (.not (ev .judge (some r) a))))) f) .tt
/-- every run ends, delivered or given up -/
def ends : Formula Pat := .eventually (.or (ev .finish) (ev .giveUp))

/- workflows: role 0 author, role 1 reviewer; artifact 0 -/
def loopW (N : Nat) (apart : List (Nat × Nat)) (checked : Bool) : Workflow where
  roles := 2; apart; steps := 5
  prog :=
    let deliver := .seq (.act {line := 6, id := 2, kind := .deliver}) (.act {line := 7, id := 3, kind := .finish})
    .seq (.loop N (.seq (.act {line := 2, id := 0, kind := .write, role := 0})
                        (.act {line := 3, id := 1, kind := .judge, role := 1, results := 2})) (.last 1 0))
      (if checked then .ite (.last 1 0) deliver (.act {line := 8, id := 4, kind := .giveUp}) else deliver)

def lines (stem : List (State × Nat)) : List (Nat × Option Nat) :=
  (stem.zip stem.tail).filterMap fun (s, t) => match s.1.stack with
    | .run (.act a) :: _ => some (a.line, t.1.last[a.id]?.join) | _ => none
def show' (name : String) (φ : Formula Pat) (w : Workflow) : IO Unit := do
  let t ← IO.monoMsNow
  let out := match ask φ w with
    | .empty n => s!"satisfied      ({n} states)"
    | .nonEmpty stem loop => s!"not satisfied  lines {(lines (stem ++ loop)).take 12} seats {(stem.head?.map (fun (p : State × Nat) => p.1.who))}"
  IO.println s!"{name}: {out}"
  IO.println s!"    {(← IO.monoMsNow) - t} ms"
def report (name : String) (w : Workflow) : IO Unit := do
  IO.println s!"== {name}"
  show' "verdict covers what is delivered" (verdictCovers 0) w
  show' "nobody judges their own work" (noSelfJudge w.roles 0) w
  show' "every run ends" ends w
end W
def main : IO Unit := do
  W.report "good, 3" (W.loopW 3 [(0,1)] true)
  W.report "roles not kept apart, 3" (W.loopW 3 [] true)
  W.report "limit not checked, 3" (W.loopW 3 [(0,1)] false)
  W.report "good, 1000" (W.loopW 1000 [(0,1)] true)
  W.report "good, 20000" (W.loopW 20000 [(0,1)] true)
