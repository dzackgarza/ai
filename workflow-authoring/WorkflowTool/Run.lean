import Lasso
import WorkflowTool.Object
open Lasso
/-
What a run is, and one question to all runs of a workflow. The two theorems `ask_holds` and `ask_fails` are proved
once. They cover every workflow and every property.
-/
namespace WorkflowTool
variable {D : Decls}

instance : Hashable (Fin n) := ⟨fun i => hash i.val⟩
instance : Hashable D.Answer := ⟨fun a => mixHash (hash a.1.val) (hash a.2.val)⟩

inductive Frame (D : Decls)
  | run (p : Prog D)
  | again (left : Nat) (body : Prog D) (until_ : Cond D) (limit : D.StepRef)
  deriving DecidableEq

/-- `stack` is the remaining work. `last` holds the latest results that it can still read. `who` is the party behind
each role. `got` is the last event, so that a reported run shows it. -/
structure State (D : Decls) where
  stack : List (Frame D)
  last : List D.Answer
  who : List Nat
  got : Option D.Answer := none
  deriving DecidableEq
instance : Hashable (State D) where
  hash s := mixHash (hash (s.got, s.last)) (mixHash (hash s.who) (hash (s.stack.map fun
    | .run (.act a) => a.val | .run _ => 1000000 | .again n .. => 1000001 + n)))
instance : LawfulHashable (State D) where
  hash_eq a b h := by rw [eq_of_beq h]
instance : Inhabited (State D) := ⟨⟨[], [], [], none⟩⟩

def Cond.eval (l : List D.Answer) : Cond D → Bool
  | .last a => l.contains a
  | .no c => !c.eval l
  | .both c d => c.eval l && d.eval l
  | .either c d => c.eval l || d.eval l
def Cond.reads (s : D.StepRef) : Cond D → Bool
  | .last a => s == a.1
  | .no c => c.reads s
  | .both c d | .either c d => c.reads s || d.reads s
def Prog.reads (s : D.StepRef) : Prog D → Bool
  | .skip | .act _ => false
  | .seq p q => p.reads s || q.reads s
  | .ite c p q => c.reads s || p.reads s || q.reads s
  | .loop _ b c _ => b.reads s || c.reads s
def Frame.reads (s : D.StepRef) : Frame D → Bool
  | .run p => p.reads s
  | .again _ b c _ => b.reads s || c.reads s

/-- An atom of a property: an event pattern. `person` matches whoever stands behind that role. -/
structure Pat (D : Decls) where
  kind : Kind
  step : Option D.StepRef := none
  answer : Option D.Answer := none
  person : Option D.Role := none
  doc : Option D.Doc := none
  means : Option Meaning := none
  deriving DecidableEq
instance : Hashable (Pat D) where
  hash p := mixHash (hash (p.kind, p.means)) (hash (p.step, p.answer, p.person, p.doc))
instance : LawfulHashable (Pat D) where
  hash_eq a b h := by rw [eq_of_beq h]

def Pat.hits (who : List Nat) (a : D.Answer) (p : Pat D) : Bool :=
  let act := D.act a.1
  p.kind == act.kind && p.step.all (· == a.1) && p.answer.all (· == a)
    && p.person.all (fun x => act.role.any fun y => who[x.val]? == who[y.val]?)
    && p.doc.all (act.doc == some ·) && p.means.all (· == (D.result a).2)

def atoms : Formula (Pat D) → List (Pat D)
  | .tt | .ff => []
  | .atom a => [a]
  | .not p | .next p | .eventually p | .always p => atoms p
  | .and p q | .or p q | .implies p q | .iff p q | .until p q | .release p q => atoms p ++ atoms q

/-- A move that is no event. -/
def quiet (s : State D) : Option (State D) := match s.stack with
  | [] | .run (.act _) :: _ => none
  | .run .skip :: k => some {s with stack := k}
  | .run (.seq p q) :: k => some {s with stack := .run p :: .run q :: k}
  | .run (.ite c p q) :: k => some {s with stack := .run (if c.eval s.last then p else q) :: k}
  | .run (.loop n b c l) :: k => some {s with stack := .run b :: .again n b c l :: k}
  | .again n b c l :: k => if c.eval s.last then some {s with stack := k} else match n with
      | 0 => none
      | m+1 => some {s with stack := .run b :: .again m b c l :: k}
def settle : Nat → State D → State D
  | 0, s => s
  | n+1, s => match quiet s with | some t => settle n t | none => s

def Prog.size : Prog D → Nat
  | .skip | .act _ => 1
  | .seq p q | .ite _ p q => p.size + q.size + 1
  | .loop m b _ _ => (m + 1) * (b.size + 1) + 2
def Frame.size : Frame D → Nat
  | .run p => p.size
  | .again n b _ _ => n * (b.size + 1) + 1
def State.size (s : State D) : Nat := (s.stack.map Frame.size).sum
def State.settled (s : State D) : State D := settle s.size s

/-- Record the answer `a`, keep the results that can still be read, and go to the next event. Finishing and giving
up end the whole run. -/
def after (s : State D) (k : List (Frame D)) (a : D.Answer) : State D :=
  let k := match D.act a.1 with | .finish | .giveUp => [] | _ => k
  let l := (s.last.filter (·.1 < a.1)) ++ [a] ++ (s.last.filter (a.1 < ·.1))
  State.settled ⟨k, l.filter fun x => k.any (·.reads x.1), s.who, some a⟩

/-- One event: the step that is next returns any of its declared results. -/
def step (ps : List (Pat D)) (s : State D) : Array (LStep (Pat D) (State D)) :=
  match quiet s with
  | some t => #[(∅, t)]
  | none => match s.stack with
    | .run (.act a) :: k | .again _ _ _ a :: k => ((List.finRange (D.count a)).map fun r =>
        (Std.HashSet.ofList (ps.filter (Pat.hits s.who ⟨a, r⟩)), after s k ⟨a, r⟩)).toArray
    | _ => #[]

/-- Every way in which `n` roles can be the same or different parties. -/
def seats : Nat → List (List Nat)
  | 0 => [[]]
  | n+1 => (seats n).flatMap fun l => (List.range (l.foldr (fun x m => max (x+1) m) 0 + 1)).map (l ++ [·])
def Workflow.start (w : Workflow) : List (State w.decls) :=
  ((seats w.decls.roles.length).filter fun l => w.apart.all fun (a, b) => l[a.val]? != l[b.val]?).map fun l =>
    State.settled ⟨[.run w.prog], [], l, none⟩

theorem Prog.size_pos (p : Prog D) : 0 < p.size := by cases p <;> simp [Prog.size]

theorem quiet_lt {s t : State D} (h : quiet s = some t) : t.size < s.size := by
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

theorem settle_le (n : Nat) (s : State D) : (settle n s).size ≤ s.size := by
  induction n generalizing s with
  | zero => simp [settle]
  | succ n ih =>
    simp only [settle]; split
    · next t h => exact Nat.le_trans (ih t) (Nat.le_of_lt (quiet_lt h))
    · exact Nat.le_refl _

/-- Every position of a run is an event: no reached state has a move that is no event. -/
theorem quiet_settle (n : Nat) (s : State D) (h : s.size ≤ n) : quiet (settle n s) = none := by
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
theorem quiet_settled (s : State D) : quiet s.settled = none := quiet_settle _ _ (Nat.le_refl _)

theorem after_le (s : State D) (k : List (Frame D)) (a : D.Answer) :
    (after s k a).size ≤ (k.map Frame.size).sum := by
  simp only [after]
  refine Nat.le_trans (settle_le _ _) ?_
  simp only [State.size]; split <;> simp

theorem step_lt (ps : List (Pat D)) (s t : State D) (h : t ∈ LSys.targets (step ps) s) : t.size < s.size := by
  simp only [LSys.targets, step] at h
  split at h
  · next u hu => simp at h; subst h; exact quiet_lt hu
  · split at h
    · next a k hs =>
      simp at h; obtain ⟨r, _, rfl⟩ := h
      have := after_le s k ⟨a, r⟩; simp only [State.size, hs, List.map_cons, List.sum_cons, Frame.size, Prog.size]
      simp only [State.size] at this; omega
    · next n b c a k hs =>
      simp at h; obtain ⟨r, _, rfl⟩ := h
      have := after_le s k ⟨a, r⟩; simp only [State.size, hs, List.map_cons, List.sum_cons, Frame.size]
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

def stepFn (φ : Formula (Pat D)) : LSys.StepFn (Pat D) (State D) := let ps := atoms φ; fun s => (step ps s, ∅)

/-- Ask one property of one workflow. -/
def ask (w : Workflow) (φ : Formula (Pat w.decls)) : EmptinessResult (State w.decls × Nat) :=
  modelCheckFairRoutedOfStep φ w.start (stepFn φ) (fun _ => true)

def Workflow.IsRun (w : Workflow) (φ : Formula (Pat w.decls)) (ρ : Nat → LSys.Edge (Pat w.decls) (State w.decls)) : Prop :=
  (LSys.toSpec (fun s => (stepFn φ s).1) w.start (fun s => (stepFn φ s).2)).isRun ρ
def Holds (φ : Formula (Pat D)) (ρ : Nat → LSys.Edge (Pat D) (State D)) : Prop :=
  Formula.directSatisfies (LSys.valuation (fun s => (stepFn φ s).2) ρ) φ

theorem finite (w : Workflow) (φ : Formula (Pat w.decls)) :
    FiniteReach w.start (LSys.targets fun s => (stepFn φ s).1) :=
  finite_of_measure _ _ State.size fun s t h => step_lt (atoms φ) s t h

/-- "Satisfied" means that every run satisfies the property. -/
theorem ask_holds {w : Workflow} {φ : Formula (Pat w.decls)} {n : Nat} (h : ask w φ = .empty n) :
    ∀ ρ, w.IsRun φ ρ → Holds φ ρ :=
  modelCheckFairRoutedOfStep_empty_unsat φ _ _ _ (finite w φ) h

/-- A reported run is a run of the workflow, and it does not satisfy the property. -/
theorem ask_fails {w : Workflow} {φ : Formula (Pat w.decls)} {stem loop : List (State w.decls × Nat)}
    (h : ask w φ = .nonEmpty stem loop) :
    ∃ ρ, w.IsRun φ ρ ∧ ¬ Holds φ ρ ∧ (∀ n, (lassoAt stem loop.tail n).map Prod.fst = some (ρ n).1) :=
  modelCheckFairRoutedOfStep_nonEmpty_sat φ _ _ _ (fun _ _ _ _ _ => rfl) (fun _ => finite w φ) h

/-- Every position of a run is an event, so "next" in a property means the next event. -/
theorem start_quiet (w : Workflow) : ∀ s ∈ w.start, quiet s = none := by
  intro s h; simp only [Workflow.start, List.mem_map] at h
  obtain ⟨l, _, rfl⟩ := h; exact quiet_settled _
theorem step_quiet (ps : List (Pat D)) (s t : State D) (hs : quiet s = none)
    (h : t ∈ LSys.targets (step ps) s) : quiet t = none := by
  simp only [LSys.targets, step, hs] at h
  split at h <;> simp at h
  all_goals (obtain ⟨r, rfl⟩ := h; exact quiet_settled _)
end WorkflowTool
