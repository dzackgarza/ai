import Exp.Library
open Lasso W
/- Experiment: cost on the real type. Usage: cost2 nested|panel|list N [M]. -/
def act (i : Nat) (k : Kind) (r d : Nat) : Prog := .act {line := i, id := i, kind := k, role := some r, doc := some d}
def rev (i r d : Nat) : Prog := .act {line := i, id := i, kind := .judge, role := some r, doc := some d, results := [.accepts, .rejects]}
def lim (i : Nat) : Act := {line := i, id := i, kind := .limit}
def fin (i d : Nat) : Prog := .seq (act i .deliver 0 d) (.act {line := i+1, id := i+1, kind := .finish})
def stop (i : Nat) : Prog := .act {line := i, id := i, kind := .giveUp}
def nested (n m : Nat) : Workflow :=
  {roles := 3, apart := [(0,1),(0,2)], docs := 1, prog :=
    .seq (.loop (n-1) (.seq (.loop (m-1) (.seq (act 1 .write 0 0) (rev 2 1 0)) (.last 2 0) (lim 3)) (rev 4 2 0)) (.last 4 0) (lim 5))
      (.ite (.last 4 0) (fin 6 0) (stop 8))}
def panel (n k : Nat) : Workflow :=
  let ids := (List.range k).map (· + 2)
  let ok := ids.foldr (fun i c => .both (.last i 0) c) (.no (.last 0 0))
  {roles := k+1, apart := (List.range k).map fun i => (0, i+1), docs := 1, prog :=
    .seq (.loop (n-1) (ids.foldl (fun p i => .seq p (rev i (i-1) 0)) (act 1 .write 0 0)) ok (lim (k+2)))
      (.ite ok (fin (k+3) 0) (stop (k+5)))}
def items (n m : Nat) : Workflow :=
  let one (i : Nat) (r : Prog) : Prog := let b := 10*i
    .seq (.act {line := b, id := b, kind := .answer, results := [.plain, .plain]}) (.ite (.last b 0)
      (.seq (.loop (m-1) (.seq (act (b+1) .write 0 i) (rev (b+2) 1 i)) (.last (b+2) 0) (lim (b+3)))
        (.seq (.ite (.last (b+2) 0) (act (b+4) .deliver 0 i) (stop (b+5))) r)) .skip)
  {roles := 2, apart := [(0,1)], docs := n, prog := (List.range n).foldr one (.act {line := 9999, id := 99999, kind := .finish})}
def main (a : List String) : IO Unit := do
  let n := (a[1]?.bind (·.toNat?)).getD 10; let m := (a[2]?.bind (·.toNat?)).getD 10
  let w := match a[0]? with | some "panel" => panel n m | some "list" => items n m | _ => nested n m
  for e in (if a[3]? == some "ends" then [ends] else [L1, L10, L11, L12, ends]) do
    let t ← IO.monoMsNow
    let fs := e.says w
    let mut states := 0; let mut bad := 0
    for f in fs do match ask f w with | .empty k => states := states + k | .nonEmpty .. => bad := bad + 1
    IO.println s!"{e.law} {fs.length} questions, {bad} not satisfied, {states} states"
    IO.println s!"   {(← IO.monoMsNow) - t} ms"
