import Lasso
open Lasso
/- Throwaway experiment. One workflow type, one semantics, one proof for every workflow and every property. -/
namespace W

inductive Kind | write | judge | ask | deliver | finish | giveUp
  deriving DecidableEq, BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

structure Act where
  line : Nat
  id : Nat
  kind : Kind
  role : Nat := 0
  art : Nat := 0
  results : Nat := 1
  deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

inductive Cond | last (id result : Nat) | no (c : Cond)
  deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

inductive Prog
  | skip | act (a : Act) | seq (p q : Prog) | ite (c : Cond) (p q : Prog)
  | loop (max : Nat) (body : Prog) (until_ : Cond)
  deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

inductive Frame | run (p : Prog) | again (left : Nat) (body : Prog) (until_ : Cond)
  deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited

/-- `who` is the person behind each role; `last` is the latest result of each step. -/
structure State where
  stack : List Frame
  last : List (Option Nat)
  who : List Nat
  deriving BEq, ReflBEq, LawfulBEq, Repr, Inhabited
instance : Hashable State where
  hash s := mixHash (hash s.last) (mixHash (hash s.who) (mixHash (hash s.stack.length)
    (match s.stack with
     | [] => 7 | .run (.act a) :: _ => hash a.id | .run (.seq ..) :: _ => 1 | .run _ :: _ => 2
     | .again n .. :: r => mixHash (hash n) (hash (r.map fun | .again m .. => m | _ => 0)))
    |> mixHash (hash (s.stack.map fun | .again m .. => m | _ => 0))))
instance : LawfulHashable State where
  hash_eq a b h := by rw [eq_of_beq h]

structure Workflow where
  roles : Nat
  apart : List (Nat × Nat) := []   -- roles that must be different persons
  steps : Nat
  prog : Prog

def Cond.eval (l : List (Option Nat)) : Cond → Bool
  | .last i r => l[i]?.join == some r
  | .no c => !c.eval l

/-- An atom of a property: an event pattern. `person` matches whoever stands behind a role. -/
structure Pat where
  kind : Kind
  person : Option Nat := none
  art : Option Nat := none
  result : Option Nat := none
  deriving BEq, ReflBEq, LawfulBEq, Hashable, Repr, Inhabited, DecidableEq
instance : LawfulHashable Pat where
  hash_eq a b h := by rw [eq_of_beq h]

def Pat.hits (who : List Nat) (a : Act) (r : Nat) (p : Pat) : Bool :=
  p.kind == a.kind && p.person.all (fun x => who[x]? == who[a.role]?) && p.art.all (· == a.art)
    && p.result.all (· == r)

def atoms : Formula Pat → List Pat
  | .tt | .ff => []
  | .atom a => [a]
  | .not p | .next p | .eventually p | .always p => atoms p
  | .and p q | .or p q | .implies p q | .iff p q | .until p q | .release p q => atoms p ++ atoms q

def step (ps : List Pat) (s : State) : Array (LStep Pat State) :=
  match s.stack with
  | [] => #[]
  | .run .skip :: k => #[(∅, {s with stack := k})]
  | .run (.act a) :: k => ((List.range a.results).map fun r =>
      (Std.HashSet.ofList (ps.filter (Pat.hits s.who a r)),
       ({s with stack := k, last := s.last.set a.id (some r)} : State))).toArray
  | .run (.seq p q) :: k => #[(∅, {s with stack := .run p :: .run q :: k})]
  | .run (.ite c p q) :: k => #[(∅, {s with stack := .run (if c.eval s.last then p else q) :: k})]
  | .run (.loop m b c) :: k =>
      #[(∅, {s with stack := match m with | 0 => k | n+1 => .run b :: .again n b c :: k})]
  | .again n b c :: k =>
      #[(∅, {s with stack := if c.eval s.last then k else match n with
          | 0 => k | m+1 => .run b :: .again m b c :: k})]

/-- Every way to seat persons behind the roles that respects `apart`. -/
def seats : Nat → List (List Nat)
  | 0 => [[]]
  | n+1 => (seats n).flatMap fun l => (List.range (n+1)).map (l ++ [·])
def Workflow.start (w : Workflow) : List State :=
  ((seats w.roles).filter fun l => w.apart.all fun (a, b) => l[a]? != l[b]?).map fun l =>
    ⟨[.run w.prog], List.replicate w.steps none, l⟩

def Prog.size : Prog → Nat
  | .skip | .act _ => 1
  | .seq p q | .ite _ p q => p.size + q.size + 1
  | .loop m b _ => m * (b.size + 1) + 2
def Frame.size : Frame → Nat
  | .run p => p.size
  | .again n b _ => n * (b.size + 1) + 1
def State.size (s : State) : Nat := (s.stack.map Frame.size).sum

theorem Prog.size_pos (p : Prog) : 0 < p.size := by cases p <;> simp [Prog.size]

theorem step_lt (ps : List Pat) (s t : State) (h : t ∈ LSys.targets (step ps) s) : t.size < s.size := by
  obtain ⟨st, l, who⟩ := s
  simp only [LSys.targets, step] at h
  split at h <;> simp_all [State.size, Frame.size, Prog.size]
  case h_3 => obtain ⟨a, _, rfl⟩ := h; simp
  case h_4 => omega
  case h_5 c p q k => split <;> omega
  case h_6 m b c k =>
    cases m <;> simp [Frame.size, Nat.succ_mul] <;> omega
  case h_7 n b c k =>
    split
    · omega
    · cases n <;> simp [Frame.size, Nat.succ_mul] <;> omega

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

end W
