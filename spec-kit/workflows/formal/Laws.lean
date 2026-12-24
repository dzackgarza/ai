import Conduct

/-!
The laws of `docs/workflow-laws.md` as rules on a gate. `Conduct.breaches` names what breaks a law at a
gate, computed from what the gate declares. `Breaches.lean` applies it to every workflow.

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

/-- Nobody but the chooser stands behind the result. -/
def Basis.bare : Basis → Bool
  | .word | .reads .. => true
  | .filed _ | .observed _ => false

/-- Whose word the next step relies on. Words and files are in the hands of whoever answers, also
where they repeat what someone else said. -/
def Outcome.decider (o : Outcome) (c : Conduct) : Party :=
  match o.basis with
  | .word | .reads .. => c.answers
  | .filed form => form.filer
  | .observed _ => .clerk

/-- The party that gains decides this by itself. -/
def Outcome.selfDecided (o : Outcome) (c : Conduct) (a : Act) : Bool :=
  o.act == a && (o.decider c).gains

/-- A later step relies on a statement, and the record does not show whose it is. A plain "not done"
is no such statement: nothing is built on it, and it has to stay the cheapest answer. -/
def Outcome.unwitnessed (o : Outcome) : Bool :=
  (!(o.act matches .route | .setback) || o.source.isSome) && o.basis.bare

/-- The same answer can say that the work is not finished. -/
def Outcome.candid (o : Outcome) : Bool :=
  o.unfinished || match o.basis with
  | .filed form => form.asks .shortfall
  | _ => false

/-- For this claim of success there is an honest "not done" that costs no more. -/
def Conduct.honest (c : Conduct) (o : Outcome) : Bool :=
  o.candid || c.outcomes.any fun s => s.act == .setback && decide (s.basis.burden ≤ o.basis.burden)

def Review.breaks (r : Review) : Law → Bool
  | .separateReviewer => r.starts.gains || r.briefs.gains
  | .ownExamination => r.examined.isNone
  | .noBackChannel => !r.recorded
  | .everyAttempt => r.attempts.gains
  | .standardFirst => r.standard.gains || r.frozen.isNone
  | .exactScope => r.bound.isNone
  | _ => false

/-- The result breaks the law. -/
def Outcome.breaks (o : Outcome) (c : Conduct) : Law → Bool
  | .notOwnJudge => o.selfDecided c .approval
  | .noHearsay => o.source.any (· != c.answers) && o.basis.bare
  | .namedAuthor => o.unwitnessed
  | .claimantProves => o.succeeds && o.basis.bare
  | .verdictBinds => o.selfDecided c .overrule
  | .noSelfGrant => o.selfDecided c .authority
  | .exceptionsByOthers => o.selfDecided c .exempt
  | .badNews => o.succeeds && match o.basis with
    | .filed form => form.filer.gains && !form.asks .shortfall
    | _ => false
  | .failureCheap => o.succeeds && !c.honest o
  | _ => false

def Basis.files : Basis → List String
  | .reads _ files => files
  | _ => []

/-- Where a gate breaks a law: the results, the files, or its review. -/
def Conduct.breaches (c : Conduct) (l : Law) : List String :=
  (if c.review.any (·.breaks l) then ["review"] else [])
    ++ (c.outcomes.filter (·.breaks c l)).map (·.choice)
    ++ (if l = .onlyClerkWrites
      then (c.writes ++ c.outcomes.flatMap (·.basis.files)).eraseDups else [])

/-- What the declaration says to the gate's credit and no program can check: that the step really
observes the fact, that a result states nothing about the work, and that a review comes about as
stated. Each entry gives the law, the result or `review`, and the step that is relied on. Whoever
reviews the definition judges these. The author's word does not make the law kept. -/
def Conduct.unjudged (c : Conduct) (l : Law) : List (String × String) :=
  (if l = .claimantProves then c.outcomes.filterMap fun o => match o.basis, o.act with
      | .observed step, _ => some (o.choice, step)
      | .word, .route => some (o.choice, "")
      | _, _ => none
    else [])
  ++ match c.review with
    | none => []
    | some r => if r.breaks l then [] else match l with
      | .ownExamination => [("review", r.examined.getD "")]
      | .standardFirst => [("review", r.frozen.getD "")]
      | .exactScope => [("review", r.bound.getD "")]
      | .separateReviewer | .noBackChannel | .everyAttempt => [("review", "")]
      | _ => []

def Conduct.keeps (c : Conduct) (l : Law) : Bool := (c.breaches l).isEmpty

/-- A party that gains claims success on its own word, and nobody else reviews in this workflow. -/
def unreviewed (gates : List Conduct) : Bool :=
  gates.any (fun c => c.outcomes.any fun o => o.succeeds && (o.decider c).gains)
    && gates.all (·.review.isNone)

/-! ## What a gate that keeps a law gives, whichever result an agent chooses -/

theorem Conduct.keeps_each {c : Conduct} {l : Law} (ok : c.keeps l = true) {o : Outcome}
    (mem : o ∈ c.outcomes) : o.breaks c l = false := by
  simp only [keeps, breaches, List.isEmpty_iff, List.append_eq_nil_iff, List.map_eq_nil_iff,
    List.filter_eq_nil_iff] at ok
  simpa using ok.1.2 o mem

/-- No result that claims success rests on a bare word or on a file that an agent wrote. -/
theorem no_shortcut {c : Conduct} (ok : c.keeps .claimantProves = true) {o : Outcome}
    (mem : o ∈ c.outcomes) (succeeds : o.succeeds = true) :
    (∃ form, o.basis = .filed form) ∨ ∃ step, o.basis = .observed step := by
  have := Conduct.keeps_each ok mem
  cases basis : o.basis with
  | word | reads => simp [Outcome.breaks, succeeds, basis, Basis.bare] at this
  | filed form => exact .inl ⟨form, rfl⟩
  | observed step => exact .inr ⟨step, rfl⟩

/-- Whoever gains never accepts the work: a program observes it, or a party that does not gain filed
the approval. -/
theorem gainer_never_approves {c : Conduct} (ok : c.keeps .notOwnJudge = true) {o : Outcome}
    (mem : o ∈ c.outcomes) (approves : o.act = .approval) : (o.decider c).gains = false := by
  simpa [Outcome.breaks, Outcome.selfDecided, approves] using Conduct.keeps_each ok mem

/-- To say that the work is not done never costs more than to claim that it is. -/
theorem failure_is_cheap {c : Conduct} (ok : c.keeps .failureCheap = true) {o : Outcome}
    (mem : o ∈ c.outcomes) (succeeds : o.succeeds = true) :
    o.candid = true ∨ ∃ s ∈ c.outcomes, s.act = .setback ∧ s.basis.burden ≤ o.basis.burden := by
  have := Conduct.keeps_each ok mem
  cases candid : o.candid with
  | true => exact .inl rfl
  | false => exact .inr (by simpa [Outcome.breaks, succeeds, Conduct.honest, candid] using this)

end OpenMath.Laws
