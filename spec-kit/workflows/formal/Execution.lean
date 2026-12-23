import Control

namespace OpenMath.Execution

def start (program : Code) (env : Env) : Run := .active ⟨[.run program], env⟩

inductive Output where
  | control
  | choose (id value : String)
  | success (id : String)
  | halt (id : String)
  deriving DecidableEq, Repr

def expected : Effect → Output
  | .choose k x => .choose k x
  | .success k => .success k
  | .fail k => .halt k
  | .silent | .branch .. | .repeatIf .. => .control

def accepts (env : Env) (o : Output) (r : Rule) :=
  r.1.enabled env && decide (expected r.1 = o)

def advance (s : State) (o : Output) (result : Env) : Option State :=
  match s.stack with
  | [] => none
  | f :: tail =>
    (f.rules.find? (accepts s.env o)).map (fun rule => successor rule tail s.env result)

theorem unique_rule {f : Frame} {r t : Rule} {env : Env} {o : Output}
    (a : r ∈ f.rules) (b : t ∈ f.rules)
    (h : accepts env o r) (k : accepts env o t) : r = t := by
  cases f with
  | run c =>
    cases c with
    | gate i x xs =>
      simp only [Frame.rules, List.mem_map] at a b
      obtain ⟨v, _, rfl⟩ := a
      obtain ⟨w, _, rfl⟩ := b
      simp [accepts, Effect.enabled, expected] at h k
      have eq := (of_decide_eq_true h).trans (of_decide_eq_true k).symm
      cases eq
      rfl
    | branch i g u v =>
      simp [Frame.rules] at a b
      rcases a with rfl | rfl <;> rcases b with rfl | rfl <;>
        cases e : g.eval env <;> simp_all [accepts, Effect.enabled]
    | _ => simp [Frame.rules] at a b; exact a.trans b.symm
  | test i g n body =>
    cases n
    · simp [Frame.rules] at a b; exact a.trans b.symm
    · simp [Frame.rules] at a b
      rcases a with rfl | rfl <;> rcases b with rfl | rfl <;>
        cases e : g.eval env <;> simp_all [accepts, Effect.enabled]

theorem advance_exact (s t : State) :
    Step s t ↔ ∃ o result, advance s o result = some t := by
  constructor
  · intro h
    cases h with
    | take f tail env result r mem enabled =>
      refine ⟨expected r.1, result, ?_⟩
      have ok : accepts env (expected r.1) r := by simp [accepts, enabled]
      simp only [advance]
      cases e : f.rules.find? (accepts env (expected r.1)) with
      | none => exact False.elim (List.find?_eq_none.mp e r mem ok)
      | some rule =>
        rw [unique_rule (List.mem_of_find?_eq_some e) mem (List.find?_some e) ok]
        rfl
  · rintro ⟨o, result, found⟩
    obtain ⟨_|⟨f,tail⟩, env⟩ := s
    · contradiction
    simp only [advance] at found
    obtain ⟨r, picked, rfl⟩ := Option.map_eq_some_iff.mp found
    exact .take f tail env result r (List.mem_of_find?_eq_some picked)
      (by have z := List.find?_some picked; exact (Bool.and_eq_true_iff.mp z).1)

inductive Pause where
  | rejected (id : String)
  | blocked (id : String)
  | failed (id : String)
  deriving DecidableEq, Repr

def permitted : Frame → Pause → Bool
  | .run (.gate k ..), .rejected i | .run (.gate k ..), .blocked i => k == i
  | .run (.shell k _), .failed i => k == i
  | _, _ => false

theorem permitted_exact (f : Frame) : Waiting f ↔ ∃ p, permitted f p := by
  constructor
  · intro w
    cases w with
    | @rejected i _ _ => exact ⟨.rejected i, by simp [permitted]⟩
    | @blocked i _ _ => exact ⟨.blocked i, by simp [permitted]⟩
    | @failed i _ => exact ⟨.failed i, by simp [permitted]⟩
  · rintro ⟨p, h⟩
    cases f with
    | test => cases p <;> contradiction
    | run c =>
      cases c <;> cases p <;> try contradiction
      · exact .rejected
      · exact .blocked
      · exact .failed

inductive Receipt where
  | move (o : Output) (result : Env := fun _ => "")
  | suspend (why : Pause)
  | release
  | done

def consume : Run → Receipt → Option Run
  | .active s, .move o result => (advance s o result).map Run.active
  | .active ⟨top :: tail, env⟩, .suspend p =>
    if permitted top p then some (.held ⟨top :: tail, env⟩) else none
  | .held s, .release => some (.active s)
  | .active ⟨[], env⟩, .done => some (.active ⟨[], env⟩)
  | _, _ => none

theorem sound {s t : Run} {r : Receipt} (ok : consume s r = some t) : Next s t := by
  cases s with
  | held state =>
    cases r <;> simp [consume] at ok
    subst t
    exact .release
  | active state =>
    cases r with
    | move o result =>
      obtain ⟨u,hu,rfl⟩ := Option.map_eq_some_iff.mp ok
      exact .advance ((advance_exact state u).mpr ⟨o,result,hu⟩)
    | suspend p =>
      obtain ⟨_|⟨f,tail⟩, env⟩ := state
      · contradiction
      simp [consume] at ok
      obtain ⟨h, rfl⟩ := ok
      exact .suspend ((permitted_exact f).mpr ⟨p,h⟩)
    | release => obtain ⟨_|⟨f,tail⟩, env⟩ := state <;> contradiction
    | done =>
      obtain ⟨_|⟨f,tail⟩, env⟩ := state
      · cases ok
        exact .done
      · contradiction

theorem consume_exact (s t : Run) : Next s t ↔ ∃ r, consume s r = some t := by
  constructor
  · intro h
    cases h with
    | advance step =>
      obtain ⟨o, result, h⟩ := (advance_exact _ _).mp step
      exact ⟨.move o result, by simp [consume, h]⟩
    | suspend w =>
      obtain ⟨p, hp⟩ := (permitted_exact _).mp w
      exact ⟨.suspend p, by simp [consume, hp]⟩
    | release => exact ⟨.release, rfl⟩
    | done => exact ⟨.done, rfl⟩
  · rintro ⟨_,h⟩
    exact sound h

def replay (s : Run) : List Receipt → Option Run
  | [] => some s
  | r :: rs => (consume s r).bind fun t => replay t rs

inductive Trace : Nat → Run → Run → Prop where
  | nil : Trace 0 s s
  | cons : Next s t → Trace n t u → Trace (n+1) s u

theorem replay_exact (n : Nat) (s t : Run) :
    Trace n s t ↔ ∃ rs, rs.length = n ∧ replay s rs = some t := by
  constructor
  · intro path
    induction path with
    | nil => exact ⟨[], rfl, rfl⟩
    | cons step _ ih =>
      obtain ⟨r, hr⟩ := (consume_exact _ _).mp step
      obtain ⟨rs, rfl, ok⟩ := ih
      exact ⟨r :: rs, rfl, by simp [replay, hr, ok]⟩
  · rintro ⟨rs, rfl, ok⟩
    induction rs generalizing s with
    | nil => cases ok; exact .nil
    | cons r rs ih =>
      cases h : consume s r with
      | none => simp [replay, h] at ok
      | some u => exact .cons (sound h) (ih u (by simpa [replay, h] using ok))

theorem deterministic {s a b : Run} {rs : List Receipt}
    (left : replay s rs = some a) (right : replay s rs = some b) : a = b :=
  Option.some.inj (left.symm.trans right)

theorem replay_append (s : Run) (xs ys : List Receipt) :
    replay s (xs ++ ys) = (replay s xs).bind fun t => replay t ys := by
  induction xs generalizing s with
  | nil => rfl
  | cons r rs ih => cases eq : consume s r <;> simp [replay, eq, ih]

theorem move_step {s t : Run} {o : Output} {result : Env}
    (ok : consume s (.move o result) = some t) :
    Step s.current t.current := by
  cases s with
  | held => contradiction
  | active a =>
    obtain ⟨b,h,rfl⟩ := Option.map_eq_some_iff.mp ok
    exact (advance_exact a b).mpr ⟨o,result,h⟩

def Receipt.advances : Receipt → Bool
  | .move .. => true
  | _ => false

theorem replay_bound {s t : Run} {rs : List Receipt} (ok : replay s rs = some t) :
    rs.countP Receipt.advances + weight t.current.stack ≤ weight s.current.stack := by
  induction rs generalizing s with
  | nil => cases ok; simp
  | cons r rs ih =>
    cases h : consume s r with
    | none => simp [replay, h] at ok
    | some u =>
      have bound := ih (s := u) (by simpa [replay,h] using ok)
      have weak := never_increases (sound h)
      rw [List.countP_cons]
      cases r with
      | move =>
        have strong := decrease (move_step h)
        simp only [Receipt.advances, ite_true]
        omega
      | _ => simp [Receipt.advances]; omega

theorem invariant {P : Run → Prop} (preserves : ∀ s t, P s → Next s t → P t)
    {s t : Run} {rs : List Receipt} (init : P s) (ok : replay s rs = some t) : P t := by
  have trace := (replay_exact _ s t).mpr ⟨rs, rfl, ok⟩
  clear ok
  generalize rs.length = n at trace
  induction trace with
  | nil => exact init
  | cons h _ ih => exact ih (preserves _ _ init h)

def internal : Receipt := .move .control

def settle (s : Run) : Run :=
  match _h : consume s internal with
  | none => s
  | some t => settle t
termination_by weight s.current.stack
decreasing_by exact decrease (move_step _h)

def visible : Receipt → Bool
  | .move .control _ => false
  | _ => true

theorem settled (s : Run) : consume (settle s) internal = none ∧
    ∃ rs, rs.filter visible = [] ∧ replay s rs = some (settle s) := by
  induction s using settle.induct with
  | case1 s h =>
    rw [settle, h]
    exact ⟨h, [], rfl, rfl⟩
  | case2 s t h ih =>
    obtain ⟨fixed, rs, hidden, ok⟩ := ih
    rw [settle, h]
    exact ⟨fixed, internal :: rs, by simp [visible, internal, hidden], by simp [replay,h,ok]⟩

def runVisible (s : Run) : List Receipt → Option Run
  | [] => some (settle s)
  | r :: rs => (consume (settle s) r).bind fun u => runVisible u rs

theorem control_only {f : Frame} {r : Rule} (mem : r ∈ f.rules)
    (tag : expected r.1 = .control) :
    (∀ t ∈ f.rules, expected t.1 = .control) ∧ ¬ Waiting f := by
  cases f with
  | test k g n body =>
    constructor
    · intro t ht
      cases n <;> simp [Frame.rules] at ht
      · subst t; rfl
      · rcases ht with rfl | rfl <;> rfl
    · intro w; cases w
  | run c =>
    cases c with
    | gate =>
      simp only [Frame.rules, List.mem_map] at mem
      obtain ⟨_,_,rfl⟩ := mem
      contradiction
    | shell | halt =>
      simp [Frame.rules] at mem
      subst r
      contradiction
    | branch =>
      constructor
      · intro t ht
        simp [Frame.rules] at ht
        rcases ht with rfl | rfl <;> rfl
      · intro w; cases w
    | _ =>
      constructor
      · intro t ht
        simp [Frame.rules] at ht
        subst t
        rfl
      · intro w; cases w

theorem picked_tag {env : Env} {o : Output} {rs : List Rule} {r : Rule}
    (h : rs.find? (accepts env o) = some r) : expected r.1 = o := by
  have ok := List.find?_some h
  exact of_decide_eq_true (Bool.and_eq_true_iff.mp ok).2

theorem control_result (s : Run) (result : Env) :
    consume s (.move .control result) = consume s internal := by
  cases s with
  | held => rfl
  | active state =>
    obtain ⟨_|⟨f,tail⟩, env⟩ := state
    · rfl
    simp only [consume, internal, advance]
    cases pick : f.rules.find? (accepts env .control) with
    | none => rfl
    | some r =>
      have tag := picked_tag pick
      obtain ⟨op,rest⟩ := r
      cases op <;> first | rfl | contradiction

theorem visible_quiet {s t : Run} {r : Receipt} (ok : consume s r = some t)
    (external : visible r) : consume s internal = none := by
  cases s with
  | held => rfl
  | active state =>
    obtain ⟨_|⟨f,tail⟩, env⟩ := state
    · rfl
    simp only [consume, internal, advance]
    cases pick : f.rules.find? (accepts env .control) with
    | none => rfl
    | some a =>
      obtain ⟨all, nw⟩ := control_only (List.mem_of_find?_eq_some pick) (picked_tag pick)
      cases r with
      | move o result =>
        simp only [consume, advance] at ok
        cases other : f.rules.find? (accepts env o) with
        | none => simp [other] at ok
        | some b =>
          have tag := (picked_tag other).symm.trans (all b (List.mem_of_find?_eq_some other))
          subst o
          contradiction
      | suspend p =>
        simp [consume] at ok
        exact False.elim (nw ((permitted_exact f).mpr ⟨p, ok.1⟩))
      | release | done => contradiction

theorem invisible_internal {r : Receipt} (h : visible r = false) (s : Run) :
    consume s r = consume s internal := by
  cases r with
  | move o result => cases o <;> first | exact control_result s result | contradiction
  | _ => contradiction

theorem project_trace {s t : Run} {rs : List Receipt} (ok : replay s rs = some t) :
    runVisible s (rs.filter visible) = some (settle t) := by
  induction rs generalizing s with
  | nil => cases ok; rfl
  | cons r rs ih =>
    cases step : consume s r with
    | none => simp [replay,step] at ok
    | some u =>
      have tail := ih (s := u) (by simpa [replay,step] using ok)
      cases v : visible r with
      | true =>
        have quiet := visible_quiet step v
        have fixed : settle s = s := by rw [settle,quiet]
        simpa [v,runVisible,fixed,step] using tail
      | false =>
        have top := (invisible_internal v s).symm.trans step
        have fixed : settle s = settle u := by rw [settle,top]
        simp [v]
        cases q : rs.filter visible <;> simp [q,runVisible,fixed] at tail ⊢ <;> exact tail

theorem expand_trace {s t : Run} {rs : List Receipt} (ok : runVisible s rs = some t) :
    (∃ full, full.filter visible = rs ∧ replay s full = some t) ∧ consume t internal = none := by
  induction rs generalizing s with
  | nil =>
    cases ok
    exact ⟨(settled s).2, (settled s).1⟩
  | cons r rs ih =>
    cases step : consume (settle s) r with
    | none => simp [runVisible,step] at ok
    | some u =>
      obtain ⟨⟨full, projection, path⟩, fixed⟩ := ih (s := u) (by simpa [runVisible,step] using ok)
      obtain ⟨quiet, hidden, empty, path₀⟩ := settled s
      have ext : visible r := by
        cases v : visible r with
        | true => rfl
        | false =>
          rw [invisible_internal v, quiet] at step
          contradiction
      refine ⟨⟨hidden ++ r :: full, ?_, ?_⟩, fixed⟩
      · simp [empty, ext, projection]
      · simp [replay_append, path₀, replay, step, path]

theorem runVisible_exact (s t : Run) (rs : List Receipt) :
    runVisible s rs = some t ↔
    (∃ full, full.filter visible = rs ∧ replay s full = some t) ∧ consume t internal = none := by
  constructor
  · exact expand_trace
  · rintro ⟨⟨full, rfl, ok⟩, fixed⟩
    have h := project_trace ok
    rwa [settle, fixed] at h

end OpenMath.Execution
