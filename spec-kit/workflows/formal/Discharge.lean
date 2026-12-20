import System

/-!
A successful operation is replayed in its entirety. This module composes
the supervisor's durable ledger, the producer queue and the authoritative
repository transition. The report, issuer journal, measurements and three
provider acknowledgements are independent inputs from trusted adapters.
-/
namespace OpenMath.Discharge
open Supervision

structure Cycle where
  view : System.View
  report : Recovery.Report
  sent : Delivery
  read : Delivery
  checked : Delivery

def Cycle.issue (c : Cycle) := c.report.completion.subject.issue
def Cycle.message (c : Cycle) := c.report.delivery.message
def Cycle.gate (c : Cycle) := System.target c.view.current c.issue

/-- Supervision cannot promote its own service receipt to acceptance. The
native receipt is checked by the consumer. Repair events never count as
consumer certification. -/
def Cycle.checks (c : Cycle) : Checks Recovery.Report where
  accept := fun g id r =>
    decide (g = c.gate ∧ id = r.delivery.message) &&
    Recovery.verified c.view.planned c.view.current c.issue r
  repair := fun _ _ _ _ => false

def Cycle.afterSend (c : Cycle) :=
  tick c.checks c.view.ledger c.view.measured (.delivery c.sent)

def Cycle.afterRead (c : Cycle) :=
  tick c.checks c.afterSend c.view.measured (.applied c.read)

def Cycle.settled (c : Cycle) :=
  tick c.checks c.afterRead c.view.measured (.certified c.checked c.report)

def Cycle.result (c : Cycle) (s : Ledger) (feedback : Feedback Recovery.Report) :=
  assess c.checks s (request s c.view.measured) feedback

/-- Only a real transmit followed by intake and certification of the same
message can authorize a successful operation. Rejecting an attempt does
not advance either the producer queue or the repository. -/
def authorized (c : Cycle) : Bool :=
  decide (System.transmit c.view = some c.issue ∧
    c.result c.view.ledger (.delivery c.sent) = .confirmed c.message ∧
    c.result c.afterSend (.applied c.read) = .consumed c.message ∧
    c.result c.afterRead (.certified c.checked c.report) = .accepted c.message)

structure Service (c : Cycle) : Prop where
  dispatched : System.transmit c.view = some c.issue
  gate : c.view.ledger.target = c.gate
  sent : c.sent.gate = c.gate ∧ c.sent.message = c.message ∧
    c.sent.attempt = c.view.ledger.history.length
  read : c.read.gate = c.gate ∧ c.read.message = c.message ∧
    c.read.attempt = c.view.ledger.history.length + 1
  checked : c.checked.gate = c.gate ∧ c.checked.message = c.message ∧
    c.checked.attempt = c.view.ledger.history.length + 2
  discharged : c.settled.openWork = false
  verified : Recovery.verified c.view.planned c.view.current c.issue c.report

variable {c : Cycle} {cat : List Workflow} {t : Ordered.State}

theorem service (h : authorized c) : Service c := by
  obtain ⟨tx,send,read,check⟩ := of_decide_eq_true h
  have start := (System.fenced_dispatch tx).1
  have env := (System.transmit_iff ..).mp tx
  simp only [System.enabled,Bool.and_eq_true,decide_eq_true_eq] at env
  have gate : c.view.ledger.target = c.gate := env.1.2.1
  have stored : c.afterSend = storeResult c.view.ledger
      (.transmit c.view.measured.demand) (.confirmed c.message) := by
    unfold Cycle.result at send
    simp only [Cycle.afterSend,tick,send]
    rw [start]
  have inspecting : request c.afterSend c.view.measured = .inspect c.message := by
    simp [stored,storeResult,request]
  have consumed : c.afterRead = storeResult c.afterSend (.inspect c.message)
      (.consumed c.message) := by
    unfold Cycle.result at read
    simp only [Cycle.afterRead,tick,read]
    rw [inspecting]
  have validating : request c.afterRead c.view.measured = .check c.message := by
    simp [consumed,storeResult,request]
  have closed : c.settled.openWork = false := by
    unfold Cycle.result at check
    simp only [Cycle.settled,tick,check]
    simp [storeResult,Ledger.openWork]
  simp only [Cycle.result,start,assess] at send
  split at send
  · rename_i sent
    obtain ⟨⟨sg,sa⟩,_⟩ := Bool.and_eq_true_iff.mp sent |>.imp_left of_decide_eq_true
    have sm := Result.confirmed.inj send
    simp only [Cycle.result,inspecting,assess] at read
    split at read
    · rename_i intake
      simp only [Delivery.matches,Bool.and_eq_true,decide_eq_true_eq,beq_iff_eq] at intake
      obtain ⟨⟨⟨ig,ia⟩,_⟩,im⟩ := intake
      simp only [Cycle.result,validating,assess] at check
      split at check
      · rename_i proof
        simp only [Delivery.matches,Cycle.checks,Bool.and_eq_true,decide_eq_true_eq,beq_iff_eq] at proof
        obtain ⟨⟨⟨⟨cg,ca⟩,_⟩,cm⟩,_,verified⟩ := proof
        simp only [consumed,stored,storeResult,List.length_cons,gate] at ig ia cg ca
        exact ⟨tx,gate,⟨sg.trans gate,sm,sa⟩,⟨ig,im,ia⟩,⟨cg,cm,ca⟩,closed,verified⟩
      · contradiction
    · contradiction
  · contradiction

/-- Producers can only replay a uniquely registered program and the
corresponding immutable document, version and declared workflow identity. -/
def registered (catalog : List Workflow) (c : Cycle) : Bool :=
  match catalog.filter (·.id == c.issue.key.workflow) with
  | [w] => decide (c.report.completion.definition.code = w.code ∧
      c.report.completion.definition.document.compress = w.document.compress ∧
      c.issue.key.version = w.version)
  | _ => false

def produce (catalog : List Workflow) (c : Cycle) : Option Recovery.Queue :=
  if authorized c && registered catalog c then
    Recovery.advance c.view.planned c.view.current c.issue c.report
  else none

/-- Only the last, original consumer can issue the catalog-bound close. -/
def step (catalog : List Workflow) (c : Cycle) : Option Ordered.State :=
  if authorized c && decide (c.view.current.queue.pending = [c.issue]) then
    c.view.current.state.head.bind fun x =>
      System.applyRequest catalog c.view.current.state (Recovery.closeRequest c.view.current x c.report)
  else none

theorem projects (h : step cat c = some t) :
    Service c ∧ Recovery.finish c.view.planned c.view.current c.issue c.report = some t ∧
    ∃ x, c.view.current.state.head = some x ∧
      System.applyRequest cat c.view.current.state
        (Recovery.closeRequest c.view.current x c.report) = some t := by
  unfold step at h
  split at h
  · rename_i grant
    obtain ⟨permit,last⟩ := Bool.and_eq_true_iff.mp grant
    obtain ⟨x,head,closed⟩ := Option.bind_eq_some_iff.mp h
    have ok := service permit
    refine ⟨ok,?_,x,head,closed⟩
    simp only [Recovery.finish,ok.verified,last,Bool.and_self,ite_true,head,Option.bind_some]
    exact System.projects closed
  · contradiction

/-- Exact movement of the completed item from pending to accepted. -/
theorem advances (h : step cat c = some t) :
    ∃ x, c.view.current.state.pending = x :: t.pending ∧
      t.accepted = c.view.current.state.accepted ++ [x] ∧ t.active = none ∧
      c.issue.key.workUnit = x.id ∧ c.issue.scope.acceptance = x.acceptance ∧
      c.issue.scope.repository = t.plan.repository ∧ c.issue.scope.planRevision = t.plan.revision := by
  obtain ⟨_,_,x,head,act⟩ := projects h
  have took := System.projects act
  have auth := (Ordered.close_certified took (r := c.report.completion) rfl).1
  simp only [Ordered.authorizedAt,Bool.and_eq_true,decide_eq_true_eq] at auth
  obtain ⟨_,_,unit,_,_,repo,rev,_,_,_,_,_,condition⟩ := auth
  obtain ⟨tail,first⟩ := List.head?_eq_some_iff.mp head
  unfold Ordered.submit at took
  split at took
  · cases took
    exact ⟨x,by change _ = x :: c.view.current.state.pending.tail; rw [first]; rfl,
      rfl,rfl,unit,condition,repo,rev⟩
  · contradiction

theorem history (h : step cat c = some t) {s : Ordered.State}
    (previous : System.History cat s c.view.current.state) :
    System.History cat s t := by
  obtain ⟨_,_,_,_,done⟩ := projects h
  exact .step previous done

theorem invalidated (h : step cat c = some t) (x : Ordered.Item) :
    Ordered.submit t (Recovery.closeRequest c.view.current x c.report) = none := by
  obtain ⟨_,_,_,_,done⟩ := projects h
  exact Ordered.stale (System.projects done) (Nat.le_refl _)

/-- Lifting a producer chain to supervised operations preserves every
producer check. Each new observation is checked against the remaining
queue, using the same repository head. -/
inductive Producers (catalog : List Workflow) : Nat → Recovery.Frame → Recovery.Frame → Prop where
  | start (f : Recovery.Frame) : Producers catalog 0 f f
  | next {n : Nat} {f : Recovery.Frame} {c : Cycle} {q : Recovery.Queue} :
      Producers catalog n f c.view.planned → produce catalog c = some q →
      Producers catalog (n+1) f {c.view.current with queue := q}

theorem producer {q : Recovery.Queue} (h : produce cat c = some q) :
    Service c ∧ Recovery.advance c.view.planned c.view.current c.issue c.report = some q ∧
    c.view.current.queue.pending = c.issue :: q.pending ∧ q.pending ≠ [] := by
  unfold produce at h
  split at h
  · rename_i grant
    obtain ⟨_,eq,more,_⟩ := Recovery.rank_decreases h
    exact ⟨service (Bool.and_eq_true_iff.mp grant).1,h,eq,more⟩
  · contradiction

theorem producer_catalog {q : Recovery.Queue} (h : produce cat c = some q) :
    ∃ w ∈ cat, cat.filter (·.id == c.issue.key.workflow) = [w] ∧
      c.report.completion.definition.code = w.code ∧
      c.report.completion.definition.document.compress = w.document.compress ∧
      c.issue.key.version = w.version := by
  unfold produce at h
  split at h
  · rename_i grant
    have ok := (Bool.and_eq_true_iff.mp grant).2
    unfold registered at ok
    split at ok
    · rename_i w found
      have member : w ∈ cat := (List.mem_filter.mp
        (show w ∈ cat.filter (·.id == c.issue.key.workflow) from
          found.symm ▸ List.mem_singleton_self _)).1
      exact ⟨w,member,found,of_decide_eq_true ok⟩
    · contradiction
  · contradiction

theorem Producers.projects {n : Nat} {f g : Recovery.Frame} (path : Producers cat n f g) :
    Recovery.Steps n f g := by
  induction path with
  | start => exact .start _
  | next _ h ih => exact .next ih (producer h).2.1

theorem exhausted {n : Nat} {f : Recovery.Frame} (path : Producers cat n f c.view.planned)
    (h : step cat c = some t) :
    n + 1 = f.queue.pending.length ∧
    f.queue.pending.getLast? = some c.issue ∧
    f.state = c.view.current.state ∧ System.History cat f.state t := by
  obtain ⟨svc,done,_⟩ := projects h
  obtain ⟨_,last,state⟩ := Recovery.steps_rank path.projects
  obtain ⟨same,queue,_⟩ := Recovery.recheck_iff.mp (Recovery.verified_iff.mp svc.verified).1
  have final := (Recovery.finish_certified done).2.1
  have fixed := state.symm.trans same
  refine ⟨Recovery.no_early_finish path.projects done,?_,fixed,?_⟩
  · rw [← last,queue,final]; rfl
  · rw [fixed]; exact history h .initial

/-- A certificate for an individual authored workflow ties its actual
managed execution to the same accepted publication and ledger entries. -/
structure Certified (w : Workflow) (c : Cycle) (t : Ordered.State) : Prop where
  supervision : Service c
  consumer : Recovery.finish c.view.planned c.view.current c.issue c.report = some t
  ordered : System.History [w] c.view.current.state t
  assignment : c.view.current.state.active = some c.issue
  intake : c.report.intake = Evidence.instruction c.issue c.message
  evidence : Evidence.Accepted c.report.completion.subject c.report.completion.evidence
  program : c.report.completion.definition.code = w.code
  actual : ∃ rs, Execution.replay
    (Execution.start w.code (Completion.environment c.report.completion.trace.1)) rs =
      some c.report.completion.session.cursor ∧
      Evidence.Closed c.report.completion.session ∧
      c.report.completion.session.ticket = c.report.completion.evidence.ticket
  advanced : ∃ x, c.view.current.state.pending = x :: t.pending ∧
    t.accepted = c.view.current.state.accepted ++ [x] ∧ t.active = none ∧
    c.issue.key.workUnit = x.id ∧ c.issue.scope.acceptance = x.acceptance ∧
    c.issue.scope.repository = t.plan.repository ∧ c.issue.scope.planRevision = t.plan.revision

theorem single {w : Workflow} (h : step [w] c = some t) : Certified w c t := by
  obtain ⟨svc,done,_,_,act⟩ := projects h
  obtain ⟨_,_,active,_⟩ := Recovery.finish_certified done
  obtain ⟨_,_,_,intake,_⟩ := Recovery.verified_operation svc.verified
  obtain ⟨code,evidence,_⟩ := System.single_closure act (r := c.report.completion) rfl
  obtain ⟨u,mem,rs,replay,closed,ticket,_⟩ := System.actual_run act (r := c.report.completion) rfl
  rw [List.mem_singleton.mp mem] at replay
  exact ⟨svc,done,history h .initial,active,intake,evidence,code,⟨rs,replay,closed,ticket⟩,
    advances h⟩

/-- Completeness of the supervisor integration. Valid provider reports
require no discretionary acknowledgement after certification. -/
theorem authorize_complete
    (tx : System.transmit c.view = some c.issue)
    (cert : Recovery.verified c.view.planned c.view.current c.issue c.report)
    (sent : c.sent.gate = c.gate ∧ c.sent.message = c.message ∧
      c.sent.attempt = c.view.ledger.history.length)
    (read : c.read.gate = c.gate ∧ c.read.message = c.message ∧
      c.read.attempt = c.view.ledger.history.length + 1)
    (checked : c.checked.gate = c.gate ∧ c.checked.message = c.message ∧
      c.checked.attempt = c.view.ledger.history.length + 2) :
    authorized c := by
  have env := (System.transmit_iff ..).mp tx
  simp only [System.enabled,Bool.and_eq_true,decide_eq_true_eq] at env
  have gate : c.view.ledger.target = c.gate := env.1.2.1
  have start := (System.fenced_dispatch tx).1
  have msg : Management.supplied c.message :=
    (Evidence.authorize_iff.mp (Recovery.verified_iff.mp cert).2.2.1).2.1
  obtain ⟨sg,sm,sa⟩ := sent
  obtain ⟨rg,rm,ra⟩ := read
  obtain ⟨cg,cm,ca⟩ := checked
  have delivered : c.result c.view.ledger (.delivery c.sent) = .confirmed c.message := by
    simp [Cycle.result,start,assess,Delivery.matches,sg,sm,sa,gate,msg]
  have stored : c.afterSend = storeResult c.view.ledger
      (.transmit c.view.measured.demand) (.confirmed c.message) := by
    unfold Cycle.result at delivered
    simp only [Cycle.afterSend,tick,delivered]
    rw [start]
  have inspecting : request c.afterSend c.view.measured = .inspect c.message := by
    simp [stored,storeResult,request]
  have intake : c.result c.afterSend (.applied c.read) = .consumed c.message := by
    simp only [Cycle.result,inspecting,assess]
    simp [Delivery.matches,rg,rm,ra,stored,storeResult,gate,msg]
  have consumed : c.afterRead = storeResult c.afterSend (.inspect c.message)
      (.consumed c.message) := by
    unfold Cycle.result at intake
    simp only [Cycle.afterRead,tick,intake]
    rw [inspecting]
  have validating : request c.afterRead c.view.measured = .check c.message := by
    simp [consumed,storeResult,request]
  apply decide_eq_true
  refine ⟨tx,delivered,intake,?_⟩
  simp only [Cycle.result,validating,assess]
  have same : c.report.delivery.message = c.message := rfl
  simp [Delivery.matches,cg,cm,ca,consumed,stored,storeResult,gate,msg,Cycle.checks,cert,same]

theorem authorized_iff : authorized c ↔ Service c :=
  ⟨service,fun s => authorize_complete s.dispatched s.verified s.sent s.read s.checked⟩

theorem step_iff :
    step cat c = some t ↔ Service c ∧ c.view.current.queue.pending = [c.issue] ∧
      ∃ x, c.view.current.state.head = some x ∧
        System.applyRequest cat c.view.current.state
          (Recovery.closeRequest c.view.current x c.report) = some t := by
  constructor
  · intro h
    obtain ⟨svc,ok,close⟩ := projects h
    exact ⟨svc,(Recovery.finish_certified ok).2.1,close⟩
  · rintro ⟨svc,last,x,head,done⟩
    simp [step,authorized_iff.mpr svc,last,head,done]

end OpenMath.Discharge
