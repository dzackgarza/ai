namespace OpenMath.Ownership

/-- One open run and the work that it owns. `at` is the time of its last sign of life, in seconds. -/
structure Entry where
  identity : String
  feature : String
  tasks : List String
  run : String
  at_ : Nat
  deriving DecidableEq, Repr

/-- Two runs would do the same work: they name the same unit, or a common task of one feature. -/
def clash (a b : Entry) : Bool :=
  a.identity == b.identity || (!a.feature.isEmpty && a.feature == b.feature && a.tasks.any b.tasks.contains)

/-- What an attempt may push aside: an entry of the same run, one of a run that ended (as the predecessor that
the attempt replaces), and one whose run gave no sign of life for the stated time. -/
structure Rule where
  ended : List String
  now : Nat
  patience : Nat

def Rule.yields (rule : Rule) (mine found : Entry) : Bool :=
  found.run == mine.run || rule.ended.contains found.run || found.at_ + rule.patience < rule.now

/-- The entries that stand against the attempt. -/
def against (rule : Rule) (mine : Entry) (held : List Entry) : List Entry :=
  held.filter fun found => clash mine found && !rule.yields mine found

/-- The table after the attempt, or the entry that it runs into. -/
def take (rule : Rule) (mine : Entry) (held : List Entry) : Except Entry (List Entry) :=
  match against rule mine held with
  | found :: _ => .error found
  | [] => .ok (mine :: held.filter fun found => !(clash mine found || rule.yields mine found))

def release (run : String) (held : List Entry) : List Entry := held.filter fun found => found.run != run

/-- The remote replaces the table only when nobody changed it since it was read. -/
def publish (current read next : List Entry) : List Entry := if current = read then next else current

/-- An entry is written again well before it lapses, and not at every step. -/
def stale (rule : Rule) (mine : Entry) (held : List Entry) : Bool :=
  !held.any fun found => found == { mine with at_ := found.at_ } && rule.now < found.at_ + rule.patience / 4

end OpenMath.Ownership
