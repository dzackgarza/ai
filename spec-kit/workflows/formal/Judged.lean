import Breaches

/-!
The workflow definitions that somebody other than their author has judged, read from filed reviews. A review counts for
a definition only while both the text that it read and the rows of `breaches.tsv` that it saw are the present ones.
-/

namespace OpenMath.Laws

/-- What one filed and accepted review of a definition read. -/
structure FiledReview where
  /-- Digest of the text of the definition. -/
  text : String
  /-- Digest of the rows of the workflow in `breaches.tsv`. -/
  rows : String
  /-- The number of the request in the clerk's register. -/
  number : Nat

/-- The rows of one workflow, in the form in which the reviewer gets them. -/
def rowsOf (found : List Row) (workflow : String) : String :=
  listing (found.filter fun r => r.workflow = workflow)

def judged (digest text : String → String) (found : List Row) (filed : List FiledReview) (workflow : String) :
    Option Nat :=
  (filed.find? fun j => j.text = digest (text workflow) && j.rows = digest (rowsOf found workflow)).map (·.number)

theorem judged_names_a_review {digest text : String → String} {found : List Row} {filed : List FiledReview}
    {workflow : String} {number : Nat} (h : judged digest text found filed workflow = some number) :
    ∃ j ∈ filed, j.number = number ∧ j.text = digest (text workflow) ∧ j.rows = digest (rowsOf found workflow) := by
  simp only [judged, Option.map_eq_some_iff] at h
  obtain ⟨j, hit, rfl⟩ := h
  have holds := List.find?_some hit
  simp only [Bool.and_eq_true, decide_eq_true_eq] at holds
  exact ⟨j, List.mem_of_find?_eq_some hit, rfl, holds.1, holds.2⟩

theorem changed_text_is_not_judged {digest text : String → String} {found : List Row} {filed : List FiledReview}
    {workflow old : String} (distinct : ∀ a b, digest a = digest b → a = b)
    (read : ∀ j ∈ filed, j.text = digest old) (changed : text workflow ≠ old) :
    judged digest text found filed workflow = none := by
  cases h : judged digest text found filed workflow with
  | none => rfl
  | some number =>
    obtain ⟨j, mem, -, same, -⟩ := judged_names_a_review h
    exact absurd (distinct _ _ (same.symm.trans (read j mem))) changed

end OpenMath.Laws
