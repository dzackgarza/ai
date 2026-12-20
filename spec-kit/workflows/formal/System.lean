import Recovery
import Supervision

namespace OpenMath.System

deriving instance DecidableEq for OpenMath.Code

/-- Subject identity includes both the emitted document and its executable tree. -/
def admits (catalog : List Workflow) (x : Ordered.Item) (op : Ordered.Operation) : Bool :=
  match catalog.filter (·.id == x.workflow) with
  | [w] =>
    decide (x.target.version = w.version ∧ x.target.declaration = w.document.compress) &&
      match op with
      | .close r => decide (r.definition.code = w.code ∧ r.definition.version = w.version)
      | _ => true
  | _ => false

/-- Reconciliation and fencing remain possible across a change of definitions. -/
def applyRequest (catalog : List Workflow) (s : Ordered.State) (q : Ordered.Request) : Option Ordered.State :=
  if !Ordered.requiresSnapshot q.op || admits catalog q.item q.op then Ordered.submit s q
  else none

variable {cat : List Workflow} {s t : Ordered.State} {q : Ordered.Request} {r : Ordered.Receipt}

theorem projects (step : applyRequest cat s q = some t) : Ordered.submit s q = some t := by
  unfold applyRequest at step
  split at step <;> simp_all

theorem closure (step : applyRequest cat s q = some t) (close : q.op = .close r) :
    (∃ w, cat.filter (·.id == q.item.workflow) = [w] ∧
      q.item.target.declaration = w.document.compress ∧ r.definition.code = w.code ∧
      r.definition.version = w.version) ∧ Evidence.Accepted r.subject r.evidence ∧
      s.head = some q.item := by
  have take := projects step
  obtain ⟨_,_,_,_,_,_,sealedRun,_⟩ := Ordered.close_certified take close
  refine ⟨?_,(Evidence.seal_sound sealedRun).2.2,Ordered.no_skip take⟩
  unfold applyRequest at step
  split at step
  · rename_i h
    rw [close] at h
    simp only [Ordered.requiresSnapshot, Bool.not_true, Bool.false_or, admits] at h
    split at h
    · rename_i w found
      simp only [Bool.and_eq_true,decide_eq_true_eq] at h
      exact ⟨w,found,h.1.2,h.2⟩
    · contradiction
  · contradiction

theorem single_closure {w : Workflow} (step : applyRequest [w] s q = some t)
    (close : q.op = .close r) :
    r.definition.code = w.code ∧ Evidence.Accepted r.subject r.evidence ∧ s.head = some q.item := by
  obtain ⟨⟨u,found,_,same,_⟩,ok⟩ := closure step close
  have mem : u ∈ [w] := (List.mem_filter.mp (show u ∈ [w].filter (·.id == q.item.workflow)
    from found.symm ▸ List.mem_singleton_self _)).1
  rw [List.mem_singleton.mp mem] at same
  exact ⟨same,ok⟩

/-- A catalog witness by itself cannot close anything. The entire holder history must
project to this very program, and its final ticket must seal the same certificate. -/
theorem actual_run (step : applyRequest cat s q = some t) (close : q.op = .close r) :
    ∃ w ∈ cat, ∃ rs, Execution.replay
      (Execution.start w.code (Completion.environment r.trace.1)) rs = some r.session.cursor ∧
      Evidence.Closed r.session ∧ r.session.ticket = r.evidence.ticket ∧
      r.evidence.observations = Evidence.protocol r.subject r.evidence.message := by
  obtain ⟨⟨w,found,_,same,_⟩,_⟩ := closure step close
  have member : w ∈ cat := (List.mem_filter.mp (show w ∈ cat.filter (·.id == q.item.workflow)
    from found.symm ▸ List.mem_singleton_self _)).1
  obtain ⟨_,_,_,_,_,_,sealedRun,_⟩ := Ordered.close_certified (projects step) close
  obtain ⟨start,initial,path⟩ := Option.bind_eq_some_iff.mp r.replayed
  obtain ⟨rs,replay,_,_,endRun⟩ := Evidence.sealed_trace initial path sealedRun
  exact ⟨w, member, rs, same ▸ replay, endRun⟩

inductive History (catalog : List Workflow) (start : Ordered.State) : Ordered.State → Prop
  | initial : History catalog start start
  | step {u v : Ordered.State} {req : Ordered.Request} :
      History catalog start u → applyRequest catalog u req = some v → History catalog start v

theorem conserved (v : Ordered.Valid s) (h : History cat s t) :
    Ordered.Valid t ∧ t.plan = s.plan ∧ ∃ done, t.accepted = s.accepted ++ done ∧
      s.pending = done ++ t.pending ∧ ∀ x ∈ done, ∃ receipt : Ordered.Receipt,
        receipt.definition.id = x.workflow ∧ Evidence.Accepted receipt.subject receipt.evidence := by
  induction h with
  | initial => exact ⟨v,rfl,[],by simp,by simp,by simp⟩
  | @step u w req _ act ih =>
    have took := projects act
    obtain ⟨valid,plan,done,a,b,proof⟩ := ih
    refine ⟨Ordered.valid_submit valid took,(Ordered.bound_request took).2.2.2.1.trans plan,?_⟩
    rcases Ordered.step_prefix took with ⟨same,p⟩|⟨receipt,close,ha,hp,_⟩
    · exact ⟨done,same.trans a,by rw [p,b],proof⟩
    · refine ⟨done ++ [req.item],by simp [ha,a],by simp [b,hp],?_⟩
      intro x hx
      rcases List.mem_append.mp hx with old|last
      · exact proof x old
      · obtain rfl := List.mem_singleton.mp last
        exact ⟨receipt,(Ordered.close_certified took close).2.2.2.1,(closure act close).2.1⟩

structure View where
  planned : Recovery.Frame
  current : Recovery.Frame
  ledger : Supervision.Ledger
  measured : Supervision.Frame

def target (f : Recovery.Frame) (p : Evidence.Commission) : Supervision.Gate :=
  ⟨f.state.plan.repository, p.key.workUnit, p.scope.address.session, f.state.epoch⟩

/-- Transmission requires a fresh producer selection *and* the wake's measured authority. -/
def enabled (v : View) (p : Evidence.Commission) : Bool :=
  Recovery.recheck v.planned v.current p &&
  decide (v.ledger.target = target v.current p ∧ v.ledger.incident = none ∧
    v.ledger.reset ≤ v.measured.wake.now ∧ v.ledger.duty = .send ∧
    v.ledger.environment = v.measured.demand.environment) &&
  Supervision.researchAllowed v.ledger.target v.measured.wake v.measured.demand v.measured.measured

def transmit (v : View) : Option Evidence.Commission :=
  (Recovery.select v.current).filter (enabled v)

theorem transmit_iff (v : View) (p : Evidence.Commission) :
    transmit v = some p ↔ enabled v p := by
  rw [transmit,Option.filter_eq_some_iff]
  refine ⟨And.right,fun h => ⟨?_,h⟩⟩
  simp only [enabled, Bool.and_eq_true] at h
  exact (Recovery.recheck_iff.mp h.1.1).2.2.2

theorem fenced_dispatch {v : View} {p : Evidence.Commission} (sent : transmit v = some p) :
    Supervision.request v.ledger v.measured = .transmit v.measured.demand ∧
    v.measured.demand.target = target v.current p ∧
    v.measured.demand.epoch = v.measured.wake.epoch ∧
    v.current.state.holder = some p.scope.address.session ∧
    ∃ root, v.current.state.active = some root ∧
      root.key.workUnit = Recovery.head v.current.state ∧
      (p = root ∨ ∃ c ∈ v.current.queue.pending.tail, Recovery.product p ∈ c.scope.inputs) := by
  have h := (transmit_iff v p).mp sent
  simp only [enabled,Bool.and_eq_true,decide_eq_true_eq] at h
  obtain ⟨⟨fresh,eq,clean,due,duty,env⟩,allowed⟩ := h
  have ok := allowed
  simp only [Supervision.researchAllowed, Bool.and_eq_true] at ok
  obtain ⟨root,a,b,c,_,_,_,needed⟩ :=
    Recovery.assigned_first (Recovery.recheck_iff.mp fresh).2.2.2
  exact ⟨Supervision.dispatch_complete clean due duty env ok.2,
    (Supervision.research_only allowed).2.2.trans eq,
    (Supervision.grant_authority ok.2).2.2.1,c,root,a,b,needed⟩

/-- The index is the repository identity. There is no second scheduling index. -/
structure Fleet (ι : Type) where
  view : ι → View
  unique : Function.Injective (fun i => (view i).current.state.plan.repository)

variable {ι : Type}
def dispatch (f : Fleet ι) (i : ι) := transmit (f.view i)

theorem all_repositories (f : Fleet ι) (i : ι) (p : Evidence.Commission) :
    dispatch f i = some p ↔ enabled (f.view i) p := transmit_iff ..

theorem parallel {f : Fleet ι} {i j : ι} {a b : Evidence.Commission}
    (x : enabled (f.view i) a) (y : enabled (f.view j) b) :
    dispatch f i = some a ∧ dispatch f j = some b :=
  ⟨(all_repositories ..).mpr x,(all_repositories ..).mpr y⟩

theorem exclusive {f : Fleet ι} {i j : ι} {a b : Evidence.Commission}
    (repo : (f.view i).current.state.plan.repository = (f.view j).current.state.plan.repository)
    (x : dispatch f i = some a) (y : dispatch f j = some b) : a = b := by
  obtain rfl := f.unique repo
  exact Option.some.inj (x.symm.trans y)

def idle (v : View) : Bool :=
  decide (Ordered.next v.current.state v.current.observed = .finished) &&
    !(v.ledger.openWork) && v.current.queue.pending.isEmpty

def finished (f : Fleet ι) := ∀ i, idle (f.view i) = true

theorem quiescence (f : Fleet ι) : finished f ↔ ∀ i,
    Ordered.reconcile (f.view i).current.state (f.view i).current.observed = .ok () ∧
    (f.view i).current.state.terminal ∧ (f.view i).ledger.openWork = false ∧
    (f.view i).current.queue.pending = [] := by
  simp [finished,idle,Ordered.finished_iff,and_assoc]

theorem no_early_exit {f : Fleet ι} {i : ι} {x : Ordered.Item}
    (left : x ∈ (f.view i).current.state.pending) : ¬finished f := by
  intro done
  have openTask := ((quiescence f).mp done i).2.1
  rw [Ordered.outstanding left] at openTask
  contradiction

end OpenMath.System
