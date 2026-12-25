import Lasso
open Lasso
/-- throwaway: a review loop, author writes (0) → reviewer judges (1) → ok: deliver (2) | reject: again, at most N; else stop (3) -/
structure S where (pc n : Nat) deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited
def lab (l : List String) : Std.HashSet String := Std.HashSet.ofList l
def step (N : Nat) (bad : Bool) (s : S) : Array (LStep String S) :=
  match s.pc with
  | 0 => #[(lab ["wrote"], ⟨1, s.n⟩)]
  | 1 => #[(lab ["judgedOk"], ⟨2, s.n⟩), (lab ["judgedNo"], if s.n + 1 < N then ⟨0, s.n+1⟩ else ⟨if bad then 2 else 3, s.n⟩)]
  | 2 => #[(lab ["delivered"], ⟨4, s.n⟩)]
  | 3 => #[(lab ["stopped"], ⟨4, s.n⟩)]
  | _ => #[]
/-- after a write, no delivery until an ok judgement: □(wrote → ¬delivered W judgedOk), W via release -/
def P : Formula String :=
  .always (.implies (.atom "wrote") (.or (.always (.not (.atom "delivered"))) (.until (.not (.atom "delivered")) (.atom "judgedOk"))))
def Q : Formula String := .eventually (.or (.atom "delivered") (.atom "stopped"))
def run (N : Nat) (bad : Bool) (φ : Formula String) := modelCheckFairRoutedOfStep φ [⟨0,0⟩] (fun s => (step N bad s, (∅ : Std.HashSet String))) (fun _ => true)
def shw : EmptinessResult (S × Nat) → String
  | .empty n => s!"holds ({n})"
  | .nonEmpty a b => s!"fails, stem {a.length} loop {b.length} last {repr (a.getLast?)}"
def main (a : List String) : IO Unit := do
  let N := a[0]!.toNat!
  for (nm, b, φ) in [("P good", false, P), ("P bad", true, P), ("Q good", false, Q)] do
    let t ← IO.monoMsNow
    let r := shw (run N b φ)
    IO.println s!"N={N} {nm}: {r}"
    IO.println s!"  {(← IO.monoMsNow) - t} ms"
