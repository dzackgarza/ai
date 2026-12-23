import Control

namespace OpenMath

abbrev Join := String × String × String

def Depends (links : List Join) (child parent : String) : Prop :=
  ∃ site, (parent, site, child) ∈ links

def ranked (links : List Join) (level : String → Nat) : Bool :=
  links.all fun (parent, _, child) => level child < level parent

theorem waits_wellFounded {links : List Join} {level : String → Nat}
    (ok : ranked links level) : WellFounded (Depends links) := by
  apply Subrelation.wf _ (measure level).wf
  rintro child parent ⟨site, edge⟩
  change level child < level parent
  exact of_decide_eq_true (List.all_eq_true.mp ok (parent, site, child) edge)

def CanAdvance {ι : Type} (states : ι → State) (waits : ι → ι → Prop) (i : ι) :=
  (∀ j, ¬ waits i j) ∧ ∃ next, Step (states i) next ∧ next ≠ states i

theorem tree_progress {ι : Type} {links : List Join}
    (wf : WellFounded (Depends links))
    (workflow : ι → String) (states : ι → State) (waits : ι → ι → Prop)
    (bound : ∀ i j, waits i j → Depends links (workflow j) (workflow i) ∧ (states j).stack ≠ [])
    (openRun : ∃ i, (states i).stack ≠ []) : ∃ i, CanAdvance states waits i := by
  have order : WellFounded (fun j i => Depends links (workflow j) (workflow i)) :=
    InvImage.wf workflow wf
  obtain ⟨i, hi⟩ := openRun
  induction i using order.induction with
  | h i ih =>
    by_cases child : ∃ j, waits i j
    · obtain ⟨j,hj⟩ := child
      exact ih j (bound i j hj).1 (bound i j hj).2
    exact ⟨i, fun j h => child ⟨j,h⟩, nonstuttering _ hi⟩

inductive Interleave : List State → List State → Prop where
  | here : Step s t → Interleave (s :: tail) (t :: tail)
  | later : Interleave rest rest' → Interleave (s :: rest) (s :: rest')

def totalCost (states : List State) := (states.map (fun s => weight s.stack)).sum

theorem fleet_decrease {a b : List State} (h : Interleave a b) : totalCost b < totalCost a := by
  induction h with
  | @here s t tail step => simpa [totalCost] using Nat.add_lt_add_right (decrease step) (totalCost tail)
  | later _ ih => simp [totalCost] at ih ⊢; exact ih

theorem fleet_termination : WellFounded (fun b a => Interleave a b) :=
  Subrelation.wf (fun h => fleet_decrease h) (measure totalCost).wf

end OpenMath
