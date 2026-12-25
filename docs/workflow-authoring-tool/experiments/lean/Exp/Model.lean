import Lasso
open Lasso
/- Experiment. One workflow type, one meaning, one proof for every workflow and every property. -/
namespace W

inductive Kind | write | judge | answer | deliver | finish | giveUp | limit
  deriving DecidableEq, BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

/-- What a declared result means. The author declares it; no check reads the word. -/
inductive Meaning | accepts | rejects | plain
  deriving DecidableEq, BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

/-- `standard` is the document that a judgement is made against, `overrules` the judging steps it is an appeal from. -/
structure Act where
  line : Nat
  id : Nat
  kind : Kind
  role : Option Nat := none
  doc : Option Nat := none
  standard : Option Nat := none
  overrules : List Nat := []
  results : List Meaning := [.plain]
  deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

/-- `last` is false for a step that has not run. -/
inductive Cond | last (id result : Nat) | no (c : Cond) | both (c d : Cond) | either (c d : Cond)
  deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

/-- A loop runs its body once and then at most `more` times. Reaching the limit is an event of its own, `lim`. -/
inductive Prog
  | skip | act (a : Act) | seq (p q : Prog) | ite (c : Cond) (p q : Prog)
  | loop (more : Nat) (body : Prog) (until_ : Cond) (lim : Act)
  deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

inductive Frame | run (p : Prog) | again (left : Nat) (body : Prog) (until_ : Cond) (lim : Act)
  deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

/-- `who` is the party behind each role; `got` is the result of the last event, so that a reported run shows it; `last` holds the latest results that the remaining work can still read. -/
structure State where
  stack : List Frame
  last : List (Nat × Nat)
  who : List Nat
  got : Nat := 0
  deriving BEq, ReflBEq, LawfulBEq, Repr, Inhabited
instance : Hashable State where
  hash s := mixHash (hash (s.got, s.last)) (mixHash (hash s.who) (hash (s.stack.map fun
    | .run (.act a) => a.id | .run _ => 1000000 | .again n .. => 1000001 + n)))
instance : LawfulHashable State where
  hash_eq a b h := by rw [eq_of_beq h]

structure Workflow where
  roles : Nat
  apart : List (Nat × Nat) := []
  docs : Nat
  goals : List Nat := []
  prog : Prog
  -- names, read by the report only
  roleNames : Array String := #[]
  steps : Array (String × Array String) := #[]

def Cond.eval (l : List (Nat × Nat)) : Cond → Bool
  | .last i r => l.contains (i, r)
  | .no c => !c.eval l
  | .both c d => c.eval l && d.eval l
  | .either c d => c.eval l || d.eval l
def Cond.reads (i : Nat) : Cond → Bool
  | .last j _ => i == j | .no c => c.reads i | .both c d | .either c d => c.reads i || d.reads i
def Prog.reads (i : Nat) : Prog → Bool
  | .skip | .act _ => false | .seq p q => p.reads i || q.reads i
  | .ite c p q => c.reads i || p.reads i || q.reads i | .loop _ b c _ => b.reads i || c.reads i
def Frame.reads (i : Nat) : Frame → Bool
  | .run p => p.reads i | .again _ b c _ => b.reads i || c.reads i

/-- An atom of a property: an event pattern. `person` matches whoever stands behind that role. -/
structure Pat where
  kind : Kind
  step : Option Nat := none
  person : Option Nat := none
  doc : Option Nat := none
  result : Option Nat := none
  means : Option Meaning := none
  deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited, DecidableEq
instance : LawfulHashable Pat where
  hash_eq a b h := by rw [eq_of_beq h]

def Pat.hits (who : List Nat) (a : Act) (r : Nat) (p : Pat) : Bool :=
  p.kind == a.kind && p.step.all (· == a.id) && p.person.all (fun x => a.role.any fun y => who[x]? == who[y]?)
    && p.doc.all (a.doc == some ·) && p.result.all (· == r) && p.means.all (a.results[r]? == some ·)

def atoms : Formula Pat → List Pat
  | .tt | .ff => []
  | .atom a => [a]
  | .not p | .next p | .eventually p | .always p => atoms p
  | .and p q | .or p q | .implies p q | .iff p q | .until p q | .release p q => atoms p ++ atoms q

/-- A move that is no event. -/
def quiet (s : State) : Option State := match s.stack with
  | [] | .run (.act _) :: _ => none
  | .run .skip :: k => some {s with stack := k}
  | .run (.seq p q) :: k => some {s with stack := .run p :: .run q :: k}
  | .run (.ite c p q) :: k => some {s with stack := .run (if c.eval s.last then p else q) :: k}
  | .run (.loop n b c l) :: k => some {s with stack := .run b :: .again n b c l :: k}
  | .again n b c l :: k => if c.eval s.last then some {s with stack := k} else match n with
      | 0 => none | m+1 => some {s with stack := .run b :: .again m b c l :: k}
def settle : Nat → State → State
  | 0, s => s | n+1, s => match quiet s with | some t => settle n t | none => s

def Prog.size : Prog → Nat
  | .skip | .act _ => 1
  | .seq p q | .ite _ p q => p.size + q.size + 1
  | .loop m b _ _ => (m + 1) * (b.size + 1) + 2
def Frame.size : Frame → Nat
  | .run p => p.size
  | .again n b _ _ => n * (b.size + 1) + 1
def State.size (s : State) : Nat := (s.stack.map Frame.size).sum
def State.settled (s : State) : State := settle s.size s

/-- Record result `r` of step `a`, keep what can still be read, and go to the next event. Ending ends the whole run. -/
def after (s : State) (k : List Frame) (a : Act) (r : Nat) : State :=
  let k := if a.kind == .finish || a.kind == .giveUp then [] else k
  let l := (s.last.filter (·.1 < a.id)) ++ [(a.id, r)] ++ (s.last.filter (a.id < ·.1))
  State.settled ⟨k, l.filter fun (i, _) => k.any (·.reads i), s.who, r⟩

def step (ps : List Pat) (s : State) : Array (LStep Pat State) :=
  match quiet s with
  | some t => #[(∅, t)]
  | none => match s.stack with
    | .run (.act a) :: k | .again _ _ _ a :: k => ((List.range a.results.length).map fun r =>
        (Std.HashSet.ofList (ps.filter (Pat.hits s.who a r)), after s k a r)).toArray
    | _ => #[]

/-- Every way in which the roles can be the same or different parties, respecting `apart`. -/
def seats : Nat → List (List Nat)
  | 0 => [[]]
  | n+1 => (seats n).flatMap fun l => (List.range (l.foldr (fun x m => max (x+1) m) 0 + 1)).map (l ++ [·])
def Workflow.start (w : Workflow) : List State :=
  ((seats w.roles).filter fun l => w.apart.all fun (a, b) => l[a]? != l[b]?).map fun l =>
    State.settled ⟨[.run w.prog], [], l, 0⟩

theorem Prog.size_pos (p : Prog) : 0 < p.size := by cases p <;> simp [Prog.size]

theorem quiet_lt {s t : State} (h : quiet s = some t) : t.size < s.size := by
  obtain ⟨st, l, who⟩ := s
  simp only [quiet] at h
  split at h
  · cases h
  · cases h
  · cases h; simp_all [State.size, Frame.size, Prog.size]
  · cases h; simp_all [State.size, Frame.size, Prog.size]; omega
  · cases h; simp_all [State.size, Frame.size, Prog.size]; split <;> omega
  · cases h; simp_all [State.size, Frame.size, Prog.size, Nat.succ_mul]; omega
  · split at h
    · cases h; simp_all [State.size, Frame.size]
    · split at h
      · cases h
      · cases h; simp_all [State.size, Frame.size, Nat.succ_mul]; omega

theorem settle_le (n : Nat) (s : State) : (settle n s).size ≤ s.size := by
  induction n generalizing s with
  | zero => simp [settle]
  | succ n ih =>
    simp only [settle]; split
    · next t h => exact Nat.le_trans (ih t) (Nat.le_of_lt (quiet_lt h))
    · exact Nat.le_refl _

/-- Every position of a run is an event: no reached state has a move that is no event. -/
theorem quiet_settle (n : Nat) (s : State) (h : s.size ≤ n) : quiet (settle n s) = none := by
  induction n generalizing s with
  | zero =>
    simp only [settle]
    cases hq : quiet s with
    | none => rfl
    | some t => have := quiet_lt hq; omega
  | succ n ih =>
    simp only [settle]; split
    · next t hq => exact ih t (by have := quiet_lt hq; omega)
    · assumption
theorem quiet_settled (s : State) : quiet s.settled = none := quiet_settle _ _ (Nat.le_refl _)

theorem after_le (s : State) (k : List Frame) (a : Act) (r : Nat) :
    (after s k a r).size ≤ (k.map Frame.size).sum := by
  simp only [after]
  refine Nat.le_trans (settle_le _ _) ?_
  simp only [State.size]; split <;> simp

theorem step_lt (ps : List Pat) (s t : State) (h : t ∈ LSys.targets (step ps) s) : t.size < s.size := by
  simp only [LSys.targets, step] at h
  split at h
  · next u hu => simp at h; subst h; exact quiet_lt hu
  · split at h
    · next a k hs =>
      simp at h; obtain ⟨r, _, rfl⟩ := h
      have := after_le s k a r; simp only [State.size, hs, List.map_cons, List.sum_cons, Frame.size, Prog.size]
      simp only [State.size] at this; omega
    · next n b c a k hs =>
      simp at h; obtain ⟨r, _, rfl⟩ := h
      have := after_le s k a r; simp only [State.size, hs, List.map_cons, List.sum_cons, Frame.size]
      simp only [State.size] at this; omega
    · simp at h

def reachList {S : Type} (succ : S → Array S) : Nat → List S → List S
  | 0, L => L
  | n+1, L => L ++ reachList succ n (L.flatMap fun s => (succ s).toList)

/-- A system whose steps all decrease a number reaches finitely many states. -/
theorem finite_of_measure {S : Type} (init : List S) (succ : S → Array S) (m : S → Nat)
    (dec : ∀ s t, t ∈ succ s → m t < m s) : FiniteReach init succ := by
  have sub : ∀ n (L : List S), ∀ x ∈ L, x ∈ reachList succ n L := by
    intro n L x h; cases n <;> simp [reachList, h]
  have closed : ∀ n (L : List S), (∀ x ∈ L, m x ≤ n) →
      ∀ s ∈ reachList succ n L, ∀ t ∈ succ s, t ∈ reachList succ n L := by
    intro n
    induction n with
    | zero => intro L h s hs t ht; have := dec s t ht; have := h s hs; omega
    | succ n ih =>
      intro L h s hs t ht
      have h' : ∀ x ∈ L.flatMap (fun s => (succ s).toList), m x ≤ n := by
        intro x hx
        obtain ⟨y, hy, hxy⟩ := List.mem_flatMap.1 hx
        have := dec y x (by simpa using hxy); have := h y hy; omega
      refine List.mem_append_right _ ?_
      rcases List.mem_append.1 hs with hs | hs
      · exact sub _ _ _ (List.mem_flatMap.2 ⟨s, hs, by simpa using ht⟩)
      · exact ih _ h' s hs t ht
  have bound : ∀ L : List S, ∃ n, ∀ x ∈ L, m x ≤ n := by
    intro L
    induction L with
    | nil => exact ⟨0, by simp⟩
    | cons a L ih =>
      obtain ⟨n, hn⟩ := ih
      refine ⟨n + m a, fun x hx => ?_⟩
      rcases List.mem_cons.1 hx with rfl | hx
      · omega
      · have := hn x hx; omega
  obtain ⟨n, hn⟩ := bound init
  refine ⟨reachList succ n init, fun s hs => ?_⟩
  induction hs with
  | base h => exact sub _ _ _ h
  | step _ ht ih => exact closed n init hn _ ih _ ht

def stepFn (φ : Formula Pat) : LSys.StepFn Pat State := let ps := atoms φ; fun s => (step ps s, ∅)

/-- Ask one property of one workflow. -/
def ask (φ : Formula Pat) (w : Workflow) : EmptinessResult (State × Nat) :=
  modelCheckFairRoutedOfStep φ w.start (stepFn φ) (fun _ => true)

def Workflow.IsRun (w : Workflow) (φ : Formula Pat) (ρ : Nat → LSys.Edge Pat State) : Prop :=
  (LSys.toSpec (fun s => (stepFn φ s).1) w.start (fun s => (stepFn φ s).2)).isRun ρ
def Holds (φ : Formula Pat) (ρ : Nat → LSys.Edge Pat State) : Prop :=
  Formula.directSatisfies (LSys.valuation (fun s => (stepFn φ s).2) ρ) φ

theorem finite (φ : Formula Pat) (w : Workflow) :
    FiniteReach w.start (LSys.targets fun s => (stepFn φ s).1) :=
  finite_of_measure _ _ State.size fun s t h => step_lt (atoms φ) s t h

/-- For every workflow and every property: "satisfied" means that every run satisfies it. -/
theorem ask_holds {φ : Formula Pat} {w : Workflow} {n : Nat} (h : ask φ w = .empty n) :
    ∀ ρ, w.IsRun φ ρ → Holds φ ρ :=
  modelCheckFairRoutedOfStep_empty_unsat φ _ _ _ (finite φ w) h

/-- For every workflow and every property: a reported run is a run of the workflow and breaks it. -/
theorem ask_fails {φ : Formula Pat} {w : Workflow} {stem loop : List (State × Nat)}
    (h : ask φ w = .nonEmpty stem loop) :
    ∃ ρ, w.IsRun φ ρ ∧ ¬ Holds φ ρ ∧ (∀ n, (lassoAt stem loop.tail n).map Prod.fst = some (ρ n).1) :=
  modelCheckFairRoutedOfStep_nonEmpty_sat φ _ _ _ (fun _ _ _ _ _ => rfl) (fun _ => finite φ w) h


theorem start_quiet (w : Workflow) : ∀ s ∈ w.start, quiet s = none := by
  intro s h; simp only [Workflow.start, List.mem_map] at h
  obtain ⟨l, _, rfl⟩ := h; exact quiet_settled _
theorem step_quiet (ps : List Pat) (s t : State) (hs : quiet s = none)
    (h : t ∈ LSys.targets (step ps) s) : quiet t = none := by
  simp only [LSys.targets, step, hs] at h
  split at h <;> simp at h
  all_goals (obtain ⟨r, _, rfl⟩ := h; exact quiet_settled _)
end W
