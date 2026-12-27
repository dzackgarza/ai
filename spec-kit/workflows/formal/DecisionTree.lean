inductive DecisionTree (Q : Type u) (A : Type v) where
  | leaf (value : A)
  | ask (question : Q) (yes no : DecisionTree Q A)
  deriving Repr, DecidableEq

namespace DecisionTree

variable {Q : Type u} {A : Type v} {B : Type w}

inductive Trace (Q : Type u) (A : Type v) where
  | done (value : A)
  | step (question : Q) (answer : Bool) (next : Trace Q A)
  deriving Repr, DecidableEq

def Trace.result : Trace Q A → A
  | .done a => a
  | .step _ _ rest => rest.result

def run (t : DecisionTree Q A) (read : Q → Bool) : Trace Q A :=
  match t with
  | .leaf a => .done a
  | .ask q yes no =>
    if read q then .step q true (yes.run read) else .step q false (no.run read)

def eval (t : DecisionTree Q A) (read : Q → Bool) : A :=
  (t.run read).result

@[simp] theorem eval_leaf (a : A) (read : Q → Bool) :
    (leaf a).eval read = a := rfl

@[simp] theorem eval_ask (q : Q) (yes no : DecisionTree Q A) (read : Q → Bool) :
    (ask q yes no).eval read = if read q then yes.eval read else no.eval read := by
  cases h : read q <;> simp [eval, run, h, Trace.result]

def bind (t : DecisionTree Q A) (next : A → DecisionTree Q B) : DecisionTree Q B :=
  match t with
  | .leaf a => next a
  | .ask q yes no => .ask q (yes.bind next) (no.bind next)

@[simp] theorem eval_bind (t : DecisionTree Q A) (next : A → DecisionTree Q B) (read : Q → Bool) :
    (t.bind next).eval read = (next (t.eval read)).eval read := by
  induction t with
  | leaf => rfl
  | ask q yes no iy ino => cases h : read q <;> simp [bind, h, iy, ino]

def paths : DecisionTree Q A → List (Trace Q A)
  | .leaf a => [.done a]
  | .ask q yes no =>
    yes.paths.map (.step q true) ++ no.paths.map (.step q false)

def Trace.agrees (read : Q → Bool) : Trace Q A → Bool
  | .done _ => true
  | .step q b rest => (read q == b) && rest.agrees read

theorem path_iff (t : DecisionTree Q A) (read : Q → Bool) (p : Trace Q A) :
    p ∈ t.paths ∧ p.agrees read = true ↔ p = t.run read := by
  induction t generalizing p with
  | leaf a =>
    simp only [paths, List.mem_singleton, run]
    exact ⟨And.left, fun h => ⟨h, h.symm ▸ rfl⟩⟩
  | ask q yes no iy ino =>
    simp only [paths, List.mem_append, List.mem_map, run]
    constructor
    · rintro ⟨(⟨p, mem, rfl⟩ | ⟨p, mem, rfl⟩), ok⟩
      · simp only [Trace.agrees, Bool.and_eq_true, beq_iff_eq] at ok
        simp [ok.1, (iy p).mp ⟨mem, ok.2⟩]
      · simp only [Trace.agrees, Bool.and_eq_true, beq_iff_eq] at ok
        simp [ok.1, (ino p).mp ⟨mem, ok.2⟩]
    · rintro rfl
      cases h : read q with
      | true =>
        obtain ⟨mem, ok⟩ := (iy _).mpr rfl
        exact ⟨.inl ⟨_, mem, rfl⟩, by simp [Trace.agrees, h, ok]⟩
      | false =>
        obtain ⟨mem, ok⟩ := (ino _).mpr rfl
        exact ⟨.inr ⟨_, mem, rfl⟩, by simp [Trace.agrees, h, ok]⟩

theorem unique_path (t : DecisionTree Q A) (read : Q → Bool) :
    ∃ p, (p ∈ t.paths ∧ p.agrees read = true) ∧
      ∀ other, other ∈ t.paths ∧ other.agrees read = true → other = p :=
  ⟨t.run read, (path_iff _ _ _).mpr rfl, fun p h => (path_iff _ _ p).mp h⟩

variable [DecidableEq Q]

def Trace.lookup (q : Q) : Trace Q A → Option Bool
  | .done _ => none
  | .step k b rest => if k = q then some b else rest.lookup q

def Trace.witness (p : Trace Q A) (q : Q) : Bool := (p.lookup q).getD false

theorem Trace.lookup_agrees {p : Trace Q A} {read : Q → Bool} (h : p.agrees read)
    {q : Q} {b : Bool} (found : p.lookup q = some b) : read q = b := by
  induction p with
  | done => contradiction
  | step k v rest ih =>
    simp only [Trace.agrees, Bool.and_eq_true, beq_iff_eq] at h
    by_cases same : k = q
    · subst k
      simp [lookup] at found
      exact h.1.trans found
    · exact ih h.2 (by simpa [lookup, same] using found)

theorem Trace.agrees_of_lookup {p : Trace Q A} {read other : Q → Bool}
    (h : p.agrees read) (copy : ∀ q b, p.lookup q = some b → other q = b) :
    p.agrees other := by
  induction p with
  | done => rfl
  | step k v rest ih =>
    simp only [Trace.agrees, Bool.and_eq_true, beq_iff_eq] at h ⊢
    have head := copy k v (by simp [lookup])
    refine ⟨head, ih h.2 ?_⟩
    intro q b found
    by_cases same : k = q
    · subst k
      exact (head.trans h.1.symm).trans (lookup_agrees h.2 found)
    · exact copy q b (by simp [lookup, same, found])

def reachable (t : DecisionTree Q A) : List (Trace Q A) :=
  t.paths.filter fun p => p.agrees p.witness

def unreachable (t : DecisionTree Q A) : List (Trace Q A) :=
  t.paths.filter fun p => !p.agrees p.witness

theorem reachable_iff (t : DecisionTree Q A) (p : Trace Q A) :
    p ∈ t.reachable ↔ ∃ read, t.run read = p := by
  rw [reachable, List.mem_filter]
  constructor
  · exact fun h => ⟨p.witness, ((path_iff _ _ _).mp h).symm⟩
  · rintro ⟨read, rfl⟩
    obtain ⟨mem, ok⟩ := (path_iff t read _).mpr rfl
    exact ⟨mem, Trace.agrees_of_lookup ok (by intro q b h; simp [Trace.witness, h])⟩

theorem unreachable_iff (t : DecisionTree Q A) (p : Trace Q A) :
    p ∈ t.unreachable ↔ p ∈ t.paths ∧ ∀ read, t.run read ≠ p := by
  rw [show (∀ read, t.run read ≠ p) ↔ ¬p ∈ t.reachable by simp [reachable_iff]]
  by_cases h : p ∈ t.paths <;> simp [unreachable, reachable, h]

def counterexample (t : DecisionTree Q A) (property : Trace Q A → Bool) : Option (Trace Q A) :=
  t.reachable.find? fun p => !property p

theorem verified_iff (t : DecisionTree Q A) (property : Trace Q A → Bool) :
    t.counterexample property = none ↔ ∀ read, property (t.run read) = true := by
  simp [counterexample, List.find?_eq_none, reachable_iff]

theorem replay_failure {t : DecisionTree Q A} {property : Trace Q A → Bool} {p : Trace Q A}
    (h : t.counterexample property = some p) :
    t.run p.witness = p ∧ property (t.run p.witness) = false := by
  have mem : p ∈ t.reachable := List.mem_of_find?_eq_some h
  unfold reachable at mem
  have checked := List.mem_filter.mp mem
  have replay := ((path_iff t p.witness p).mp checked).symm
  unfold counterexample at h
  have failed := List.find?_some h
  exact ⟨replay, by simpa [replay] using failed⟩

end DecisionTree
