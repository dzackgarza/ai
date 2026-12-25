import Facts
import Goals

open Lean OpenMath.Wire

namespace OpenMath.Invariants

private theorem judged_quiet {snapshot : Json} {entry : String × Json}
    (ok : Driver.judged snapshot entry = .ok false) :
    ∃ lanes, (get snapshot entry.1).getObjVal? "lanes" = .ok lanes ∧ Driver.outstanding entry.2 lanes = false := by
  simp only [Driver.judged, bind, Except.bind, pure, Except.pure, throw, throwThe, MonadExceptOf.throw] at ok
  split at ok
  · simp at ok
  · cases found : (get snapshot entry.1).getObjVal? "lanes" with
    | error e => simp [found, Except.toOption] at ok
    | ok lanes =>
      simp only [found, Except.toOption] at ok
      split at ok
      · simp at ok
      · exact ⟨lanes, rfl, by simpa using ok⟩

private theorem mapM_each {f : String × Json → Except String Bool} :
    ∀ {items : List (String × Json)} {out : List Bool}, items.mapM f = .ok out → out.any id = false →
      ∀ item ∈ items, f item = .ok false
  | [], _, _, _ => by simp
  | item :: rest, out, ok, quiet => by
    rw [List.mapM_cons] at ok
    cases first : f item with
    | error e => simp [first, bind, Except.bind] at ok
    | ok value =>
      cases others : rest.mapM f with
      | error e => simp [first, others, bind, Except.bind] at ok
      | ok values =>
        simp [first, others, bind, Except.bind, pure, Except.pure] at ok
        subst ok
        simp only [List.any_cons, id, Bool.or_eq_false_iff] at quiet
        intro other member
        rcases List.mem_cons.mp member with rfl | inside
        · rw [first, quiet.1]
        · exact mapM_each others quiet.2 other inside

theorem W5_063a : Goals.W5_063a := by
  intro snapshot allocations
  constructor
  · intro bad
    unfold Driver.actionable
    have refused : ((entries snapshot).isEmpty || !Driver.isObject allocations
        || (entries snapshot).map (·.1) != (entries allocations).map (·.1)) = true := by
      rcases bad with none | other
      · simp [none]
      · simp [other]
    rw [ite_eq_left refused]
    rfl
  · intro ok entry member
    unfold Driver.actionable at ok
    split at ok
    · simp [bind, Except.bind, throw, throwThe, MonadExceptOf.throw] at ok
    · cases all : (entries allocations).mapM (Driver.judged snapshot) with
      | error e => simp [all, bind, Except.bind] at ok
      | ok values =>
        simp only [all, bind, Except.bind, pure, Except.pure, Except.ok.injEq] at ok
        exact judged_quiet (mapM_each all ok entry member)

end OpenMath.Invariants
