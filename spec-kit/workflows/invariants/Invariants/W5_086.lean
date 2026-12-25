import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Facts

namespace OpenMath.Invariants

private theorem settled {facts work returns runs decision record : Json} {lanes results : List (String × Json)} {key : String}
    {result : Cycle.Return} (done : Cycle.settle facts work returns runs lanes results key decision = .ok (result, record)) :
    get record "outcome" = .str result.outcome.name := by
  unfold Cycle.settle at done
  dsimp only at done
  repeat' first
    | (cases done; done)
    | (cases done; exact get_mkObj (by simp) (by simp))
    | split at done
    | obtain ⟨_, _, done⟩ := bound done

private def carries (record : Json) : Prop := get record "outcome" = .str "delivered"

private def apart (state : List String × List Cycle.Decision × List Cycle.Return × List (String × Json)) : Prop :=
  (∀ pair ∈ state.2.2.2, carries pair.2 → ∃ sent, Goals.message pair.2 = some sent ∧ blank sent = false ∧ sent ∈ state.1) ∧
    ∀ one ∈ state.2.2.2, ∀ other ∈ state.2.2.2, one.1 ≠ other.1 → carries one.2 → carries other.2 →
      Goals.message one.2 ≠ Goals.message other.2

private theorem named {outcome : Cycle.Outcome} (h : Json.str outcome.name = .str "delivered") : outcome = .delivered := by
  cases outcome <;> simp_all [Cycle.Outcome.name]

theorem W5_086 : Goals.W5_086 := by
  intro input record accepted
  obtain ⟨subjects, returns, found⟩ := collected accepted
  unfold Cycle.collect at found
  obtain ⟨_, distinct, found⟩ := bound found
  iterate 9 obtain ⟨_, _, found⟩ := bound found
  obtain ⟨last, loop, found⟩ := bound found
  have held : apart last := by
    refine looped apart ?_ loop ⟨by simp, by simp⟩
    intro pair before after done held
    obtain ⟨⟨result, entry⟩, settle, done⟩ := bound done
    have outcome := settled settle
    dsimp only at done
    split at done
    · next delivered =>
      obtain ⟨_, fresh, done⟩ := bound done
      have fresh := required fresh
      cases done
      rw [Option.any_eq_true] at fresh
      obtain ⟨sent, found, fresh⟩ := fresh
      simp only [Bool.and_eq_true, Bool.not_eq_true', List.contains_eq_mem, decide_eq_false_iff_not] at fresh
      have found : Goals.message entry = some sent := found
      have new : ∀ old ∈ before.2.2.2, carries old.2 → Goals.message old.2 ≠ some sent := by
        intro old member h same
        obtain ⟨other, theirs, _, there⟩ := held.1 old member h
        rw [theirs] at same
        cases same
        exact fresh.2 there
      constructor
      · intro old member h
        rcases List.mem_append.1 member with old' | last
        · obtain ⟨other, theirs, full, there⟩ := held.1 old old' h
          exact ⟨other, theirs, full, List.mem_append_left _ there⟩
        · cases List.mem_singleton.1 last
          refine ⟨sent, found, fresh.1, List.mem_append_right _ ?_⟩
          have : [text (get (get entry "evidence") "message_id"), text (get (get entry "evidence") "delivery")].find?
            (!·.isEmpty) = some sent := found
          simp [this]
      · intro one first other second differ h h'
        rcases List.mem_append.1 first with a | a <;> rcases List.mem_append.1 second with b | b
        · exact held.2 one a other b differ h h'
        · cases List.mem_singleton.1 b
          rw [found]; exact new one a h
        · cases List.mem_singleton.1 a
          rw [found]; exact fun e => new other b h' e.symm
        · cases List.mem_singleton.1 a
          cases List.mem_singleton.1 b
          exact absurd rfl differ
    · next other =>
      cases done
      have silent : ¬ carries entry := fun h => other (named (outcome ▸ h))
      constructor
      · intro old member h
        rcases List.mem_append.1 member with old' | last
        · exact held.1 old old' h
        · cases List.mem_singleton.1 last; exact absurd h silent
      · intro one first other second differ h h'
        rcases List.mem_append.1 first with a | a
        · rcases List.mem_append.1 second with b | b
          · exact held.2 one a other b differ h h'
          · cases List.mem_singleton.1 b; exact absurd h' silent
        · cases List.mem_singleton.1 a; exact absurd h silent
  cases found
  have reads : ∀ key, carries (get (Json.mkObj last.2.2.2) key) → (key, get (Json.mkObj last.2.2.2) key) ∈ last.2.2.2 := by
    intro key h
    cases read : (Std.TreeMap.Raw.ofList last.2.2.2 compare).get? key with
    | none =>
      have : get (Json.mkObj last.2.2.2) key = .null := by
        simp only [Wire.get, Json.mkObj, Json.getObjVal?, read]; rfl
      rw [this] at h; cases h
    | some value =>
      have : get (Json.mkObj last.2.2.2) key = value := by
        simp only [Wire.get, Json.mkObj, Json.getObjVal?, read]; rfl
      rw [this]
      rw [Std.TreeMap.Raw.ofList_eq_insertMany_empty] at read
      exact (present Std.TreeMap.Raw.WF.emptyc read).resolve_left (by simp)
  refine ⟨by simpa [List.map_map, Function.comp_def] using required distinct, ?_, ?_⟩
  · intro key h
    obtain ⟨sent, found, full, _⟩ := held.1 (key, _) (reads key h) h
    exact ⟨sent, found, full⟩
  · intro one other differ first second
    exact held.2 (one, _) (reads one first) (other, _) (reads other second) differ first second

end OpenMath.Invariants
