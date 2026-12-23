import Control

namespace OpenMath.Refinement

abbrev Tests := List (String × String)

def literal (tests : Tests) (key value : String) : String :=
  if (key, value) ∈ tests then value else ""

def observe (tests : Tests) (env : Env) : Env :=
  fun k => if k = "$failed" then env k else Guard.project tests env k

def project (tests : Tests) (s : State) : State := ⟨s.stack, observe tests s.env⟩

def Choices (tests : Tests) (output : Env) : Prop :=
  ∀ k, output k = "" ∨ (k, output k) ∈ tests

theorem finite_choices (tests : Tests) (output : Env) : Choices tests (Guard.project tests output) := by
  intro k
  simp only [Guard.project]
  split <;> simp_all

theorem fixed_choices {tests : Tests} {output : Env} (h : Choices tests output) :
    Guard.project tests output = output := by
  funext k
  rcases h k with he | hm
  · simp [Guard.project, he]
  · simp [Guard.project, hm]

def frameTests : Frame → Tests
  | .run c => c.atoms
  | .test _ g _ c => g.atoms ++ c.atoms

def effectTests : Effect → Tests
  | .branch _ g _ | .repeatIf g _ => g.atoms
  | _ => []

def Covers (tests atoms : Tests) : Prop :=
  ∀ p ∈ atoms, p ∈ tests ∧ p.2 ≠ ""

def Valid (tests : Tests) (s : State) : Prop :=
  ∀ f ∈ s.stack, Covers tests (frameTests f)

theorem start_valid (c : Code) (env : Env) (h : ∀ p ∈ c.atoms, p.2 ≠ "") :
    Valid c.atoms.eraseDups ⟨[.run c], env⟩ := by
  intro f hf
  simp at hf
  subst f
  exact fun p hp => ⟨List.mem_eraseDups.mpr hp, h p hp⟩

theorem rule_covered {tests : Tests} {f : Frame} {r : Rule}
    (h : Covers tests (frameTests f)) (mem : r ∈ f.rules) :
    Covers tests (effectTests r.1) ∧ ∀ u ∈ r.2, Covers tests (frameTests u) := by
  cases f with
  | run c =>
    cases c with
    | gate k x xs =>
      simp only [Frame.rules, List.mem_map] at mem
      obtain ⟨v, _, rfl⟩ := mem
      simp [Covers, effectTests]
    | branch k g a b =>
      simp [Frame.rules] at mem
      rcases mem with rfl | rfl <;>
        simp [Covers, frameTests, Code.atoms, effectTests] at * <;> grind
    | _ =>
      simp [Frame.rules] at mem
      subst r
      simp [Covers, frameTests, Code.atoms, effectTests] at *
      all_goals grind
  | test k g n a =>
    cases n
    · simp [Frame.rules] at mem
      subst r
      simp [Covers, effectTests]
    · simp [Frame.rules] at mem
      rcases mem with rfl | rfl <;>
        simp [Covers, frameTests, effectTests] at * <;> grind

theorem valid_step {tests : Tests} {s t : State} (hs : Valid tests s) (h : Step s t) :
    Valid tests t := by
  cases h with
  | take f rest env output r mem _ =>
    have hc := (rule_covered (hs f (by simp)) mem).2
    intro u hu
    simp only [successor] at hu
    split at hu
    · contradiction
    · rcases List.mem_append.mp hu with h'|h'
      · exact hc u h'
      · exact hs u (List.mem_cons_of_mem _ h')

theorem guard_observe {tests : Tests} {g : Guard} (h : Covers tests g.atoms) (env : Env) :
    g.eval (observe tests env) = g.eval env := by
  refine g.eval_congr _ _ ?_
  rintro ⟨k,v⟩ hp
  by_cases flag : k = "$failed"
  · simp [observe, flag]
  · simp only [observe, flag, ite_false]
    exact Guard.eval_project (.eq k v) tests env (by
      intro p hm
      simp [Guard.atoms] at hm
      exact hm.symm ▸ h _ hp)

theorem enabled_observe {tests : Tests} {e : Effect} (h : Covers tests (effectTests e)) (env : Env) :
    e.enabled (observe tests env) = e.enabled env := by
  cases e <;> simp [Effect.enabled]
  all_goals rw [guard_observe h]

private theorem separate (id ext : String) : "steps." ++ id ++ ext ≠ "$failed" := by
  intro eq
  have front := congrArg String.toList eq
  simp only [String.toList_append] at front
  change ('s' :: _ : List Char) = '$' :: _ at front
  exact (by decide : ('s' : Char) ≠ '$') (List.cons.inj front).1

private theorem shell_separate (id : String) :
    "$failed".startsWith ("steps." ++ id ++ ".output.") = false := by
  apply String.startsWith_string_eq_false_iff.mpr
  rintro ⟨suffix, eq⟩
  simp only [String.toList_append] at eq
  change ('s' :: _ : List Char) = '$' :: _ at eq
  exact (by decide : ('s' : Char) ≠ '$') (List.cons.inj eq).1

def update (tests : Tests) (env output : Env) : Effect → Env
  | .choose id value =>
    let key := "steps." ++ id ++ ".output.choice"
    fun k => if k = key then literal tests key value else env k
  | .branch id _ value =>
    let key := "steps." ++ id ++ ".output.condition_result"
    fun k => if k = key then literal tests key (toString value) else env k
  | .success id => fun k => if k.startsWith ("steps." ++ id ++ ".output.") then output k else env k
  | .fail id => fun k => if k = "$failed" then id else env k
  | _ => env

def result (tests : Tests) (r : Rule) (rest : List Frame) (env output : Env) : State :=
  ⟨match r.1 with | .fail _ => [] | _ => r.2 ++ rest, update tests env output r.1⟩

theorem commutes (tests : Tests) (r : Rule) (rest : List Frame) (env output : Env) :
    project tests (successor r rest env output) =
    result tests r rest (observe tests env) (Guard.project tests output) := by
  obtain ⟨e,frames⟩ := r
  cases e <;> simp only [result, successor, project, State.mk.injEq, true_and]
  all_goals
    funext k
    simp only [observe, Effect.apply, update, beq_iff_eq]
  all_goals
    by_cases flag : k = "$failed"
    · subst k
      simp [shell_separate, Ne.symm (separate _ _)]
    · simp only [flag, ite_false, Guard.project, literal]
      all_goals split <;> simp_all

inductive Transition (tests : Tests) : State → State → Prop where
  | take (f rest env output r) (member : r ∈ Frame.rules f) (enabled : r.1.enabled env = true)
      (finite : Choices tests output) :
    Transition tests ⟨f :: rest, env⟩ (result tests r rest env output)

theorem forward {tests : Tests} {s t : State} (hs : Valid tests s) (h : Step s t) :
    Transition tests (project tests s) (project tests t) := by
  cases h with
  | take f rest env output r hm he =>
    rw [commutes]
    have hc := (rule_covered (hs f (by simp)) hm).1
    exact .take f rest _ _ r hm ((enabled_observe hc env).trans he) (finite_choices tests output)

theorem backward {tests : Tests} {s t : State} (hs : Valid tests s)
    (h : Transition tests (project tests s) t) : ∃ u, Step s u ∧ project tests u = t := by
  obtain ⟨stack,env⟩ := s
  simp only [project] at h
  cases h with
  | take f rest _ output r hm he hf =>
    have hc := (rule_covered (hs f (by simp)) hm).1
    refine ⟨_, .take f rest env output r hm ((enabled_observe hc env).symm.trans he), ?_⟩
    rw [commutes, fixed_choices hf]

theorem advances_iff {tests : Tests} {s : State} (hs : Valid tests s) (t : State) :
    Transition tests (project tests s) t ↔ ∃ u, Step s u ∧ project tests u = t := by
  constructor
  · exact backward hs
  · rintro ⟨u, step, rfl⟩
    exact forward hs step

theorem enabled_iff {tests : Tests} {s : State} (hs : Valid tests s) :
    (∃ t, Transition tests (project tests s) t ∧ t ≠ project tests s) ↔ ∃ u, Step s u ∧ u ≠ s := by
  constructor
  · rintro ⟨t, ht, ne⟩
    obtain ⟨u, hu, rfl⟩ := backward hs ht
    exact ⟨u, hu, by rintro rfl; contradiction⟩
  · rintro ⟨u, hu, _⟩
    refine ⟨_, forward hs hu, fun h => ?_⟩
    have h' := congrArg State.stack h
    exact (Nat.ne_of_lt (decrease hu)) (by simpa [project] using congrArg weight h')

theorem rank_decreases {tests : Tests} {s t : State} (hs : Valid tests s)
    (h : Transition tests (project tests s) t) : weight t.stack < weight (project tests s).stack := by
  obtain ⟨u, hu, rfl⟩ := backward hs h
  simpa [project] using decrease hu

theorem progress {tests : Tests} {s : State} (hs : Valid tests s) (unfinished : s.stack ≠ []) :
    ∃ t, Transition tests (project tests s) t ∧ t ≠ project tests s :=
  (enabled_iff hs).mpr (nonstuttering s unfinished)

def mapRun (tests : Tests) : Run → Run
  | .active s => .active (project tests s)
  | .held s => .held (project tests s)

inductive FiniteNext (tests : Tests) : Run → Run → Prop where
  | advance : Transition tests s t → FiniteNext tests (.active s) (.active t)
  | suspend : Waiting f → FiniteNext tests (.active ⟨f :: rest, env⟩) (.held ⟨f :: rest, env⟩)
  | done : FiniteNext tests (.active ⟨[], env⟩) (.active ⟨[], env⟩)
  | release : FiniteNext tests (.held s) (.active s)

theorem valid_next {tests : Tests} {s t : Run} (hs : Valid tests s.current) (h : Next s t) :
    Valid tests t.current := by
  cases h with
  | advance step => exact valid_step hs step
  | _ => exact hs

theorem next_forward {tests : Tests} {s t : Run} (hs : Valid tests s.current) (h : Next s t) :
    FiniteNext tests (mapRun tests s) (mapRun tests t) := by
  cases h with
  | advance step => exact .advance (forward hs step)
  | suspend wait => exact .suspend wait
  | release => exact .release
  | done => exact .done

theorem next_backward {tests : Tests} {s t : Run} (hs : Valid tests s.current)
    (h : FiniteNext tests (mapRun tests s) t) : ∃ u, Next s u ∧ mapRun tests u = t := by
  cases s with
  | held a =>
    cases h
    exact ⟨_, .release, rfl⟩
  | active a =>
    obtain ⟨stack,env⟩ := a
    simp only [mapRun, project] at h
    cases h with
    | advance step =>
      obtain ⟨u, hu, rfl⟩ := backward hs step
      exact ⟨_, .advance hu, rfl⟩
    | suspend wait => exact ⟨_, .suspend wait, rfl⟩
    | done => exact ⟨_, .done, rfl⟩

theorem next_iff {tests : Tests} {s : Run} (hs : Valid tests s.current) (t : Run) :
    FiniteNext tests (mapRun tests s) t ↔ ∃ u, Next s u ∧ mapRun tests u = t := by
  constructor
  · exact next_backward hs
  · rintro ⟨u, h, rfl⟩
    exact next_forward hs h

theorem no_deadlock {tests : Tests} {s : Run} (hs : Valid tests s.current)
    (unfinished : s.current.stack ≠ []) : TLA.Enabled (FiniteNext tests) (mapRun tests s) := by
  cases s with
  | active a =>
    obtain ⟨t, ht, ne⟩ := progress hs unfinished
    exact ⟨_, .advance ht, fun eq => ne (Run.active.inj eq)⟩
  | held a => exact ⟨_, .release, by simp [mapRun]⟩

def FiniteAdvance (tests : Tests) : TLA.Action
  | .active s, .active t => Transition tests s t
  | _, _ => False

def Behavior (tests : Tests) (r : TLA.Trace) :=
  ∀ i, FiniteNext tests (r i) (r (i+1)) ∨ r i = r (i+1)

theorem project_trace {tests : Tests} {r : TLA.Trace}
    (hs : Valid tests (r 0).current) (valid : TLA.StutteringNext r) :
    (∀ i, Valid tests (r i).current) ∧ Behavior tests (mapRun tests ∘ r) := by
  have ok (i : Nat) : Valid tests (r i).current := by
    induction i with
    | zero => exact hs
    | succ i ih =>
      rcases valid i with step | eq
      · exact valid_next ih step
      · rwa [← eq]
  refine ⟨ok, fun i => ?_⟩
  rcases valid i with step | eq
  · exact .inl (next_forward (ok i) step)
  · exact .inr (congrArg (mapRun tests) eq)

theorem lift_trace {tests : Tests} {s : Run} (hs : Valid tests s.current) (q : TLA.Trace)
    (init : mapRun tests s = q 0) (valid : Behavior tests q) :
    ∃ r : TLA.Trace, r 0 = s ∧ TLA.StutteringNext r ∧ mapRun tests ∘ r = q := by
  let At (i : Nat) := {x : Run // Valid tests x.current ∧ mapRun tests x = q i}
  have progress (i : Nat) (a : At i) : ∃ b : At (i+1), Next a.val b.val ∨ a.val = b.val := by
    rcases valid i with step | eq
    · rw [← a.property.2] at step
      obtain ⟨u, h, hu⟩ := next_backward a.property.1 step
      exact ⟨⟨u, valid_next a.property.1 h, hu⟩, .inl h⟩
    · exact ⟨⟨a.val, a.property.1, a.property.2.trans eq⟩, .inr rfl⟩
  let w : ∀ i, At i := Nat.rec (motive := At) ⟨s, hs, init⟩
    (fun i a => Classical.choose (progress i a))
  exact ⟨fun i => (w i).val, rfl, fun i => Classical.choose_spec (progress i (w i)),
    funext (fun i => (w i).property.2)⟩

theorem advance_enabled {tests : Tests} {s : Run} (hs : Valid tests s.current) :
    TLA.Enabled (FiniteAdvance tests) (mapRun tests s) ↔ TLA.Enabled TLA.Advance s := by
  cases s with
  | active a =>
    constructor
    · rintro ⟨u, h, ne⟩
      cases u with
      | held => contradiction
      | active t =>
        obtain ⟨v,hv,rfl⟩ := backward hs h
        exact ⟨.active v, hv, fun eq => ne (congrArg (mapRun tests) eq)⟩
    · rintro ⟨u,h,ne⟩
      cases u with
      | held => contradiction
      | active t =>
        obtain ⟨v,hv,nv⟩ := (enabled_iff hs).mpr ⟨t,h,fun eq => ne (congrArg Run.active eq)⟩
        exact ⟨.active v, hv, fun eq => nv (Run.active.inj eq)⟩
  | held a =>
    constructor <;> rintro ⟨u, h, _⟩ <;> cases u <;> contradiction

theorem release_enabled (tests : Tests) (s : Run) :
    TLA.Enabled TLA.Release (mapRun tests s) ↔ TLA.Enabled TLA.Release s := by
  cases s with
  | active a => constructor <;> rintro ⟨u, h, _⟩ <;> cases u <;> contradiction
  | held a => exact ⟨fun _ => TLA.release_enabled a, fun _ => TLA.release_enabled _⟩

theorem fair_iff {tests : Tests} {r : TLA.Trace}
    (hs : Valid tests (r 0).current) (valid : TLA.StutteringNext r) :
    (TLA.SF (FiniteAdvance tests) (mapRun tests ∘ r) ↔ TLA.SF TLA.Advance r) ∧
    (TLA.WF TLA.Release (mapRun tests ∘ r) ↔ TLA.WF TLA.Release r) := by
  have hi := (project_trace hs valid).1
  have ae : TLA.Enabled (FiniteAdvance tests) ∘ (mapRun tests ∘ r) = TLA.Enabled TLA.Advance ∘ r :=
    funext fun i => propext (advance_enabled (hi i))
  have re : TLA.Enabled TLA.Release ∘ (mapRun tests ∘ r) = TLA.Enabled TLA.Release ∘ r :=
    funext fun i => propext (release_enabled tests (r i))
  have step {s t : Run} (ok : Valid tests s.current) (move : Next s t ∨ s = t) :
      ((FiniteAdvance tests (mapRun tests s) (mapRun tests t) ∧ mapRun tests t ≠ mapRun tests s) ↔
        TLA.Advance s t ∧ t ≠ s) ∧
      ((TLA.Release (mapRun tests s) (mapRun tests t) ∧ mapRun tests t ≠ mapRun tests s) ↔
        TLA.Release s t ∧ t ≠ s) := by
    rcases move with move | rfl
    · cases move with
      | @advance a b h =>
        have ne : b.stack ≠ a.stack := fun h' => (Nat.ne_of_lt (decrease h)) (congrArg weight h')
        have ns : b ≠ a := fun h' => ne (congrArg State.stack h')
        have np : project tests b ≠ project tests a := fun h' => ne (by simpa [project] using congrArg State.stack h')
        simp [mapRun, FiniteAdvance, TLA.Advance, TLA.Release, h, ns, np]
        exact forward ok h
      | _ => simp [mapRun, FiniteAdvance, TLA.Advance, TLA.Release]
    · simp
  have ataken : TLA.Taken (FiniteAdvance tests) (mapRun tests ∘ r) = TLA.Taken TLA.Advance r :=
    funext fun i => propext (step (hi i) (valid i)).1
  have rtaken : TLA.Taken TLA.Release (mapRun tests ∘ r) = TLA.Taken TLA.Release r :=
    funext fun i => propext (step (hi i) (valid i)).2
  unfold TLA.SF TLA.WF
  rw [ae, re, ataken, rtaken]
  simp

theorem finite_live {tests : Tests} {s : Run} (hs : Valid tests s.current) (q : TLA.Trace)
    (init : mapRun tests s = q 0) (valid : Behavior tests q)
    (advance : TLA.SF (FiniteAdvance tests) q) (release : TLA.WF TLA.Release q) :
    ∃ i, (q i).current.stack = [] := by
  obtain ⟨r, rfl, moves, rfl⟩ := lift_trace hs q init valid
  obtain ⟨a, b⟩ := fair_iff hs moves
  obtain ⟨i, done⟩ := TLA.live r moves (a.mp advance) (b.mp release)
  refine ⟨i, ?_⟩
  simp only [Function.comp_apply]
  cases e : r i <;> simpa [mapRun, project, Run.current, e] using done

def assignments : Tests → List Env
  | [] => [fun _ => ""]
  | (key,value) :: rest =>
    let tails := assignments rest
    tails ++ tails.map (fun f k => if k = key then value else f k)

theorem assignments_exact {tests : Tests} {env : Env} :
    env ∈ assignments tests ↔ Choices tests env := by
  induction tests generalizing env with
  | nil =>
    simp [assignments, Choices]
    exact funext_iff
  | cons p rest ih =>
    obtain ⟨k,v⟩ := p
    simp only [assignments, List.mem_append, List.mem_map]
    constructor
    · rintro (h | ⟨u,hu,rfl⟩) key
      · rcases ih.mp h key with he | hm
        · exact .inl he
        · exact .inr (List.mem_cons_of_mem _ hm)
      · by_cases eq : key = k
        · subst key
          simp
        · simp only [eq, ite_false]
          rcases ih.mp hu key with he | hm
          · exact .inl he
          · exact .inr (List.mem_cons_of_mem _ hm)
    · intro h
      by_cases eq : env k = v
      · right
        let u : Env := fun j => if j = k then "" else env j
        refine ⟨u, ih.mpr ?_, ?_⟩
        · intro key
          by_cases same : key = k
          · simp [u, same]
          · simpa [u, same] using h key
        · funext key
          by_cases same : key = k <;> simp [u, same, eq]
      · left
        apply ih.mpr
        intro key
        by_cases same : key = k
        · subst key
          simpa [eq] using h k
        · simpa [same] using h key

def outputStates (tests : Tests) (s : State) : List State :=
  match s.stack with
  | [] => []
  | f :: rest => f.rules.flatMap fun r =>
    (assignments tests).map (result tests r rest s.env)

theorem output_bound {tests : Tests} {s t : State} (h : Transition tests s t) :
    weight t.stack < weight s.stack ∧ t ∈ outputStates tests s := by
  cases h with
  | take f rest env output r mem enabled finite =>
    constructor
    · have h' := decrease (Step.take f rest env output r mem enabled)
      have eq : (result tests r rest env output).stack = (successor r rest env output).stack := by
        obtain ⟨e,frames⟩ := r
        cases e <;> rfl
      rw [eq]
      exact h'
    · exact List.mem_flatMap.mpr ⟨r, mem, List.mem_map.mpr ⟨output, assignments_exact.mpr finite, rfl⟩⟩

def reachable (tests : Tests) (s : State) : Nat → List State
  | 0 => [s]
  | n + 1 =>
    let known := reachable tests s n
    known ++ known.flatMap (outputStates tests)

theorem trace_bound {tests : Tests} {r : TLA.Trace} (valid : Behavior tests r) (i : Nat) :
    ∃ n, n + weight (r i).current.stack ≤ weight (r 0).current.stack ∧
      (r i).current ∈ reachable tests (r 0).current n := by
  induction i with
  | zero => exact ⟨0, by simp, by simp [reachable]⟩
  | succ i ih =>
    obtain ⟨n, hn, mem⟩ := ih
    have split (x y : Run) (m : FiniteNext tests x y ∨ x = y) :
        x.current = y.current ∨ Transition tests x.current y.current := by
      rcases m with m | rfl
      · cases m with
        | advance step => exact .inr step
        | _ => exact .inl rfl
      · exact .inl rfl
    rcases split _ _ (valid i) with same | step
    · rw [← same]
      exact ⟨n, hn, mem⟩
    · obtain ⟨lt, found⟩ := output_bound step
      refine ⟨n + 1, by omega, ?_⟩
      rw [reachable]
      exact List.mem_append.mpr (.inr (List.mem_flatMap.mpr ⟨_, mem, found⟩))

def space (tests : Tests) (s : State) : List Run :=
  let pool := reachable tests s (weight s.stack)
  pool.map Run.active ++ pool.map Run.held

theorem finite_space {tests : Tests} {r : TLA.Trace} (valid : Behavior tests r) (i : Nat) :
    r i ∈ space tests (r 0).current := by
  obtain ⟨n, hn, mem⟩ := trace_bound valid i
  have covered (k : Nat) (le : n ≤ k) : (r i).current ∈ reachable tests (r 0).current k := by
    induction le with
    | refl => exact mem
    | step _ ih =>
      rw [reachable]
      exact List.mem_append.mpr (.inl ih)
  have hit := covered (weight (r 0).current.stack) (by omega)
  simp only [space, List.mem_append, List.mem_map]
  cases eq : r i with
  | active s => exact .inl ⟨s, by rw [eq] at hit; exact hit, rfl⟩
  | held s => exact .inr ⟨s, by rw [eq] at hit; exact hit, rfl⟩

def root (c : Code) (env : Env) : Run :=
  .active ⟨[.run c], fun k => if k.startsWith "inputs." then env k else ""⟩

def roots (c : Code) := (assignments c.atoms.eraseDups).map (root c)

theorem project_root (tests : Tests) (c : Code) (env : Env) :
    mapRun tests (root c env) = root c (Guard.project tests env) := by
  simp only [root, mapRun, project, Run.active.injEq, State.mk.injEq, true_and]
  funext k
  by_cases flag : k = "$failed"
  · subst k
    have no : "$failed".startsWith "inputs." = false := by
      apply String.startsWith_string_eq_false_iff.mpr
      rintro ⟨suffix, eq⟩
      change ('i' :: _ : List Char) = '$' :: _ at eq
      exact (by decide : ('i' : Char) ≠ '$') (List.cons.inj eq).1
    simp [observe, no]
  · cases h : k.startsWith "inputs." <;> simp [observe, flag, h, Guard.project]

theorem roots_exact {c : Code} {s : Run} :
    s ∈ roots c ↔ ∃ env, mapRun c.atoms.eraseDups (root c env) = s := by
  simp only [roots, List.mem_map, assignments_exact, project_root]
  constructor
  · rintro ⟨env,h,rfl⟩
    exact ⟨env, by rw [fixed_choices h]⟩
  · rintro ⟨env,rfl⟩
    exact ⟨_, finite_choices _ env, rfl⟩

def stateSpace (c : Code) : List Run :=
  (roots c).flatMap fun initial => space c.atoms.eraseDups initial.current

theorem finite_states {c : Code} {r : TLA.Trace} (init : r 0 ∈ roots c)
    (valid : Behavior c.atoms.eraseDups r) (i : Nat) : r i ∈ stateSpace c :=
  List.mem_flatMap.mpr ⟨_, init, finite_space valid i⟩

theorem terminates {c : Code} (ok : ∀ p ∈ c.atoms, p.2 ≠ "") (r : TLA.Trace)
    (init : r 0 ∈ roots c) (valid : Behavior c.atoms.eraseDups r)
    (advance : TLA.SF (FiniteAdvance c.atoms.eraseDups) r) (release : TLA.WF TLA.Release r) :
    ∃ i, (r i).current.stack = [] := by
  obtain ⟨env, he⟩ := roots_exact.mp init
  exact finite_live (s := root c env) (start_valid c _ ok) r he valid advance release

end OpenMath.Refinement
