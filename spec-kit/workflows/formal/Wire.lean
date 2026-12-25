import Lean.Data.Json

open Lean

namespace OpenMath.Wire

/-- Equality of JSON values. The library's comparison is a `partial` function, which Lean cannot
unfold, so no theorem could be proved about a decision that compares a state, kind or name. Here
scalars compare by definition. Lists and objects still go to the library, with the same result. -/
def same : Json → Json → Bool
  | .null, .null => true
  | .bool a, .bool b => a == b
  | .num a, .num b => a == b
  | .str a, .str b => a == b
  | .arr a, .arr b => Json.arr a == Json.arr b
  | .obj a, .obj b => Json.obj a == Json.obj b
  | _, _ => false

instance : BEq Json := ⟨same⟩

theorem same_text {value : Json} {expected : String} :
    (value == .str expected) = true ↔ value = .str expected := by
  cases value <;> simp [BEq.beq, same]

theorem other_text {value : Json} {expected : String} :
    (value != .str expected) = true ↔ value ≠ .str expected := by
  simp only [bne, Bool.not_eq_true', ne_eq, ← same_text, Bool.not_eq_true]

theorem same_null {value : Json} : (value == .null) = true ↔ value = .null := by
  cases value <;> simp [BEq.beq, same]

theorem same_bool {value : Json} {expected : Bool} :
    (value == .bool expected) = true ↔ value = .bool expected := by
  cases value <;> simp [BEq.beq, same]

def get (value : Json) (key : String) : Json := (value.getObjVal? key).toOption.getD .null

def text : Json → String
  | .str s => s
  | _ => ""

def truthy : Json → Bool
  | .null => false
  | .bool b => b
  | .str s => !s.isEmpty
  | .arr a => !a.isEmpty
  | .obj o => !o.isEmpty
  | .num n => n.mantissa != 0

def entries : Json → List (String × Json)
  | .obj o => o.toList
  | _ => []

def rows : Json → List Json
  | .arr a => a.toList
  | _ => []

def space (c : Char) : Bool :=
  let n := c.toNat
  (0x09 ≤ n && n ≤ 0x0D) || (0x1C ≤ n && n ≤ 0x20) || n == 0x85 || n == 0xA0 || n == 0x1680
    || (0x2000 ≤ n && n ≤ 0x200A) || n == 0x2028 || n == 0x2029 || n == 0x202F || n == 0x205F
    || n == 0x3000

def blank (s : String) : Bool := s.all space

def quoted (items : List String) : String :=
  "[" ++ ", ".intercalate (items.map fun item => s!"'{item}'") ++ "]"

partial def dumps : Json → String
  | .arr items => "[" ++ ", ".intercalate (items.toList.map dumps) ++ "]"
  | .obj fields =>
    "{" ++ ", ".intercalate (fields.toList.map fun (key, value) =>
      s!"{(Json.str key).compress}: {dumps value}") ++ "}"
  | value => value.compress

def within (part whole : String) : Bool := (whole.splitOn part).length != 1

def refusal (checks : List (Bool × String)) : Option String :=
  (checks.find? fun check => !check.1).map (·.2)

theorem accepted {checks : List (Bool × String)} (ok : refusal checks = none)
    {check : Bool × String} (member : check ∈ checks) : check.1 = true := by
  simp only [refusal, Option.map_eq_none_iff, List.find?_eq_none] at ok
  simpa using ok check member

def refuse (checks : List (Bool × String)) : Except String Unit :=
  match refusal checks with
  | some reason => .error reason
  | none => .ok ()

theorem refuse_ok {checks : List (Bool × String)} (ok : refuse checks = .ok ()) :
    refusal checks = none := by
  unfold refuse at ok
  split at ok
  · cases ok
  · assumption

end OpenMath.Wire
