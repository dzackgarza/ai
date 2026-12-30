module

public import Mathlib.Algebra.Order.Ring.Int
public import Mathlib.Algebra.Order.Group.Nat
public import Mathlib.Data.List.Nodup
public import Mathlib.Data.List.Sort
public import Mathlib.Data.List.Forall2
public import Mathlib.Algebra.Order.Monoid.WithTop

@[expose] public section

namespace Calibration
open List

/-- A missing value conveys no positive lower bound. -/
inductive Cost where
  | missing
  | partialCost (spent : Nat)
  | exact (total : Nat)
  deriving DecidableEq, Repr

abbrev Limit := WithTop Nat

def Cost.lo : Cost → Limit
  | .missing => 0
  | .partialCost n | .exact n => ↑n

def Cost.hi : Cost → Limit
  | .exact n => ↑n
  | _ => ⊤

theorem Cost.valid (c : Cost) : c.lo ≤ c.hi := by
  cases c <;> simp [lo, hi]

/-- Sum disjoint increments. Never infer a missing counter from a receipt. -/
def measure (closed covered : Bool) (parts : List (Option Nat)) : Cost :=
  let seen := parts.filterMap id
  if seen.isEmpty then .missing
  else if closed && covered && seen.length == parts.length then .exact seen.sum
  else .partialCost seen.sum

theorem exact_iff (closed covered : Bool) (xs : List (Option Nat)) (n : Nat) :
    measure closed covered xs = .exact n ↔
    (xs.filterMap id).isEmpty = false ∧ closed = true ∧ covered = true ∧
    (xs.filterMap id).length = xs.length ∧ (xs.filterMap id).sum = n := by
  simp only [measure]
  split <;> simp_all
  split <;> simp_all [and_assoc]

theorem unfinished_not_exact (xs : List (Option Nat)) (covered : Bool) (n : Nat) :
    measure false covered xs ≠ .exact n := by simp [exact_iff]

theorem accumulation (xs ys : List (Option Nat)) :
    ((xs ++ ys).filterMap id).sum =
      (xs.filterMap id).sum + (ys.filterMap id).sum := by simp

/-- Each actual increment dominates its recorded part. -/
theorem sum_le_actual {xs : List (Option Nat)} {ys : List Nat}
    (h : Forall₂ (fun x y => x.getD 0 ≤ y) xs ys) :
    (xs.filterMap id).sum ≤ ys.sum := by
  induction h with
  | nil => simp
  | @cons x y xs ys h _ ih =>
    cases x <;> simp_all <;> omega

theorem accumulated_lower_bound {xs : List (Option Nat)} {ys : List Nat}
    (h : Forall₂ (fun x y => x.getD 0 ≤ y) xs ys) (covered : Bool) :
    (measure false covered xs).lo ≤ (↑ys.sum : Limit) := by
  have hs := sum_le_actual h
  simp only [measure]
  split
  · exact WithTop.coe_le_coe.mpr (Nat.zero_le _)
  · exact WithTop.coe_le_coe.mpr hs

/-- Refuse the entire ledger when two parts claim the same source. -/
def uniqueIds (ids : List String) : Bool := decide ids.Nodup

theorem no_double_count {ids : List String} (h : uniqueIds ids = true) :
    ∀ key, ids.count key ≤ 1 := by
  have nd : ids.Nodup := of_decide_eq_true h
  exact nodup_iff_count_le_one.mp nd

inductive Comparison where
  | missing
  | shortfall (amount : Nat)
  | absoluteError (amount : Nat)
  deriving DecidableEq, Repr

def compareCost (prediction : Nat) : Cost → Comparison
  | .missing => .missing
  | .partialCost n => .shortfall (n - prediction)
  | .exact n => .absoluteError ((n - prediction) + (prediction - n))

theorem absolute_only_exact {c : Cost} {p error : Nat}
    (h : compareCost p c = .absoluteError error) : ∃ n, c = .exact n := by
  cases c <;> simp_all [compareCost]

theorem shortfall_sound {spent actual : Nat} (p : Nat) (h : spent ≤ actual) :
    spent - p ≤ (actual - p) + (p - actual) := by omega

theorem shortfall_sharp (spent p : Nat) :
    ∃ actual, spent ≤ actual ∧ (actual - p) + (p - actual) = spent - p := by
  exact ⟨max spent p, by omega, by omega⟩

section OrderStatistics
variable {α : Type} [LinearOrder α]

private theorem insert_step (x a : α) (l : List α) (h : (a :: l).Pairwise (· ≤ ·)) :
    orderedInsert (· ≤ ·) x (a :: l) =
      min x a :: orderedInsert (· ≤ ·) (max x a) l := by
  rw [orderedInsert_cons]
  split
  next hx =>
    rw [min_eq_left hx, max_eq_right hx]
    cases l with
    | nil => rw [orderedInsert_nil]
    | cons b bs =>
      rw [orderedInsert_cons, ite_eq_left ((pairwise_cons.mp h).1 b (by simp))]
  next hx =>
    rw [min_eq_right (le_of_not_ge hx), max_eq_left (le_of_not_ge hx)]

private theorem insert_mono {xs ys : List α} (h : Forall₂ (· ≤ ·) xs ys)
    (hx : xs.Pairwise (· ≤ ·)) (hy : ys.Pairwise (· ≤ ·))
    {a b : α} (hab : a ≤ b) :
    Forall₂ (· ≤ ·) (orderedInsert (· ≤ ·) a xs) (orderedInsert (· ≤ ·) b ys) := by
  induction h generalizing a b with
  | nil => rw [orderedInsert_nil, orderedInsert_nil]; exact .cons hab .nil
  | cons h _ ih =>
    rw [insert_step _ _ _ hx, insert_step _ _ _ hy]
    exact .cons (min_le_min hab h)
      (ih (pairwise_cons.mp hx).2 (pairwise_cons.mp hy).2 (max_le_max hab h))

theorem sort_mono {xs ys : List α} (h : Forall₂ (· ≤ ·) xs ys) :
    Forall₂ (· ≤ ·) (insertionSort (· ≤ ·) xs) (insertionSort (· ≤ ·) ys) := by
  induction h with
  | nil => rw [insertionSort_nil]; exact .nil
  | cons h _ ih =>
    rw [insertionSort_cons, insertionSort_cons]
    exact insert_mono ih (pairwise_insertionSort _ _) (pairwise_insertionSort _ _) h

end OrderStatistics

/-- Twice the median retains the half-unit in an even sample. -/
def median2 (xs : List Limit) : Limit :=
  let sorted := xs.insertionSort (· ≤ ·)
  let n := sorted.length
  sorted[(n - 1) / 2]?.getD ⊤ + sorted[n / 2]?.getD ⊤

private theorem index_mono {xs ys : List Limit} (h : Forall₂ (· ≤ ·) xs ys) (i : Nat) :
    xs[i]?.getD ⊤ ≤ ys[i]?.getD ⊤ := by
  have len := h.length_eq
  by_cases hi : i < xs.length
  · have hj : i < ys.length := by omega
    rw [getElem?_eq_getElem hi, getElem?_eq_getElem hj]
    exact h.get hi hj
  · rw [getElem?_eq_none (by omega), getElem?_eq_none (by omega)]

theorem median2_mono {xs ys : List Limit} (h : Forall₂ (· ≤ ·) xs ys) :
    median2 xs ≤ median2 ys := by
  have s := sort_mono h
  simp only [median2, s.length_eq]
  exact add_le_add (index_mono s _) (index_mono s _)

def bounds (xs : List Cost) : Limit × Limit :=
  (median2 (xs.map Cost.lo), median2 (xs.map Cost.hi))

/-- For every completion of every censored sample, both median endpoints are sound. -/
theorem median_bounds {xs : List Cost} {ys : List Limit}
    (h : Forall₂ (fun c n => c.lo ≤ n ∧ n ≤ c.hi) xs ys) :
    (bounds xs).1 ≤ median2 ys ∧ median2 ys ≤ (bounds xs).2 := by
  have both : Forall₂ (· ≤ ·) (xs.map Cost.lo) ys ∧ Forall₂ (· ≤ ·) ys (xs.map Cost.hi) := by
    induction h with
    | nil => exact ⟨.nil, .nil⟩
    | cons h _ ih => exact ⟨.cons h.1 ih.1, .cons h.2 ih.2⟩
  exact ⟨median2_mono both.1, median2_mono both.2⟩

theorem identified_median {xs : List Cost} {ys : List Limit}
    (h : Forall₂ (fun c n => c.lo ≤ n ∧ n ≤ c.hi) xs ys)
    (same : (bounds xs).1 = (bounds xs).2) : median2 ys = (bounds xs).1 := by
  obtain ⟨lo, hi⟩ := median_bounds h
  exact le_antisymm (hi.trans_eq same.symm) lo

def finite (v : Limit) : Option Nat := v

/-- Return an exact median only when the finite endpoints agree. -/
def point2 (xs : List Cost) : Option Nat :=
  if (bounds xs).1 = (bounds xs).2 then finite (bounds xs).1 else none

theorem point2_sound {xs : List Cost} {ys : List Limit} {m : Nat}
    (h : Forall₂ (fun c n => c.lo ≤ n ∧ n ≤ c.hi) xs ys)
    (found : point2 xs = some m) : median2 ys = ↑m := by
  unfold point2 at found
  split at found
  next same => exact (identified_median h same).trans found
  next => contradiction

theorem point2_all_censored (xs : List Cost)
    (h : ∀ c ∈ xs, c.hi = ⊤) : point2 xs = none := by
  have allTop : ∀ v ∈ (xs.map Cost.hi).insertionSort (· ≤ ·), v = ⊤ := by
    intro v hv
    rw [mem_insertionSort] at hv
    obtain ⟨c, hc, rfl⟩ := mem_map.mp hv
    exact h c hc
  have ith (i : Nat) : ((xs.map Cost.hi).insertionSort (· ≤ ·))[i]?.getD ⊤ = ⊤ := by
    cases e : ((xs.map Cost.hi).insertionSort (· ≤ ·))[i]? with
    | none => rfl
    | some v => exact allTop v (mem_of_getElem? e)
  have upper : (bounds xs).2 = ⊤ := by simp [bounds, median2, ith]
  unfold point2
  split
  next same => rw [same, upper]; rfl
  next => rfl

def Cost.twice : Cost → Cost
  | .missing => .missing
  | .partialCost n => .partialCost (2*n)
  | .exact n => .exact (2*n)

theorem paired_error_exact {c : Cost} {p e : Nat}
    (h : compareCost p c.twice = .absoluteError e) : ∃ n, c = .exact n := by
  cases c <;> simp_all [Cost.twice, compareCost]

/-- Exact outcomes pay absolute loss. For open tasks only an already
observable shortfall is charged. Missing observations carry no information. -/
def loss (p : Nat) : Cost → Int
  | .missing => 0
  | .partialCost n => ↑(n - p)
  | .exact n => ↑((n - p) + (p - n))

def slope (right : Bool) (p : Nat) : Cost → Int
  | .missing => 0
  | .partialCost n => if n < p ∨ (right = true ∧ n = p) then 0 else -1
  | .exact n => if n < p ∨ (right = true ∧ n = p) then 1 else -1

def totalLoss (xs : List Cost) (p : Nat) : Int := (xs.map (loss p)).sum

def gradient (xs : List Cost) (p : Nat) (right : Bool) : Int :=
  (xs.map (slope right p)).sum

private theorem support (r : Bool) (p q : Nat) (xs : List Cost) :
    totalLoss xs p + gradient xs p r * ((q : Int) - p) ≤ totalLoss xs q := by
  induction xs with
  | nil => simp [totalLoss, gradient]
  | cons c xs ih =>
    have one : loss p c + slope r p c * ((q : Int) - p) ≤ loss q c := by
      cases c <;> simp only [loss, slope] <;> try split
      all_goals simp
      all_goals omega
    simp only [totalLoss, gradient, map_cons, sum_cons, add_mul] at *
    omega

def stationary (xs : List Cost) (p : Nat) : Prop :=
  gradient xs p false ≤ 0 ∧ 0 ≤ gradient xs p true

instance (xs : List Cost) (p : Nat) : Decidable (stationary xs p) := by
  unfold stationary
  infer_instance

theorem stationary_minimizes {xs : List Cost} {p : Nat}
    (h : stationary xs p) (q : Nat) : totalLoss xs p ≤ totalLoss xs q := by
  rcases Nat.le_total p q with hq | hq
  · exact le_trans (le_add_of_nonneg_right (mul_nonneg h.2 (by omega))) (support true p q xs)
  · exact le_trans (le_add_of_nonneg_right (mul_nonneg_of_nonpos_of_nonpos h.1 (by omega)))
      (support false p q xs)

/-- Start with slope -1 per observation. At its recorded value an
exact outcome raises the slope by two and a lower bound raises it by
one. Take the midpoint of the minimizing interval, rounded up. -/
def candidate (xs : List Cost) : Option Nat := do
  let knots := xs.flatMap fun c => match c with
    | .missing => []
    | .partialCost n => [n]
    | .exact n => [n, n]
  let n := xs.countP (· != .missing)
  let sorted := knots.insertionSort (· ≤ ·)
  let a ← sorted[n - 1]?
  let b ← sorted[n]?
  return (a + b + 1) / 2

def fit (xs : List Cost) : Option Nat :=
  match candidate xs with
  | some p => if stationary xs p then some p else none
  | none => none

theorem fit_optimal {xs : List Cost} {p : Nat} (h : fit xs = some p) (q : Nat) :
    totalLoss xs p ≤ totalLoss xs q := by
  unfold fit at h
  split at h
  · split at h
    next hs =>
      cases h
      exact stationary_minimizes hs q
    next => contradiction
  · contradiction

end Calibration
