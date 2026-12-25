import Lasso
open Lasso
/-- throwaway: k review loops side by side, each of at most N attempts, joined before delivery -/
abbrev S := List (Nat × Nat)
def lab (l : List String) : Std.HashSet String := Std.HashSet.ofList l
def one (N : Nat) (i : Nat) : Nat × Nat → List (List String × (Nat × Nat))
  | (0, n) => [([s!"wrote{i}"], (1, n))]
  | (1, n) => [([s!"ok{i}"], (2, 0)), ([s!"no{i}"], if n + 1 < N then (0, n+1) else (3, 0))]
  | _ => []
def step (N : Nat) (s : S) : Array (LStep String S) :=
  let moves := (List.range s.length).flatMap fun i =>
    (one N i s[i]!).map fun (l, c) => (lab l, s.set i c)
  if moves.isEmpty then
    match s with
    | [(9, _)] => #[]
    | _ => if s.all (·.1 == 2) then #[(lab ["delivered"], [(9,0)])] else #[(lab ["stopped"], [(9,0)])]
  else moves.toArray
/-- no delivery after branch 0 wrote until branch 0 is judged ok -/
def P : Formula String :=
  .always (.implies (.atom "wrote0") (.or (.always (.not (.atom "delivered"))) (.until (.not (.atom "delivered")) (.atom "ok0"))))
def main (a : List String) : IO Unit := do
  let k := a[0]!.toNat!; let N := a[1]!.toNat!
  let t ← IO.monoMsNow
  let r := modelCheckFairRoutedOfStep P [List.replicate k (0,0)] (fun s => (step N s, (∅ : Std.HashSet String))) (fun _ => true)
  IO.println (match r with | .empty n => s!"k={k} N={N}: holds, {n} product states" | .nonEmpty a _ => s!"fails, stem {a.length}")
  IO.println s!"  {(← IO.monoMsNow) - t} ms"
