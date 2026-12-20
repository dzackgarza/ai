import Management
import Joins

namespace OpenMath.Fleet

open Management Execution

variable {ι : Type}

abbrev Family (ι : Type) := ι → Session
abbrev Waits (ι : Type) := ι → ι → Prop

def Bound (links : List Join) (s : Family ι) (waits : Waits ι) :=
  ∀ i j, waits i j → Depends links (s j).key.workflow (s i).key.workflow ∧
    (s j).cursor.current.stack ≠ []

def Ready (s : Family ι) (waits : Waits ι) (i : ι) :=
  (∀ j, ¬ waits i j) ∧ ∃ qs t, qs.length ≤ 3 ∧ applyAll (s i) qs = some t ∧
    weight t.cursor.current.stack < weight (s i).cursor.current.stack

def Finished (s : Family ι) := ∀ i, (s i).cursor.current.stack = []

theorem enabled {links : List Join} (wf : WellFounded (Depends links))
    {s : Family ι} {waits : Waits ι} (stable : ∀ i, Stable (s i))
    (bound : Bound links s waits) (unfinished : ¬ Finished s)
    (actor evidence : String) (available : supplied actor) (resolved : supplied evidence) :
    ∃ i, Ready s waits i := by
  have openRun : ∃ i, (s i).cursor.current.stack ≠ [] := by
    exact Classical.byContradiction fun h =>
      unfinished (fun i => Classical.byContradiction fun hi => h ⟨i,hi⟩)
  obtain ⟨i,noChild,target,step,_⟩ := tree_progress wf
    (fun j => (s j).key.workflow) (fun j => (s j).cursor.current) waits bound openRun
  have unfinishedAt : (s i).cursor.current.stack ≠ [] := by
    intro done
    have h := decrease step
    simp [done, weight] at h
  exact ⟨i,noChild,managed_progress (stable i) unfinishedAt actor evidence available resolved⟩

def Moves (q : Request) : Prop := ∃ o result, q.operation = .record (.move o result)

def Commit (s t : Family ι) (waits : Waits ι) (i : ι) (q : Request) :=
  submit (s i) q = some (t i) ∧ (∀ j, i ≠ j → s j = t j) ∧
    (Moves q → ∀ j, ¬ waits i j)

def Interleaved (s t : Family ι) (waits : Waits ι) :=
  s = t ∨ ∃ i q, Commit s t waits i q

def Serviced (s t : Family ι) (waits : Waits ι) :=
  ∃ i q, Commit s t waits i q ∧ Moves q

def Fair (r : Nat → Family ι) (waits : Nat → Waits ι) :=
  TLA.Continuously (fun n => ∃ i, Ready (r n) (waits n) i) →
  TLA.Infinitely (fun n => Serviced (r n) (r (n+1)) (waits n))

theorem histories {r : Nat → Family ι} {waits : Nat → Waits ι}
    (valid : ∀ n, Interleaved (r n) (r (n+1)) (waits n)) (n : Nat) (i : ι) :
    ∃ qs, applyAll (r 0 i) qs = some (r n i) := by
  induction n with
  | zero => exact ⟨[],rfl⟩
  | succ n ih =>
    obtain ⟨qs,h⟩ := ih
    rcases valid n with same | ⟨j,q,taken,other,_⟩
    · exact ⟨qs,by rw [← same]; exact h⟩
    by_cases eq : j = i
    · subst j
      have append (s : Session) (xs : List Request) :
          applyAll s (xs ++ [q]) = (applyAll s xs).bind fun t => submit t q := by
        induction xs generalizing s with
        | nil => simp [applyAll]
        | cons p ps ih => cases hs : submit s p <;> simp [applyAll,hs,ih]
      exact ⟨qs ++ [q],by rw [append,h]; exact taken⟩
    · exact ⟨qs, by rw [← other i eq]; exact h⟩

def rank (indices : List ι) (s : Family ι) :=
  (indices.map fun i => weight (s i).cursor.current.stack).sum

theorem nonincrease {s t : Family ι} {waits : Waits ι} (next : Interleaved s t waits)
    (indices : List ι) : rank indices t ≤ rank indices s := by
  have localBound (j : ι) : weight (t j).cursor.current.stack ≤ weight (s j).cursor.current.stack := by
    rcases next with same | ⟨i,q,taken,other,_⟩
    · rw [same]; exact Nat.le_refl _
    by_cases eq : i = j
    · subst i
      obtain ⟨rs,_,h⟩ := step_projects taken
      exact Nat.le_trans (Nat.le_add_left _ _) (replay_bound h)
    · rw [other j eq]; exact Nat.le_refl _
  induction indices with
  | nil => exact Nat.le_refl _
  | cons i rest ih =>
    simp only [rank,List.map_cons,List.sum_cons]
    exact Nat.add_le_add (localBound i) ih

theorem decrease_on_service {s t : Family ι} {waits : Waits ι} (took : Serviced s t waits)
    {indices : List ι} (covers : ∀ i, i ∈ indices) : rank indices t < rank indices s := by
  obtain ⟨i,q,commit,o,result,moved⟩ := took
  have strict : weight (t i).cursor.current.stack < weight (s i).cursor.current.stack := by
    obtain ⟨rs,filter,path⟩ := step_projects commit.1
    have mem : Receipt.move o result ∈ rs.filter visible := by simp [filter,moved,event]
    have pos : 0 < rs.countP Receipt.advances :=
      List.countP_pos_iff.mpr ⟨_, (List.mem_filter.mp mem).1, rfl⟩
    have bound := replay_bound path
    omega
  have weak : Interleaved s t waits := .inr ⟨i,q,commit⟩
  have member := covers i
  clear covers
  induction indices with
  | nil => contradiction
  | cons j rest ih =>
    simp only [rank,List.map_cons,List.sum_cons]
    by_cases same : i = j
    · subst j; exact Nat.add_lt_add_of_lt_of_le strict (nonincrease weak rest)
    · rw [commit.2.1 j same]
      exact Nat.add_lt_add_of_le_of_lt (Nat.le_refl _) (ih (by simpa [same] using member))

theorem live {links : List Join} (wf : WellFounded (Depends links))
    {indices : List ι} (covers : ∀ i, i ∈ indices)
    {r : Nat → Family ι} {waits : Nat → Waits ι}
    (initial : ∀ i, Stable (r 0 i)) (bound : ∀ n, Bound links (r n) (waits n))
    (valid : ∀ n, Interleaved (r n) (r (n+1)) (waits n))
    (fair : Fair r waits) (actor evidence : String)
    (available : supplied actor) (resolved : supplied evidence) :
    ∃ n, Finished (r n) := by
  apply Classical.byContradiction
  intro never
  have always : TLA.Continuously (fun n => ∃ i, Ready (r n) (waits n) i) := by
    refine ⟨0, fun n _ => ?_⟩
    have stable (i : ι) : Stable (r n i) := by
      obtain ⟨qs,h⟩ := histories valid n i
      exact stable_history (initial i) h
    exact enabled wf stable (bound n) (fun h => never ⟨n,h⟩) actor evidence available resolved
  have monotone (i j : Nat) (h : i ≤ j) : rank indices (r j) ≤ rank indices (r i) := by
    induction h with
    | refl => exact Nat.le_refl _
    | step _ ih => exact Nat.le_trans (nonincrease (valid _) _) ih
  suffices ∀ k i, rank indices (r i) ≤ k → False from this _ 0 (Nat.le_refl _)
  intro k
  induction k using Nat.strongRecOn with
  | ind k ih =>
    intro i hi
    obtain ⟨j,hj,taken⟩ := fair always i
    exact ih _ (Nat.lt_of_lt_of_le (decrease_on_service taken covers)
      (Nat.le_trans (monotone i j hj) hi)) (j+1) (Nat.le_refl _)

end OpenMath.Fleet
