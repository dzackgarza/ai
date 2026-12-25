import Lasso
open Lasso
/-- throwaway: nested review loops M outer × N inner -/
structure S where (pc m n : Nat) deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited
def lab (l : List String) : Std.HashSet String := Std.HashSet.ofList l
def step (M N : Nat) (forget : Bool) (s : S) : Array (LStep String S) :=
  let inc (k : Nat) := if forget then 0 else k+1
  match s.pc with
  | 0 => #[(lab ["wrote"], ⟨1, s.m, s.n⟩)]
  | 1 => (if forget then #[(lab ["judgedNo"], ⟨0,0,0⟩), (lab ["judgedNo"], ⟨3,0,0⟩)] else #[(lab ["judgedNo"], if s.n + 1 < N then ⟨0, s.m, inc s.n⟩ else ⟨3, s.m, 0⟩)]) ++ #[(lab ["judgedOk"], ⟨2, s.m, 0⟩)]
  | 2 => #[(lab ["accepted"], ⟨4, s.m, 0⟩)] ++ (if forget || s.m + 1 < M then #[(lab ["reopened"], ⟨0, inc s.m, 0⟩)] else #[])
  | 3 => #[(lab ["stopped"], ⟨5, 0, 0⟩)]
  | 4 => #[(lab ["delivered"], ⟨5, 0, 0⟩)]
  | _ => #[]
def P : Formula String :=
  .always (.implies (.atom "wrote") (.or (.always (.not (.atom "delivered"))) (.until (.not (.atom "delivered")) (.atom "judgedOk"))))
def main (a : List String) : IO Unit := do
  let M := a[0]!.toNat!; let N := a[1]!.toNat!; let f : Bool := decide (a.length > 2)
  let t ← IO.monoMsNow
  let r := modelCheckFairRoutedOfStep P [⟨0,0,0⟩] (fun s => (step M N f s, (∅ : Std.HashSet String))) (fun _ => true)
  IO.println (match r with | .empty n => s!"M={M} N={N} forget={f}: holds, {n} product states" | .nonEmpty a _ => s!"fails, stem {a.length}")
  IO.println s!"  {(← IO.monoMsNow) - t} ms"
