import Author

/-! The breaches of the laws in a workflow, computed from what its gates declare. `breaches.tsv` lists
those that exist. A breach that the list does not hold fails the build. -/

namespace OpenMath.Laws

structure Breach where
  law : Law
  workflow : String
  /-- Empty where the workflow as a whole breaks the law. -/
  gate : String
  /-- The result, the file or the review that breaks it. -/
  detail : String
  deriving DecidableEq, Repr

def Breach.row (b : Breach) : String :=
  "\t".intercalate [s!"L{b.law.number}", b.workflow, b.gate, b.detail]

def gates (w : Workflow) : List (String × Conduct) :=
  w.nodes.filterMap fun s => match s with
    | .gate id g => some (id, g.conduct)
    | _ => none

def breaches (w : Workflow) : List Breach :=
  Law.all.flatMap fun law =>
    (if law = .notOwnJudge && unreviewed ((gates w).map (·.2))
      then [⟨law, w.id, "", "nobody else reviews the work"⟩] else [])
    ++ (gates w).flatMap fun (id, conduct) => (conduct.breaches law).map (⟨law, w.id, id, ·⟩)

def header : String := "law\tworkflow\tgate\tdetail"

/-- The text of the list. -/
def listing (found : List Breach) : String := "\n".intercalate (header :: found.map Breach.row) ++ "\n"

/-- The rows that no earlier list holds, in workflows whose behaviour changed since. A row in a
workflow that behaves as before is a breach that existed and was declared wrongly: to correct a
declaration must not cost more than to leave it wrong. -/
def fresh (found : List Breach) (listed : List String) (changed : String → Bool) : List Breach :=
  found.filter fun b => !listed.contains b.row && changed b.workflow

/-- While no list refuses a workflow, each breach in a workflow that changed was there before. -/
theorem list_only_shrinks {found : List Breach} {listed : List String} {changed : String → Bool}
    (ok : fresh found listed changed = []) {b : Breach} (mem : b ∈ found)
    (moved : changed b.workflow = true) : b.row ∈ listed := by
  simpa [fresh, moved] using List.filter_eq_nil_iff.mp ok b mem

end OpenMath.Laws
