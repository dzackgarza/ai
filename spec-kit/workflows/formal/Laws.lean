import Conduct

/-!
The laws of `docs/workflow-laws.md` as rules on a gate. `broken` names the laws that a gate breaks,
computed from what the gate declares in its `Conduct`. `Breaches.lean` applies it to every workflow.

Two laws are not rules on one gate. That the record is only added to (L7) is a property of the
clerk: `Step.adds` in `Clerk.lean`. That nobody is above the laws (L14) holds for whoever writes a
workflow or the clerk itself, and no program checks it today.
-/

namespace OpenMath.Laws

inductive Law where
  | notOwnJudge | separateReviewer | ownExamination | noHearsay | namedAuthor | noBackChannel
  | onlyAdded | everyAttempt | standardFirst | claimantProves | exactScope | verdictBinds
  | noSelfGrant | nobodyAbove | exceptionsByOthers | badNews | failureCheap | onlyClerkWrites
  deriving DecidableEq, Repr

def Law.all : List Law :=
  [.notOwnJudge, .separateReviewer, .ownExamination, .noHearsay, .namedAuthor, .noBackChannel,
    .onlyAdded, .everyAttempt, .standardFirst, .claimantProves, .exactScope, .verdictBinds,
    .noSelfGrant, .nobodyAbove, .exceptionsByOthers, .badNews, .failureCheap, .onlyClerkWrites]

/-- The number that the document gives the law. -/
def Law.number (l : Law) : Nat := Law.all.idxOf l + 1

def Outcome.party (o : Outcome) (c : Conduct) : Party := o.source.getD c.answers

/-- Nobody but the chooser stands behind the result. -/
def Basis.bare : Basis → Bool
  | .word | .reads .. => true
  | .filed _ | .observed _ => false

def Outcome.unwitnessed (o : Outcome) : Bool := o.act != .route && o.basis.bare

/-- The party that gains decides this by itself. -/
def Outcome.selfDecided (o : Outcome) (c : Conduct) (a : Act) : Bool :=
  o.act == a && (o.party c).gains && !(o.basis matches .observed _)

/-- The least burden among results that claim success. -/
def Conduct.cheapest (c : Conduct) : Option Nat :=
  ((c.outcomes.filter Outcome.succeeds).map (·.basis.burden)).min?

/-- An honest "not done" can be chosen, and it costs no more than any claim of success. -/
def Conduct.honest (c : Conduct) : Bool :=
  match c.cheapest with
  | none => true
  | some least => c.outcomes.any fun o => o.act == .setback && decide (o.basis.burden ≤ least)

def Review.breaks (r : Review) : Law → Bool
  | .separateReviewer => r.starts.gains || r.briefs.gains
  | .ownExamination => r.examined.isNone
  | .noBackChannel => !r.recorded
  | .everyAttempt => r.attempts.gains
  | .standardFirst => r.standard.gains || r.frozen.isNone
  | .exactScope => r.bound.isNone
  | _ => false

def Conduct.breaks (c : Conduct) (l : Law) : Bool :=
  c.review.any (·.breaks l) || match l with
  | .notOwnJudge => c.outcomes.any (·.selfDecided c .approval)
  | .noHearsay => c.outcomes.any fun o => o.source.any (· != c.answers) && o.basis.bare
  | .namedAuthor => c.outcomes.any Outcome.unwitnessed
  | .claimantProves => c.outcomes.any fun o => o.succeeds && o.basis.bare
  | .verdictBinds => c.outcomes.any (·.selfDecided c .overrule)
  | .noSelfGrant => c.outcomes.any (·.selfDecided c .authority)
  | .exceptionsByOthers => c.outcomes.any (·.selfDecided c .exempt)
  | .badNews => c.outcomes.any fun o => o.succeeds && match o.basis with
    | .filed form => form.filer.gains && !form.asks .shortfall
    | _ => false
  | .failureCheap => !c.honest
  | .onlyClerkWrites => !c.writes.isEmpty || c.outcomes.any (·.basis matches .reads ..)
  | _ => false

def Conduct.broken (c : Conduct) : List Law := Law.all.filter c.breaks

/-! ## What a gate without a breach gives, whichever result an agent chooses -/

/-- No result that claims success rests on a bare word or on a file that an agent wrote. -/
theorem no_shortcut {c : Conduct} (ok : c.breaks .claimantProves = false) :
    ∀ o ∈ c.outcomes, o.succeeds = true → (∃ form, o.basis = .filed form) ∨ ∃ step, o.basis = .observed step := by
  intro o mem succeeds
  simp only [Conduct.breaks, Bool.or_eq_false_iff, List.any_eq_false, Bool.and_eq_true, not_and,
    Bool.not_eq_true] at ok
  have := ok.2 o mem succeeds
  cases basis : o.basis with
  | word | reads => simp [basis, Basis.bare] at this
  | filed form => exact .inl ⟨form, rfl⟩
  | observed step => exact .inr ⟨step, rfl⟩

/-- Whoever gains never accepts the work, unless a program observes what is stated. -/
theorem gainer_never_approves {c : Conduct} (ok : c.breaks .notOwnJudge = false) :
    ∀ o ∈ c.outcomes, o.act = .approval → (o.party c).gains = true → ∃ step, o.basis = .observed step := by
  intro o mem approves gains
  simp only [Conduct.breaks, Bool.or_eq_false_iff, List.any_eq_false] at ok
  have := ok.2 o mem
  cases basis : o.basis <;> simp_all [Outcome.selfDecided]

/-- To say that the work is not done never costs more than to claim that it is. -/
theorem failure_is_cheap {c : Conduct} (ok : c.breaks .failureCheap = false) {o : Outcome}
    (mem : o ∈ c.outcomes) (succeeds : o.succeeds = true) :
    ∃ s ∈ c.outcomes, s.act = .setback ∧ s.basis.burden ≤ o.basis.burden := by
  have honest : c.honest = true := by simpa [Conduct.breaks] using (Bool.or_eq_false_iff.1 ok).2
  have here : o.basis.burden ∈ (c.outcomes.filter Outcome.succeeds).map (·.basis.burden) :=
    List.mem_map.2 ⟨o, List.mem_filter.2 ⟨mem, succeeds⟩, rfl⟩
  unfold Conduct.honest Conduct.cheapest at honest
  cases least : ((c.outcomes.filter Outcome.succeeds).map (·.basis.burden)).min? with
  | none => rw [List.min?_eq_none_iff] at least; rw [least] at here; exact nomatch here
  | some n =>
    simp only [least, List.any_eq_true, Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at honest
    obtain ⟨s, inS, act, low⟩ := honest
    exact ⟨s, inS, act, Nat.le_trans low ((List.min?_eq_some_iff.1 least).2 _ here)⟩

end OpenMath.Laws
