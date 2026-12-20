import Guards

namespace OpenMath

inductive Code where
  | skip
  | seq (a b : Code)
  | gate (id first : String) (rest : List String)
  | halt (id : String)
  | shell (id : String) (strict : Bool)
  | branch (id : String) (g : Guard) (yes no : Code)
  | loop (id : String) (g : Guard) (more : Nat) (body : Code)
  deriving Inhabited, Repr

def Code.ids : Code → List String
  | .skip => []
  | .seq a b => a.ids ++ b.ids
  | .halt k | .gate k .. | .shell k _ => [k]
  | .branch k _ a b => k :: (a.ids ++ b.ids)
  | .loop k _ _ a => k :: a.ids

def Code.atoms : Code → List (String × String)
  | .skip | .halt .. | .gate .. | .shell .. => []
  | .seq a b => a.atoms ++ b.atoms
  | .branch _ g a b => g.atoms ++ a.atoms ++ b.atoms
  | .loop _ g _ a => g.atoms ++ a.atoms

end OpenMath
