import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Clerk

namespace OpenMath.Invariants

private theorem two_differ {names : List String} (enough : 2 ≤ names.eraseDups.length) :
    ∃ a ∈ names, ∃ b ∈ names, a ≠ b := by
  cases names with
  | nil => simp at enough
  | cons first rest =>
    rw [List.eraseDups_cons, List.length_cons] at enough
    cases left : rest.filter fun name => !name == first with
    | nil => simp [left] at enough
    | cons second _ =>
      have member : second ∈ rest.filter fun name => !name == first := by simp [left]
      simp only [List.mem_filter, Bool.not_eq_true', beq_eq_false_iff_ne] at member
      exact ⟨first, List.mem_cons_self, second, List.mem_cons_of_mem _ member.1, member.2.symm⟩

private theorem member_iff {register : List Json} {asked entry : Json} :
    entry ∈ reviewsOf register asked ↔ entry ∈ register ∧ Goals.reviewed asked entry := by
  simp only [reviewsOf, List.mem_filter, Bool.and_eq_true, same_text, same_null, Goals.reviewed, and_assoc]

private theorem answered_models {found : Situation} (answered : Clerk.decide found ≠ .request ∧ Clerk.decide found ≠ .wait) :
    reviewers ≤ found.models := by
  unfold Clerk.decide at answered
  split at answered
  · exact absurd rfl answered.1
  · split at answered
    · exact absurd rfl answered.2
    · rename_i enough
      exact Nat.not_lt.1 enough

theorem W3_019 : Goals.W3_019 := by
  intro register asked found answer
  unfold reviewOf at answer
  obtain ⟨outcome, decided, rfl⟩ := Option.map_eq_some_iff.1 answer
  have move : Clerk.decide (situation register asked) ≠ .request ∧ Clerk.decide (situation register asked) ≠ .wait := by
    constructor <;> intro other <;> simp [other] at decided
  constructor
  · obtain ⟨a, first, b, second, differ⟩ := two_differ (answered_models move)
    simp only [situation, List.map_map, List.mem_map, Function.comp] at first second
    obtain ⟨one, inOne, rfl⟩ := first
    obtain ⟨two, inTwo, rfl⟩ := second
    exact ⟨one, (member_iff.1 inOne).1, two, (member_iff.1 inTwo).1, (member_iff.1 inOne).2, (member_iff.1 inTwo).2,
      differ⟩
  · intro aligned entry inside filed
    rw [Facts.get_mkObj (value := Json.str _) (by simp) (List.mem_cons_of_mem _ List.mem_cons_self)] at aligned
    split at decided
    · rename_i accepts
      have all := (accepted_by_all accepts).2.2 (modelOf entry, outcomeOf entry)
        (List.mem_map.2 ⟨entry, member_iff.2 ⟨inside, filed⟩, rfl⟩)
      simp only [outcomeOf] at all
      split at all
      · rename_i own
        exact same_text.1 own
      · cases all
    · cases decided
      simp at aligned
    · cases decided

end OpenMath.Invariants
