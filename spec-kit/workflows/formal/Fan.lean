import Progress

namespace OpenMath.Fan

inductive Slot where
  | pending (s : State)
  | running (s : State)
  | settled (out : Env)

def Slot.current : Slot → State
  | .pending s | .running s => s
  | .settled out => ⟨[],out⟩

def Slot.cost : Slot → Nat
  | .pending s => weight s.stack + 2
  | .running s => weight s.stack + 1
  | .settled _ => 0

def cost (xs : List Slot) := (xs.map Slot.cost).sum

def occupied : Nat → List Slot → List Nat
  | _, [] => []
  | i, .running _ :: tail => i :: occupied (i+1) tail
  | i, _ :: tail => occupied (i+1) tail

def busy : List Slot → Nat
  | [] => 0
  | .running _ :: tail => busy tail + 1
  | _ :: tail => busy tail

theorem unique (i : Nat) (xs : List Slot) :
    (occupied i xs).Nodup ∧ (occupied i xs).length = busy xs ∧
    ∀ n ∈ occupied i xs, i ≤ n ∧ n < i + xs.length := by
  induction xs generalizing i with
  | nil => simp [occupied,busy]
  | cons x xs ih =>
    obtain ⟨nodup, size, limits⟩ := ih (i+1)
    have absent : i ∉ occupied (i+1) xs := by
      intro h
      have := limits i h
      omega
    cases x <;> simp [occupied,busy,nodup,size,absent] <;> grind

inductive Change : List Slot → List Slot → Prop where
  | launch : Change (.pending s :: rest) (.running s :: rest)
  | advance : Step s t → Change (.running s :: rest) (.running t :: rest)
  | settle : Change (.running ⟨[],out⟩ :: rest) (.settled out :: rest)
  | later : Change xs ys → Change (x :: xs) (x :: ys)

theorem lowers {xs ys} (h : Change xs ys) : cost ys < cost xs := by
  induction h with
  | advance step =>
    have := decrease step
    simp [cost, Slot.cost]
    omega
  | later _ ih => simp [cost] at ih ⊢; exact ih
  | _ => simp [cost, Slot.cost, weight]

inductive Batch where
  | active (slots : List Slot)
  | joined (outputs : List Env)

def beginBatch (jobs : List State) : Batch := .active (jobs.map Slot.pending)

def launch (child : Code) (inputs : List Env) :=
  beginBatch (inputs.map fun env => ⟨[.run child],env⟩)

def Batch.slots : Batch → List Slot
  | .active xs => xs
  | .joined results => results.map Slot.settled

def rank : Batch → Nat
  | .active xs => cost xs + 1
  | .joined _ => 0

inductive Move (cap : Nat) : Batch → Batch → Prop where
  | change : Change xs ys → busy ys ≤ cap → Move cap (.active xs) (.active ys)
  | join : Move cap (.active (results.map Slot.settled)) (.joined results)

theorem decreases {cap a b} (h : Move cap a b) : rank b < rank a := by
  cases h with
  | join => simp [rank]
  | change step _ => exact Nat.succ_lt_succ (lowers step)

theorem termination (cap : Nat) : WellFounded (fun b a => Move cap a b) :=
  Subrelation.wf (fun h => decreases h) (measure rank).wf

private theorem advance_running (xs : List Slot) (h : busy xs ≠ 0) :
    ∃ ys, Change xs ys ∧ busy ys ≤ busy xs := by
  induction xs with
  | nil => contradiction
  | cons x tail ih =>
    cases x with
    | running s =>
      by_cases done : s.stack = []
      · obtain ⟨stack,env⟩ := s
        change stack = [] at done
        subst stack
        exact ⟨_, .settle, by simp [busy]⟩
      · obtain ⟨t,step⟩ := no_deadlock s done
        exact ⟨_, .advance step, Nat.le_refl _⟩
    | pending | settled =>
      obtain ⟨ys,act,bound⟩ := ih h
      exact ⟨_, .later act, bound⟩

private theorem launch_or_join (xs : List Slot) (empty : busy xs = 0) :
    (∃ ys, Change xs ys ∧ busy ys = 1) ∨ (∃ results : List Env, xs = results.map Slot.settled) := by
  induction xs with
  | nil => exact .inr ⟨[], rfl⟩
  | cons x tail ih =>
    cases x with
    | running => simp [busy] at empty
    | pending => exact .inl ⟨_, .launch, congrArg (· + 1) empty⟩
    | settled out =>
      rcases ih empty with ⟨ys,act,bound⟩|⟨v,rfl⟩
      · exact .inl ⟨_,.later act,bound⟩
      · exact .inr ⟨out :: v,rfl⟩

theorem progress {cap : Nat} (positive : 0 < cap) (xs : List Slot) (bound : busy xs ≤ cap) :
    ∃ t, Move cap (.active xs) t := by
  by_cases empty : busy xs = 0
  · rcases launch_or_join xs empty with ⟨ys,act,one⟩|⟨_,rfl⟩
    · exact ⟨_, .change act (one ▸ positive)⟩
    · exact ⟨_, .join⟩
  · obtain ⟨ys,act,more⟩ := advance_running xs empty
    exact ⟨_, .change act (Nat.le_trans more bound)⟩

inductive Trace (cap : Nat) : Batch → Batch → Prop where
  | refl : Trace cap a a
  | cons : Move cap a b → Trace cap b c → Trace cap a c

inductive Aligned : List State → List Slot → Prop where
  | nil : Aligned [] []
  | cons : Path start slot.current → Aligned jobs rest → Aligned (start :: jobs) (slot :: rest)

theorem Aligned.atIndex {jobs slots} (h : Aligned jobs slots) :
    jobs.length = slots.length ∧
    ∀ (i : Nat) (job : State), jobs[i]? = some job → ∃ slot : Slot, slots[i]? = some slot ∧ Path job slot.current := by
  induction h with
  | nil => simp
  | cons path _ ih =>
    refine ⟨congrArg Nat.succ ih.1, ?_⟩
    intro i job found
    cases i with
    | zero =>
      simp at found
      subst job
      exact ⟨_, rfl, path⟩
    | succ i => exact ih.2 i job found

private theorem append_step {a b c} (h : Path a b) (step : Step b c) : Path a c := by
  induction h with
  | refl => exact .head step .refl
  | head edge _ ih => exact .head edge (ih step)

private theorem aligned_change {xs ys jobs} (h : Change xs ys) (initial : Aligned jobs xs) :
    Aligned jobs ys := by
  induction h generalizing jobs with
  | advance edge =>
    cases initial with
    | cons path tail => exact .cons (append_step path edge) tail
  | later _ ih =>
    cases initial with
    | cons path tail => exact .cons path (ih tail)
  | launch | settle =>
    cases initial with
    | cons path tail => exact .cons path tail

theorem capacity {cap a b} (h : Move cap a b) : busy b.slots ≤ cap := by
  cases h with
  | change _ bound => exact bound
  | @join results =>
    change busy (results.map Slot.settled) ≤ cap
    induction results with
    | nil => exact Nat.zero_le _
    | cons _ _ ih => exact ih

theorem preserve {cap a b jobs} (h : Trace cap a b)
    (aligned : Aligned jobs a.slots) (bound : busy a.slots ≤ cap) :
    Aligned jobs b.slots ∧ busy b.slots ≤ cap := by
  induction h with
  | refl => exact ⟨aligned, bound⟩
  | cons edge _ ih =>
    refine ih ?_ (capacity edge)
    cases edge with
    | join => exact aligned
    | change step _ => exact aligned_change step aligned

theorem safe {cap jobs b} (h : Trace cap (beginBatch jobs) b) :
    Aligned jobs b.slots ∧ (occupied 0 b.slots).Nodup ∧ (occupied 0 b.slots).length ≤ cap := by
  have init (jobs) : Aligned jobs (beginBatch jobs).slots ∧ busy (beginBatch jobs).slots ≤ cap := by
    induction jobs with
    | nil => exact ⟨.nil, Nat.zero_le _⟩
    | cons _ _ ih => exact ⟨.cons .refl ih.1, ih.2⟩
  obtain ⟨aligned, bound⟩ := preserve h (init jobs).1 (init jobs).2
  obtain ⟨nodup, size, _⟩ := unique 0 b.slots
  exact ⟨aligned, nodup, by rw [size]; exact bound⟩

theorem results_complete {cap jobs results} (h : Trace cap (beginBatch jobs) (.joined results)) :
    jobs.length = results.length ∧
    ∀ (i : Nat) (job : State), jobs[i]? = some job → ∃ out, results[i]? = some out ∧ Path job ⟨[], out⟩ := by
  obtain ⟨len, each⟩ := (safe h).1.atIndex
  refine ⟨by simpa [Batch.slots] using len, ?_⟩
  intro i job atJob
  obtain ⟨slot, atSlot,path⟩ := each i job atJob
  simp only [Batch.slots, List.getElem?_map] at atSlot
  obtain ⟨out,found,rfl⟩ := Option.map_eq_some_iff.mp atSlot
  exact ⟨out,found,path⟩

theorem completes {cap} (positive : 0 < cap) (a : Batch) (bound : busy a.slots ≤ cap) :
    ∃ results, Trace cap a (.joined results) := by
  induction a using (termination cap).induction with
  | h a ih =>
    cases a with
    | joined results => exact ⟨_,.refl⟩
    | active xs =>
      obtain ⟨b,edge⟩ := progress positive xs bound
      obtain ⟨results,rest⟩ := ih b edge (capacity edge)
      exact ⟨results,.cons edge rest⟩

def Behavior (cap : Nat) (r : Nat → Batch) :=
  ∀ i, Move cap (r i) (r (i+1)) ∨ r i = r (i+1)

def Fair (cap : Nat) (r : Nat → Batch) :=
  ∀ i, (∃ b, Move cap (r i) b) → ∃ j ≥ i, r j ≠ r (j+1)

theorem eventual {cap : Nat} (positive : 0 < cap) (r : Nat → Batch)
    (init : busy (r 0).slots ≤ cap) (valid : Behavior cap r) (fair : Fair cap r) :
    ∃ i results, r i = .joined results := by
  have within_capacity (i : Nat) : busy (r i).slots ≤ cap := by
    induction i with
    | zero => exact init
    | succ i ih =>
      rcases valid i with edge|same
      · exact capacity edge
      · rwa [← same]
  have mono (i j : Nat) (le : i ≤ j) : rank (r j) ≤ rank (r i) := by
    induction le with
    | refl => exact Nat.le_refl _
    | @step j _ ih =>
      rcases valid j with edge|same
      · exact Nat.le_trans (Nat.le_of_lt (decreases edge)) ih
      · rwa [← same]
  suffices ∀ n i, rank (r i) ≤ n → ∃ k results, r k = .joined results from
    this _ 0 (Nat.le_refl _)
  intro n
  induction n using Nat.strongRecOn with
  | ind n ih =>
    intro i bound
    cases state : r i with
    | joined results => exact ⟨i, results, state⟩
    | active xs =>
      have room := within_capacity i
      rw [state] at room
      obtain ⟨j,le,ne⟩ := fair i (by rw [state]; exact progress positive xs room)
      have smaller := decreases ((valid j).resolve_right ne)
      exact ih _ (Nat.lt_of_lt_of_le smaller (Nat.le_trans (mono i j le) bound)) (j+1) (Nat.le_refl _)

theorem barrier {cap a results} (edge : Move cap a (.joined results)) :
    a = .active (results.map Slot.settled) := by cases edge; rfl

structure Correct (cap : Nat) : Prop where
  positive : 0 < cap
  deadlockFree : ∀ xs, busy xs ≤ cap → ∃ t, Move cap (.active xs) t
  barrier : ∀ {a results}, Move cap a (.joined results) → a = .active (results.map Slot.settled)
  eventual : ∀ r : Nat → Batch, busy (r 0).slots ≤ cap → Behavior cap r → Fair cap r →
    ∃ i results, r i = .joined results
  terminating : WellFounded (fun b a => Move cap a b)
  completion : ∀ a : Batch, busy a.slots ≤ cap → ∃ results, Trace cap a (.joined results)
  invariant : ∀ {jobs b}, Trace cap (beginBatch jobs) b →
    Aligned jobs b.slots ∧ (occupied 0 b.slots).Nodup ∧ (occupied 0 b.slots).length ≤ cap
  joined : ∀ {jobs results}, Trace cap (beginBatch jobs) (.joined results) →
    jobs.length = results.length ∧
    ∀ (i : Nat) (job : State), jobs[i]? = some job → ∃ out, results[i]? = some out ∧ Path job ⟨[],out⟩

theorem correct {cap : Nat} (h : 0 < cap) : Correct cap :=
  ⟨h, progress h, fun edge => barrier edge, eventual h, termination cap, completes h,
   fun edge => safe edge, fun edge => results_complete edge⟩

theorem zero_deadlock (child : State) : ¬∃ t, Move 0 (beginBatch [child]) t := by
  generalize eq : beginBatch [child] = a
  rintro ⟨t, h⟩
  cases h with
  | change step bound =>
    simp only [beginBatch,List.map,Batch.active.injEq] at eq
    rw [← eq] at step
    cases step with
    | launch => simp [busy] at bound
    | later next => cases next
  | @join results => cases results <;> simp [beginBatch] at eq

theorem correct_iff (cap : Nat) : Correct cap ↔ 0 < cap := ⟨Correct.positive, correct⟩

end OpenMath.Fan
