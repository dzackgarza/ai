import Std.Internal.Parsec

namespace OpenMath

inductive Guard where
  | eq (key value : String)
  | neg (g : Guard)
  | both (g h : Guard)
  | either (g h : Guard)
  deriving Inhabited, Repr, DecidableEq

namespace Guard

def eval (g : Guard) (env : String → String) : Bool :=
  match g with
  | .eq key value => env key == value
  | .neg a => !(a.eval env)
  | .both a b => a.eval env && b.eval env
  | .either a b => a.eval env || b.eval env

def atoms : Guard → List (String × String)
  | .eq key value => [(key, value)]
  | .neg a => a.atoms
  | .both a b | .either a b => a.atoms ++ b.atoms

def keys (g : Guard) : List String := (g.atoms.map Prod.fst).eraseDups

def tla (g : Guard) (envName : String) : String :=
  match g with
  | .eq key value => s!"({envName}[{repr key}] = {repr value})"
  | .neg a => s!"~({a.tla envName})"
  | .both a b => s!"({a.tla envName} /\\ {b.tla envName})"
  | .either a b => s!"({a.tla envName} \\/ {b.tla envName})"

def remaining (n : Nat) : String := if n = 0 then "0" else "1"

theorem remaining_positive (n : Nat) : (remaining n == "1") = decide (0 < n) := by
  cases n <;> rfl

theorem eval_congr (g : Guard) (u v : String → String)
    (agree : ∀ p ∈ g.atoms, (u p.1 == p.2) = (v p.1 == p.2)) :
    g.eval u = g.eval v := by
  induction g with
  | eq k x => exact agree (k, x) (by simp [atoms])
  | neg _ ih => exact congrArg Bool.not (ih agree)
  | both a b ia ib | either a b ia ib =>
    simp only [atoms, List.mem_append] at agree
    simp only [eval, ia (fun p hp => agree p (.inl hp)), ib (fun p hp => agree p (.inr hp))]

def project (tests : List (String × String)) (env : String → String) (key : String) : String :=
  if (key, env key) ∈ tests then env key else ""

theorem eval_project (g : Guard) (tests : List (String × String)) (env : String → String)
    (covered : ∀ p ∈ g.atoms, p ∈ tests ∧ p.2 ≠ "") :
    g.eval (project tests env) = g.eval env := by
  apply eval_congr
  rintro ⟨key, value⟩ hp
  obtain ⟨mem, ne⟩ := covered _ hp
  change value ≠ "" at ne
  simp only [project]
  split
  · rfl
  · next h =>
    have hne : env key ≠ value := fun he => h (he.symm ▸ mem)
    change ("" == value) = (env key == value)
    rw [show ("" == value) = false by simpa using Ne.symm ne,
        show (env key == value) = false by simpa using hne]

end Guard

open Std.Internal.Parsec Std.Internal.Parsec.String

private def token (s : String) : Parser Unit := skipString s *> ws

private def word : Parser String :=
  many1Chars (satisfy (fun c => c.isAlphanum || c == '-' || c == '_'))

private def atom : Parser Guard := do
  let head ← word
  unless head == "steps" || head == "inputs" do fail "expected a step output or input"
  let tail ← many1 (skipChar '.' *> word)
  let key := String.intercalate "." (head :: tail.toList)
  ws
  if (← optional (token ">")).isSome then
    unless key == "steps.count-attempt.output.data.remaining" do fail "unknown numeric variable"
    token "0"
    return .eq key "1"
  let eq ← (token "==" *> pure true) <|> (token "!=" *> pure false)
  let value ← (skipChar '\'' *> word <* token "'") <|> (pstring "true" <* ws) <|> (pstring "false" <* ws)
  let a := Guard.eq key value
  return if eq then a else .neg a

private def chain (op : Guard → Guard → Guard) (sep : String) (term : Parser Guard) : Parser Guard := do
  let first ← term
  let rest ← many (token sep *> term)
  return rest.foldl op first

private def expression : Nat → Parser Guard
  | 0 => fail "guard nesting limit"
  | n+1 =>
    let inner := expression n
    let term := (token "(" *> inner <* token ")") <|> atom
    let signed := do
      let signs ← many (token "not")
      let x ← term
      return signs.foldl (fun a _ => Guard.neg a) x
    chain .either "or" (chain .both "and" signed)

def parseGuard (raw : String) : Except String Guard :=
  (ws *> token "{{" *> expression (raw.length + 1) <* token "}}" <* eof).run raw

end OpenMath
