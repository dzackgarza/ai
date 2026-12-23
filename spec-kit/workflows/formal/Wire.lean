import Lean.Data.Json

open Lean

namespace OpenMath.Wire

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
