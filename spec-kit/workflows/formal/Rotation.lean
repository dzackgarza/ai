import Fleet

namespace OpenMath.Rotation

inductive Entry where
  | absent | waiting | offered
  deriving DecidableEq, Repr

inductive Rule where
  | reset | increment

def rule : Entry → Rule
  | .waiting => .increment
  | .offered | .absent => .reset

def Rule.apply (previous : Nat) : Rule → Nat
  | .reset => 0
  | .increment => previous + 1

def update (previous : Nat) (e : Entry) := (rule e).apply previous

def Rule.python : Rule → String
  | .reset => "0"
  | .increment => "ages.get(key, 0) + 1"

def offers : List (String × String) :=
  [("send","chat"), ("recover","chat"), ("start","chat"), ("new","command")]

def offered (kind : String) (present : String → Bool) : Bool :=
  offers.any fun (k,f) => k == kind && present f

def python : String :=
  let test := String.intercalate " or\n            " <| offers.map fun (k,f) =>
    "decision[\"kind\"] == " ++ reprStr k ++ " and decision.get(" ++ reprStr f ++ ")"
  String.intercalate "\n" [
    "def next_ages(ages: dict[str, int], decisions: dict) -> dict[str, int]:",
    "    return {",
    "        key: " ++ (rule .offered).python ++ " if (",
    "            " ++ test,
    "        ) else " ++ (rule .waiting).python,
    "        for key, decision in decisions.items()",
    "    }", "", "",
    "ARRIVAL_AGE = " ++ (rule .absent).python, ""]

variable {ι : Type}

abbrev History (ι : Type) := Nat → ι → Entry

def age (history : History ι) (i : ι) : Nat → Nat
  | 0 => 0
  | n+1 => update (age history i n) (history n i)

def Opportunity (h : History ι) (i : ι) (n : Nat) :=
  ∃ j, h n j = .offered ∧ age h i n ≤ age h j n

def FiniteRound (h : History ι) :=
  ∀ n, ∃ keys : List ι, ∀ i, h n i ≠ .absent → i ∈ keys

def oldAge (h : History ι) (i : ι) : Nat → Nat
  | 0 => 0
  | n+1 => if h n i = .offered then 0 else oldAge h i n + 1

def arrivals : History Nat := fun t i =>
  if i = t then .offered else if i = 0 then .waiting else .absent

theorem old_starvation (n : Nat) :
    arrivals (n+1) 0 = .waiting ∧ arrivals (n+1) (n+1) = .offered ∧
    oldAge arrivals 0 (n+1) < oldAge arrivals (n+1) (n+1) := by
  have fresh (m k : Nat) (h : k ≤ m) : oldAge arrivals m k = k := by
    induction k with
    | zero => rfl
    | succ k ih =>
      have prior : arrivals k m ≠ .offered := by
        simp [arrivals, show m ≠ k by omega, show m ≠ 0 by omega]
      simp [oldAge,prior,ih (by omega)]
  have existing (m : Nat) : oldAge arrivals 0 (m+1) = m := by
    induction m with
    | zero => rfl
    | succ m ih =>
      rw [oldAge,ih]
      simp [arrivals]
  rw [existing,fresh _ _ (Nat.le_refl _)]
  simp [arrivals]

theorem arrival_cannot_overtake (n : Nat) :
    age arrivals (n+2) (n+2) < age arrivals 0 (n+2) := by
  simp only [age]
  simp [arrivals,update,rule,Rule.apply]

theorem waited {h : History ι} {i : ι} {m n : Nat} (earlier : m < n)
    (long : n - m ≤ age h i n) : h m i = .waiting := by
  induction n with
  | zero => omega
  | succ n ih =>
    rw [age] at long
    cases e : h n i <;> simp only [e,update,rule,Rule.apply] at long
    · omega
    · by_cases eq : m = n
      · exact eq.symm ▸ e
      · exact ih (by omega) (by omega)
    · omega

theorem accumulates {h : History ι} {i : ι} {m n : Nat} (le : m ≤ n)
    (pending : ∀ k ≥ m, h k i = .waiting) : n - m ≤ age h i n := by
  induction le with
  | refl => simp
  | @step k hk ih =>
    rw [age, pending k hk, update, rule, Rule.apply]
    omega

theorem recurring {h : History ι} (finite : FiniteRound h) (i : ι)
    (present : TLA.Continuously (fun n => h n i ≠ .absent))
    (capacity : TLA.Infinitely (Opportunity h i)) :
    TLA.Infinitely (fun n => h n i = .offered) := by
  classical
  obtain ⟨start,always⟩ := present
  intro since
  apply Classical.byContradiction
  intro never
  let first := max start since
  have pending (n : Nat) (hn : n ≥ first) : h n i = .waiting := by
    have seen := always n (by omega)
    have lost : h n i ≠ .offered := fun e => never ⟨n,by omega,e⟩
    cases e : h n i <;> simp_all
  obtain ⟨keys,all⟩ := finite first
  let ahead := fun (n : Nat) (j : ι) => h n j = .offered ∧ age h i n ≤ age h j n
  have earlier (n : Nat) (hn : first ≤ n) (j : ι) (win : ahead n j) :
      ∀ t ≥ first, t < n → h t j = .waiting := by
    intro t ht lt
    have high := Nat.le_trans (accumulates hn pending) win.2
    exact waited lt (by omega)
  have inside (n : Nat) (hn : first < n) (j : ι) (win : ahead n j) : j ∈ keys :=
    all j (by rw [earlier n (by omega) j win first (by omega) hn]; decide)
  suffices ∀ k : Nat, ∀ pool : List ι, pool.length ≤ k → ∀ a > first,
      (∀ n ≥ a, ∀ j, ahead n j → j ∈ pool) → False from
    this _ keys (Nat.le_refl _) (first+1) (by omega)
      (fun n hn j win => inside n (by omega) j win)
  intro k
  induction k using Nat.strongRecOn with
  | ind k ih =>
    intro pool length a ha subset
    obtain ⟨n,hn,j,wins⟩ := capacity a
    have mem := subset n hn j wins
    have smaller := List.length_erase_of_mem mem
    have pos := List.length_pos_of_mem mem
    apply ih (pool.erase j).length (by omega) (pool.erase j) (Nat.le_refl _) (n+1) (by omega)
    intro t ht l won
    have ne : l ≠ j := by
      intro equal
      subst l
      have prev := earlier t (by omega) j won n (by omega) (by omega)
      rw [wins.1] at prev
      contradiction
    exact (List.mem_erase_of_ne ne).mpr (subset t (by omega) l won)

theorem fair_service {h : History ι} (finite : FiniteRound h) (i : ι)
    {r : Nat → Fleet.Family ι}
    (present : TLA.Continuously (fun n => h n i ≠ .absent))
    (capacity : TLA.Infinitely (Opportunity h i))
    (productive : TLA.Infinitely (fun n => h n i = .offered) →
      TLA.Infinitely (fun n => Fleet.Services (r n i) (r (n+1) i))) :
    TLA.Infinitely (fun n => Fleet.Services (r n i) (r (n+1) i)) :=
  productive (recurring finite i present capacity)

end OpenMath.Rotation
