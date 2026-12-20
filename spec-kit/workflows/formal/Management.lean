import Execution

namespace OpenMath.Management

open Execution

structure Binding where
  runId : String
  workflow : String
  version : String
  workUnit : String
  authority : String
  deriving DecidableEq, Repr

def supplied (s : String) : Bool := !s.trimAscii.isEmpty

def Binding.valid (b : Binding) :=
  [b.runId, b.workflow, b.version, b.workUnit, b.authority].all supplied

structure Session where
  key : Binding
  cursor : Run
  holder : Option String := none
  blocked : Option String := none
  revision : Nat := 0

structure Ticket where
  key : Binding
  holder : Option String
  revision : Nat
  scope : List (String × Nat)
  step : String
  deriving DecidableEq, Repr

def Session.ticket (s : Session) : Ticket :=
  let stack := s.cursor.current.stack
  let scope := stack.filterMap fun f => match f with
    | .test id _ n _ => some (id, n)
    | _ => none
  let step := match stack with
    | .run (.gate id ..) :: _ | .run (.shell id _) :: _ | .run (.halt id) :: _ => id
    | _ => ""
  ⟨s.key, s.holder, s.revision, scope.reverse, step⟩

def admit (key : Binding) (program : Code) (env : Env) : Option Session :=
  if key.valid then some { key, cursor := settle (start program env) } else none

inductive Operation where
  | claim
  | handoff (holder : String)
  | unclaim
  | block (reason : String)
  | unblock (evidence : String)
  | record (receipt : Receipt)

structure Request where
  ticket : Ticket
  actor : String
  operation : Operation

def direct : Receipt → Bool
  | .move .control _ | .suspend (.blocked _) | .done => false
  | _ => true

def permittedOwner (s : Session) (q : Request) : Bool :=
  supplied q.actor && match q.operation with
    | .claim => s.holder.isNone
    | _ => decide (s.holder = some q.actor)

def allowed (s : Session) : Operation → Bool
  | .handoff next => supplied next && decide (s.holder ≠ some next)
  | .claim | .unclaim => true
  | .block why => s.key.workflow != "openmath-orchestrator" && s.blocked.isNone && supplied why
  | .unblock evidence => s.blocked.isSome && supplied evidence
  | .record r => s.blocked.isNone && direct r

def event (s : Session) : Operation → Option Receipt
  | .block _ => match s.cursor with
    | .active _ => some (.suspend (.blocked s.ticket.step))
    | .held _ => none
  | .unblock _ => some .release
  | .record r => some r
  | _ => none

def change (s : Session) (q : Request) (cursor : Run) : Session :=
  let holder := match q.operation with
    | .claim => some q.actor
    | .handoff next => some next
    | .unclaim => none
    | _ => s.holder
  let blocked := match q.operation with
    | .block why => some why
    | .unblock _ => none
    | _ => s.blocked
  { s with cursor, holder, blocked, revision := s.revision + 1 }

def transition (s : Run) : Option Receipt → Option Run
  | none => some s
  | some r => runVisible s [r]

def submit (s : Session) (q : Request) : Option Session :=
  if q.ticket = s.ticket ∧ s.cursor.current.stack ≠ [] ∧ permittedOwner s q ∧ allowed s q.operation
  then (transition s.cursor (event s q.operation)).map (change s q)
  else none

def applyAll (s : Session) : List Request → Option Session
  | [] => some s
  | q :: qs => (submit s q).bind fun t => applyAll t qs

structure Accepted (s : Session) (q : Request) (t : Session) : Prop where
  fresh : q.ticket = s.ticket
  unfinished : s.cursor.current.stack ≠ []
  owner : permittedOwner s q
  valid : allowed s q.operation
  step : transition s.cursor (event s q.operation) = some t.cursor
  updated : t = change s q t.cursor

theorem accepted_iff {s t : Session} {q : Request} :
    submit s q = some t ↔ Accepted s q t := by
  unfold submit
  constructor
  · split
    · next ok =>
      intro h
      obtain ⟨_,step,rfl⟩ := Option.map_eq_some_iff.mp h
      exact ⟨ok.1, ok.2.1, ok.2.2.1, ok.2.2.2, step, rfl⟩
    · intro h; contradiction
  · intro a
    rw [ite_eq_left ⟨a.fresh,a.unfinished,a.owner,a.valid⟩, a.step, Option.map_some, ← a.updated]

theorem terminal_frozen (s : Session) (done : s.cursor.current.stack = []) (q : Request) :
    submit s q = none := by simp [submit,done]

theorem stale {s : Session} {q : Request} (old : q.ticket ≠ s.ticket) :
    submit s q = none := by simp [submit,old]

theorem wrong_holder {s : Session} {q : Request} {holder : String}
    (assigned : s.holder = some holder) (other : q.actor ≠ holder) :
    submit s q = none := by
  have h : permittedOwner s q = false := by
    cases h : q.operation <;> simp [permittedOwner,h,assigned,Ne.symm other]
  simp [submit,h]

theorem immutable {s t : Session} {q : Request} (ok : submit s q = some t) :
    t.key = s.key ∧ t.revision = s.revision + 1 := by
  rw [(accepted_iff.mp ok).updated]
  exact ⟨rfl,rfl⟩

theorem immutable_history {s t : Session} {qs : List Request} (ok : applyAll s qs = some t) :
    t.key = s.key ∧ t.revision = s.revision + qs.length := by
  induction qs generalizing s with
  | nil => cases ok; simp
  | cons q qs ih =>
    cases step : submit s q with
    | none => simp [applyAll,step] at ok
    | some u =>
      obtain ⟨key,rev⟩ := immutable step
      obtain ⟨key',rev'⟩ := ih (s := u) (by simpa [applyAll,step] using ok)
      exact ⟨key'.trans key, by rw [rev',rev,List.length_cons]; omega⟩

theorem no_double_commit {s t u : Session} {q p : Request} {qs : List Request}
    (won : submit s q = some t) (later : applyAll t qs = some u)
    (competing : p.ticket.revision = q.ticket.revision) : submit u p = none := by
  apply stale
  intro same
  rw [(accepted_iff.mp won).fresh, same] at competing
  change u.revision = s.revision at competing
  have a := (immutable won).2
  have b := (immutable_history later).2
  omega

theorem blocked_refuses {s : Session} (locked : s.blocked ≠ none)
    (ticket : Ticket) (actor : String) (receipt : Receipt) :
    submit s ⟨ticket,actor,.record receipt⟩ = none := by
  obtain ⟨reason,hr⟩ := Option.ne_none_iff_exists'.mp locked
  simp [submit,allowed,hr]

theorem blocked_preserved {s t : Session} {q : Request} (locked : s.blocked ≠ none)
    (step : submit s q = some t) :
    (s.blocked = t.blocked ∧ s.cursor = t.cursor) ∨
    ∃ evidence, q.operation = .unblock evidence ∧ supplied evidence ∧ t.blocked = none := by
  have h := accepted_iff.mp step
  obtain ⟨reason,hr⟩ := Option.ne_none_iff_exists'.mp locked
  have valid := h.valid
  have run := h.step
  cases op : q.operation with
  | unblock proof =>
    refine .inr ⟨proof,rfl,?_,?_⟩
    · simpa [op,allowed,hr] using valid
    · rw [h.updated]; simp [change,op]
  | record | block => simp [op,allowed,hr] at valid
  | _ =>
    left
    constructor
    · rw [h.updated]; simp [change,op]
    · simpa [op,event,transition] using run

theorem step_projects {s t : Session} {q : Request} (h : submit s q = some t) :
    ∃ rs, rs.filter visible = (event s q.operation).toList ∧ replay s.cursor rs = some t.cursor := by
  have run := (accepted_iff.mp h).step
  cases op : event s q.operation with
  | none => exact ⟨[],rfl,by simpa [op,transition,replay] using run⟩
  | some r =>
    have ok : runVisible s.cursor [r] = some t.cursor := by simpa [op,transition] using run
    exact (expand_trace ok).1

theorem history_projects {s t : Session} {qs : List Request} (ok : applyAll s qs = some t) :
    ∃ rs, replay s.cursor rs = some t.cursor := by
  induction qs generalizing s with
  | nil => cases ok; exact ⟨[],rfl⟩
  | cons q qs ih =>
    cases step : submit s q with
    | none => simp [applyAll,step] at ok
    | some u =>
      obtain ⟨a,_,h⟩ := step_projects step
      obtain ⟨b,k⟩ := ih (s := u) (by simpa [applyAll,step] using ok)
      exact ⟨a ++ b, by rw [replay_append,h]; exact k⟩

theorem managed_trace {key : Binding} {program : Code} {env : Env} {s t : Session} {qs : List Request}
    (initial : admit key program env = some s) (ok : applyAll s qs = some t) :
    ∃ rs, replay (start program env) rs = some t.cursor ∧
      Trace rs.length (start program env) t.cursor ∧
      rs.countP Receipt.advances + weight t.cursor.current.stack ≤ program.cost := by
  unfold admit at initial
  split at initial <;> try contradiction
  cases initial
  obtain ⟨a,_,ha⟩ := (settled (start program env)).2
  obtain ⟨b,hb⟩ := history_projects ok
  have path : replay (start program env) (a ++ b) = some t.cursor := by
    rw [replay_append,ha]
    exact hb
  refine ⟨_,path,(replay_exact _ _ _).mpr ⟨_,rfl,path⟩,?_⟩
  simpa [start,Run.current,weight,Frame.cost] using replay_bound path

structure Stable (s : Session) : Prop where
  quiet : consume (.active s.cursor.current) internal = none
  holder : ∀ actor, s.holder = some actor → supplied actor
  held : s.blocked ≠ none → s.cursor = .held s.cursor.current

private theorem settled_quiet (r : Run) (h : consume (.active r.current) internal = none ∨
    r = .active r.current) : consume (.active (settle r).current) internal = none := by
  cases r with
  | held s => rw [settle, show consume (.held s) internal = none from rfl]; exact h.resolve_right (by simp)
  | active s =>
    have activeSettle (q : Run) : q = .active q.current → settle q = .active (settle q).current := by
      induction q using settle.induct with
      | case1 q e => rw [settle,e]; exact id
      | case2 q t e ih =>
        intro _
        rw [settle,e]
        apply ih
        cases q with
        | held => contradiction
        | active x =>
          obtain ⟨y,_,rfl⟩ := Option.map_eq_some_iff.mp e
          rfl
    rw [← activeSettle (.active s) rfl]
    exact (settled _).1

private theorem transition_quiet {s t : Run} {e : Option Receipt}
    (quiet : consume (.active s.current) internal = none) (ok : transition s e = some t) :
    consume (.active t.current) internal = none := by
  cases e with
  | none => cases ok; exact quiet
  | some r =>
    have still : settle s = s := by
      have h : consume s internal = none := by cases s with
        | active => exact quiet
        | held => rfl
      rw [settle,h]
    simp only [transition,runVisible,still] at ok
    cases step : consume s r with
    | none => simp [step] at ok
    | some u =>
      simp [step] at ok
      subst t
      apply settled_quiet
      cases (sound step) with
      | suspend => exact .inl quiet
      | _ => exact .inr rfl

theorem stable_admit {key : Binding} {program : Code} {env : Env} {s : Session}
    (initial : admit key program env = some s) : Stable s := by
  unfold admit at initial
  split at initial <;> try contradiction
  cases initial
  exact ⟨settled_quiet _ (.inr rfl), by simp, by simp⟩

theorem stable_next {s t : Session} {q : Request} (hs : Stable s)
    (ok : submit s q = some t) : Stable t := by
  have a := accepted_iff.mp ok
  refine ⟨transition_quiet hs.quiet a.step, ?_, ?_⟩
  · intro actor
    rw [a.updated]
    have allowed := a.valid
    have suppliedActor := (Bool.and_eq_true_iff.mp a.owner).1
    cases op : q.operation with
    | claim => simp [change,op]; intro eq; exact eq ▸ suppliedActor
    | handoff next =>
      rw [op] at allowed
      simp [change,op]
      intro eq
      exact eq ▸ (Bool.and_eq_true_iff.mp allowed).1
    | unclaim => simp [change,op]
    | _ => simpa [change,op] using hs.holder actor
  · have step := a.step
    have valid := a.valid
    rw [a.updated]
    cases op : q.operation with
    | unblock => simp [change,op]
    | record =>
      cases eq : s.blocked <;> simp [allowed,op,eq,change] at valid ⊢
    | block =>
      simp [change,op]
      cases e : s.cursor with
      | held r =>
        simp [event,op,e,transition] at step
        rw [← step]; rfl
      | active r =>
        have still : settle (.active r) = .active r := by
          have h := hs.quiet
          rw [e] at h
          rw [settle, show consume (.active r) internal = none from h]
        simp [event,op,e,transition,runVisible,still] at step
        cases hk : consume (.active r) (.suspend (.blocked s.ticket.step)) with
        | none => simp [hk] at step
        | some v =>
          simp [hk] at step
          obtain ⟨_|⟨f,rest⟩,env⟩ := r
          · contradiction
          simp [consume] at hk
          rw [← step,← hk.2,settle]
          rfl
    | _ =>
      simp [change,op]
      simp [event,op,transition] at step
      rw [← step]
      exact hs.held

theorem stable_history {s t : Session} {qs : List Request} (hs : Stable s)
    (ok : applyAll s qs = some t) : Stable t := by
  induction qs generalizing s with
  | nil => cases ok; exact hs
  | cons q qs ih =>
    cases step : submit s q with
    | none => simp [applyAll,step] at ok
    | some u => exact ih (stable_next hs step) (by simpa [applyAll,step] using ok)

private theorem accept (s : Session) (openRun : s.cursor.current.stack ≠ [])
    (actor : String) (op : Operation) (next : Run)
    (owner : permittedOwner s ⟨s.ticket,actor,op⟩)
    (valid : allowed s op) (run : transition s.cursor (event s op) = some next) :
    submit s ⟨s.ticket,actor,op⟩ = some (change s ⟨s.ticket,actor,op⟩ next) :=
  accepted_iff.mpr ⟨rfl,openRun,owner,valid,run,rfl⟩

private theorem execute_ready {s : Session} {actor : String} {target : State}
    (hs : Stable s) (openRun : s.cursor.current.stack ≠ []) (owner : s.holder = some actor)
    (active : s.cursor = .active s.cursor.current) (step : Step s.cursor.current target) :
    ∃ q t, submit s q = some t ∧ t.cursor = settle (.active target) := by
  have clear : s.blocked = none := by
    apply Classical.byContradiction
    intro h
    have impossible := active.symm.trans (hs.held h)
    contradiction
  obtain ⟨o,result,advance⟩ := (advance_exact _ _).mp step
  have moved : consume (.active s.cursor.current) (.move o result) = some (.active target) := by
    simp [consume,advance]
  have directMove : direct (.move o result) := by
    cases o <;> try rfl
    rw [control_result,hs.quiet] at moved
    contradiction
  have ok := accept s openRun actor (.record (.move o result)) (settle (.active target))
    (by simp [permittedOwner, owner, hs.holder actor owner])
    (by simp [allowed,clear,directMove])
    (by
      change runVisible s.cursor [.move o result] = _
      have fixed : settle s.cursor = .active s.cursor.current := by
        exact (congrArg settle active).trans (by rw [settle,hs.quiet])
      simp [runVisible,fixed,moved])
  exact ⟨_,_,ok,rfl⟩

private theorem execute_owned {s : Session} {actor : String} {target : State}
    (hs : Stable s) (openRun : s.cursor.current.stack ≠ []) (owner : s.holder = some actor)
    (step : Step s.cursor.current target) (evidence : String) (available : supplied evidence) :
    ∃ qs t, qs.length ≤ 2 ∧ applyAll s qs = some t ∧ t.cursor = settle (.active target) := by
  by_cases active : s.cursor = .active s.cursor.current
  · obtain ⟨q,t,ok,ready⟩ := execute_ready hs openRun owner active step
    exact ⟨[q],t,by simp,by simp [applyAll,ok],ready⟩
  have held : s.cursor = .held s.cursor.current := by
    cases h : s.cursor
    · exact False.elim (active (by rw [h]; rfl))
    · rfl
  let op : Operation := if s.blocked.isSome then .unblock evidence else .record .release
  have ok := accept s openRun actor op (.active s.cursor.current)
    (by unfold op; split <;> simp [permittedOwner,owner,hs.holder actor owner])
    (by cases h : s.blocked <;> simp [op,h,allowed,direct,available])
    (by
      have visibleStep : runVisible s.cursor [.release] = some (.active s.cursor.current) := by
        have fixed : settle s.cursor = .held s.cursor.current := by
          exact (congrArg settle held).trans (by rw [settle]; rfl)
        have fixed' : settle (.active s.cursor.current) = .active s.cursor.current := by rw [settle, hs.quiet]
        simp [runVisible,fixed,consume,fixed']
      unfold op; split <;> exact visibleStep)
  have owner' : (change s ⟨s.ticket,actor,op⟩ (.active s.cursor.current)).holder = some actor := by
    unfold op; split <;> simp [change,owner]
  obtain ⟨q,t,k,ready⟩ := execute_ready (stable_next hs ok) openRun owner' rfl step
  exact ⟨[⟨s.ticket,actor,op⟩,q],t,by simp,by simp [applyAll,ok,k],ready⟩

theorem realize_step {s : Session} {target : State} (hs : Stable s)
    (step : Step s.cursor.current target)
    (actor evidence : String) (available : supplied actor) (resolved : supplied evidence) :
    ∃ qs t, qs.length ≤ 3 ∧ applyAll s qs = some t ∧ t.cursor = settle (.active target) := by
  have openRun : s.cursor.current.stack ≠ [] := by
    intro closed
    have h := decrease step
    simp [closed,weight] at h
  cases owner : s.holder with
  | some holder =>
    obtain ⟨qs,t,n,ok,ready⟩ := execute_owned hs openRun owner step evidence resolved
    exact ⟨qs,t,by omega,ok,ready⟩
  | none =>
    have ok := accept s openRun actor .claim s.cursor (by simp [permittedOwner,available,owner]) rfl rfl
    obtain ⟨qs,t,n,k,ready⟩ := execute_owned (actor := actor) (stable_next hs ok) openRun rfl step evidence resolved
    exact ⟨⟨s.ticket,actor,.claim⟩ :: qs,t,by rw [List.length_cons]; omega,by simp [applyAll,ok,k],ready⟩

theorem managed_progress {s : Session} (hs : Stable s) (unfinished : s.cursor.current.stack ≠ [])
    (actor evidence : String) (available : supplied actor) (resolved : supplied evidence) :
    ∃ qs t, qs.length ≤ 3 ∧ applyAll s qs = some t ∧
      weight t.cursor.current.stack < weight s.cursor.current.stack := by
  obtain ⟨target, step⟩ := no_deadlock _ unfinished
  obtain ⟨qs,t,n,ok,ready⟩ := realize_step hs step actor evidence available resolved
  refine ⟨qs,t,n,ok,?_⟩
  rw [ready]
  obtain ⟨rs,_,path⟩ := (settled (.active target)).2
  have bound := replay_bound path
  have strict := decrease step
  exact Nat.lt_of_le_of_lt (Nat.le_trans (Nat.le_add_left _ _) bound) strict

end OpenMath.Management
