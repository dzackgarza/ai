/-!
How `sh` divides a line into arguments, for the lines that the program writes. The proofs about a command use it, so that
"one argument" means what the shell reads and not what the program that wrote it meant.
-/

namespace OpenMath.Shell

/-- The part of a line that `sh` reads now: outside quotes, between single quotes or between double quotes. -/
inductive Mode where
  | bare
  | single
  | double

/-- The characters that mean themselves in every place of an argument. -/
def ordinary (c : Char) : Bool := c.isAlphanum || "_@%+=:,./-".contains c

/-- The arguments that `sh` makes from the rest of a line: `word` holds the characters of the argument under way and
`begun` says that there is one. It covers the characters whose reading POSIX fixes for every shell and gives no result for a
line with any other sign outside single quotes, such as `$`, `*`, `;`, `~` or a newline, or with a quote that is not closed. -/
def split : Mode → List Char → Bool → List Char → Option (List (List Char))
  | .bare, word, begun, [] => some (if begun then [word] else [])
  | .bare, word, begun, c :: rest =>
    if c = ' ' then (split .bare [] false rest).map fun more => if begun then word :: more else more
    else if c = '\'' then split .single word true rest
    else if c = '"' then split .double word true rest
    else if ordinary c then split .bare (word ++ [c]) true rest
    else none
  | .single, _, _, [] => none
  | .single, word, _, c :: rest => if c = '\'' then split .bare word true rest else split .single (word ++ [c]) true rest
  | .double, _, _, [] => none
  | .double, word, _, c :: rest =>
    if c = '"' then split .bare word true rest
    else if c ∈ ['$', '`', '\\', '!'] then none
    else split .double (word ++ [c]) true rest

/-- The arguments that `sh` makes from a line, where `split` covers it. -/
def words (line : String) : Option (List String) := (split .bare [] false line.toList).map (·.map String.ofList)

/-- Wherever `written` stands outside quotes, `sh` reads the characters of `value` and nothing else. -/
def reads (written value : String) : Prop :=
  ∀ (word : List Char) (begun : Bool) (rest : List Char),
    split .bare word begun (written.toList ++ rest) = split .bare (word ++ value.toList) true rest

end OpenMath.Shell
