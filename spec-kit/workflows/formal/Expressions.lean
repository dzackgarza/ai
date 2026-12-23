import Guards

namespace OpenMath.Expressions

inductive Value where
  | missing
  | text (s : String)
  | flag (b : Bool)
  | count (n : Nat)
  deriving DecidableEq, Repr

abbrev Fields := String → Value

def Value.truth : Value → Bool
  | .missing => false
  | .text s => !s.isEmpty
  | .flag b => b
  | .count n => n != 0

def Value.defined : Value → Bool
  | .missing => false
  | _ => true

def Value.orDefault (x y : Value) : Value :=
  if x.defined then x else y

def Value.word : Value → String
  | .text s => s
  | _ => ""

def Value.less : Value → Value → Bool
  | .count a, .count b => a < b
  | _, _ => false

inductive Reading where
  | field (key : String)
  | truth (key : String)
  | present (key : String)
  | positive (key : String)
  | less (left right : String) (zero : Bool)
  deriving Repr, DecidableEq

def Reading.key : Reading → String
  | .field x => x
  | .truth x => x ++ "#truth"
  | .present x => x ++ "#set"
  | .positive x => x ++ "#positive"
  | .less x y zero => x ++ (if zero then "#lt0#" else "#lt#") ++ y

def decode (s : String) : Option Reading :=
  match s.splitOn "#" with
  | [x] => some (.field x)
  | [x,"truth"] => some (.truth x)
  | [x,"set"] => some (.present x)
  | [x,"positive"] => some (.positive x)
  | [x,"lt",y] => some (.less x y false)
  | [x,"lt0",y] => some (.less x y true)
  | _ => none

def Reading.read (raw : Fields) : Reading → String
  | .field x => (raw x).word
  | .truth x => toString (raw x).truth
  | .present x => toString (raw x).defined
  | .positive x => toString ((Value.count 0).less (raw x))
  | .less x y zero =>
      let lhs := if zero then (raw x).orDefault (.count 0) else raw x
      toString (lhs.less (raw y))

def project (raw : Fields) (key : String) : String :=
  ((decode key).map (Reading.read raw)).getD ""

inductive Expr where
  | atom (source : Reading) (literal : String)
  | neg (p : Expr)
  | both (p q : Expr)
  | either (p q : Expr)
  deriving Repr, DecidableEq

def keys : Expr → List String
  | .atom (.field x) _ | .atom (.truth x) _ | .atom (.present x) _ | .atom (.positive x) _ => [x]
  | .atom (.less x y _) _ => [x,y]
  | .neg p => keys p
  | .both p q | .either p q => keys p ++ keys q

def valid : Expr → Bool
  | .atom r v => decide (decode r.key = some r) && !v.isEmpty
  | .neg p => valid p
  | .both p q | .either p q => valid p && valid q

def compile : Expr → Guard
  | .atom r v => .eq r.key v
  | .neg p => .neg (compile p)
  | .both p q => .both (compile p) (compile q)
  | .either p q => .either (compile p) (compile q)

def eval (raw : Fields) : Expr → Bool
  | .atom r v => r.read raw == v
  | .neg p => !(eval raw p)
  | .both p q => eval raw p && eval raw q
  | .either p q => eval raw p || eval raw q

theorem compile_correct (e : Expr) (h : valid e) (raw : Fields) :
    (compile e).eval (project raw) = eval raw e := by
  induction e with
  | atom r v =>
    have eq := of_decide_eq_true (Bool.and_eq_true_iff.mp h).1
    simp [compile, Guard.eval, eval, project, eq]
  | neg p ih => simp only [compile, Guard.eval, eval, ih h]
  | both p q ip iq | either p q ip iq =>
    simp only [valid, Bool.and_eq_true] at h
    simp only [compile, Guard.eval, eval, ip h.1, iq h.2]

inductive Fallback where
  | none
  | field (name : String)
  | word (value : String)
  | zero
  deriving Repr, DecidableEq

structure Selector where
  key : String
  fallback : Fallback := .none
  deriving Repr, DecidableEq

def Selector.value (s : Selector) (raw : Fields) : Value :=
  (raw s.key).orDefault (match s.fallback with
    | .none => .missing
    | .field name => raw name
    | .word v => .text v
    | .zero => .count 0)

def Selector.matchesWord (s : Selector) (v : String) : Expr :=
  let direct := Expr.atom (.field s.key) v
  let unset := Expr.neg (.atom (.present s.key) "true")
  match s.fallback with
  | .none | .zero => direct
  | .field y => .either direct (.both unset (.atom (.field y) v))
  | .word x => if x == v then .either direct unset else direct

theorem matches_correct (s : Selector) (v : String) (hv : v ≠ "") (raw : Fields) :
    eval raw (s.matchesWord v) = decide (s.value raw = .text v) := by
  have shown (u : Value) : (u.word == v) = true ↔ u = .text v := by
    cases u <;> simp [Value.word, Ne.symm hv]
  have t : toString true = "true" := rfl
  have f : toString false = "false" := rfl
  apply Bool.eq_iff_iff.mpr
  cases h : raw s.key <;> cases a : s.fallback <;>
    simp [Selector.matchesWord, Selector.value, Value.orDefault, Value.defined, eval,
      Reading.read, shown, t, f, h, a]
  all_goals split <;> simp_all [eval, Reading.read, Value.defined]

def Selector.member (s : Selector) (first : String) (more : List String) : Expr :=
  more.foldr (fun v p => .either (s.matchesWord v) p) (s.matchesWord first)

theorem member_correct (s : Selector) (v : String) (vs : List String)
    (hv : v ≠ "") (hvs : ∀ x ∈ vs, x ≠ "") (raw : Fields) :
    eval raw (s.member v vs) = true ↔ ∃ x ∈ v :: vs, s.value raw = .text x := by
  induction vs with
  | nil => simp [Selector.member, matches_correct s v hv]
  | cons x xs ih =>
    have hx := hvs x (by simp)
    have rest := ih (fun z h => hvs z (by simp [h]))
    change eval raw (.either (s.matchesWord x) (s.member v xs)) = true ↔ _
    simp only [eval, matches_correct s x hx, Bool.or_eq_true, decide_eq_true_eq, rest, List.mem_cons]
    grind

theorem boolean_read (raw : Fields) (x : String) :
    eval raw (.atom (.truth x) "true") = (raw x).truth := by
  simp only [eval, Reading.read]
  cases (raw x).truth <;> rfl

theorem less_read (raw : Fields) (x y : String) (zero : Bool) :
    eval raw (.atom (.less x y zero) "true") =
      (if zero then (raw x).orDefault (.count 0) else raw x).less (raw y) := by
  have f (b : Bool) : (toString b == "true") = b := by cases b <;> rfl
  simp only [eval, Reading.read, f]

def lessTest (x y : String) (zero : Bool) : Expr :=
  let set := Expr.atom (.present x) "true"
  let direct := Expr.atom (.less x y false) "true"
  if zero then
    .either (.both set direct) (.both (.neg set) (.atom (.positive y) "true"))
  else direct

theorem lessTest_correct (raw : Fields) (x y : String) (zero : Bool) :
    eval raw (lessTest x y zero) =
      (if zero then (raw x).orDefault (.count 0) else raw x).less (raw y) := by
  have f (b : Bool) : (toString b == "true") = b := by cases b <;> rfl
  cases zero <;> cases hx : raw x <;>
    simp [lessTest, eval, Reading.read, Value.defined, Value.orDefault, hx, f]

open Std.Internal.Parsec Std.Internal.Parsec.String

private def token (s : String) : Parser Unit := skipString s *> ws

private def word : Parser String :=
  many1Chars (satisfy (fun c => c.isAlphanum || c == '-' || c == '_'))

private def quoted : Parser String := skipChar '\'' *> word <* token "'"

private def key : Parser String := do
  let x ← word
  let xs ← many1 (skipChar '.' *> word)
  ws
  match x, xs.toList with
  | "inputs", [_] | "steps", _ :: "output" :: _ :: _ => return String.intercalate "." (x :: xs.toList)
  | _, _ => fail "expected an input or a step output"

private def selector : Parser Selector := do
  let name ← key
  if (← optional (token "|")).isNone then return ⟨name, .none⟩
  token "default"
  token "("
  let value ← (Fallback.word <$> quoted) <|> (token "0" *> pure Fallback.zero) <|> (Fallback.field <$> key)
  token ")"
  return ⟨name, value⟩

private def comparison : Parser Expr := do
  let lhs ← (token "(" *> selector <* token ")") <|> selector
  if (← optional (token "==")).isSome then return lhs.matchesWord (← quoted)
  if (← optional (token "!=")).isSome then return .neg (lhs.matchesWord (← quoted))
  if (← optional (token "<")).isSome then
    unless lhs.fallback == .none || lhs.fallback == .zero do fail "expected numeric default"
    return lessTest lhs.key (← key) (lhs.fallback == .zero)
  let negated := (← optional (token "not")).isSome
  if (← optional (token "in")).isSome then
    token "["
    let v ← quoted
    let vs ← many (token "," *> quoted)
    token "]"
    let test := lhs.member v vs.toList
    return if negated then .neg test else test
  if negated then fail "expected in"
  unless lhs.fallback == .none do fail "unsupported default on boolean"
  return .atom (.truth lhs.key) "true"

private def chain (op : Expr → Expr → Expr) (sep : String) (term : Parser Expr) : Parser Expr := do
  let first ← term
  let rest ← many (token sep *> term)
  return rest.foldl op first

private def expression : Nat → Parser Expr
  | 0 => fail "guard nesting limit"
  | n+1 =>
    let inner := expression n
    let term := attempt comparison <|> (token "(" *> inner <* token ")")
    let signed := do
      let signs ← many (token "not")
      let x ← term
      return signs.foldl (fun a _ => Expr.neg a) x
    chain .either "or" (chain .both "and" signed)

private def tested (e : Expr) : Except String Expr :=
  if valid e then .ok e else .error "invalid projection key"

def parse (s : String) : Except String Expr := do
  let e ← (ws *> token "{{" *> expression (s.length + 1) <* token "}}" <* eof).run s
  tested e

def switchValue (s : String) : Except String Selector :=
  (ws *> token "{{" *> selector <* token "}}" <* eof).run s

def switchCase (s label : String) : Except String Guard := do
  let lhs ← switchValue s
  let e ← tested (lhs.matchesWord label)
  return compile e

theorem parsed_correct {s : String} {e : Expr} (h : parse s = .ok e) (raw : Fields) :
    (compile e).eval (project raw) = eval raw e := by
  apply compile_correct
  unfold parse at h
  cases eq : (ws *> token "{{" *> expression (s.length + 1) <* token "}}" <* eof).run s with
  | error msg => rw [eq] at h; contradiction
  | ok out =>
    rw [eq] at h
    change tested out = .ok e at h
    unfold tested at h
    split at h <;> simp_all

theorem switch_correct {s v : String} {g : Guard} (hv : v ≠ "")
    (h : switchCase s v = .ok g) (raw : Fields) :
    ∃ lhs, switchValue s = .ok lhs ∧ g.eval (project raw) = decide (lhs.value raw = .text v) := by
  unfold switchCase at h
  cases eq : switchValue s with
  | error msg => rw [eq] at h; contradiction
  | ok lhs =>
    rw [eq] at h
    dsimp [Bind.bind, Except.bind, tested] at h
    refine ⟨lhs, rfl, ?_⟩
    by_cases ready : valid (lhs.matchesWord v)
    · simp only [ready, ↓reduceIte] at h
      change Except.ok (compile (lhs.matchesWord v)) = Except.ok g at h
      cases h
      rw [compile_correct _ ready, matches_correct _ _ hv]
    · simp [ready] at h

end OpenMath.Expressions
