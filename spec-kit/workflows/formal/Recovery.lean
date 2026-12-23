import Evidence
import Ordered

/-!
One decision per repository. A controller round acts on the current task
and its required producer only. Completion of another repository, a planned
action and mere agent presence do not supply receipts.
-/

namespace OpenMath.Recovery

/- A first-order guard language. Python and TLA+ consume the same ordered
   literals and parameter names as the executable Lean predicates. -/

private inductive Test where
  | headMatches (head subject : String)
  | flag (key : String) (value positive : Bool)

private def Test.check : Test → Bool
  | .headMatches h s => h != "" && s == h
  | .flag _ v b => v == b

private def Test.arguments : Test → List (String × String)
  | .headMatches .. => [("head", "str"), ("subject", "str")]
  | .flag k .. => [(k, "bool")]

private def Test.text (tla : Bool) : Test → String
  | .headMatches .. => if tla then "head # \"\" /\\ subject = head" else "bool(head) and subject == head"
  | .flag k _ true => k
  | .flag k _ false => (if tla then "~" else "not ") ++ k

private def authorization (h s : String) (b q l p : Bool) : List Test :=
  [.headMatches h s, .flag "busy" b false, .flag "queued" q false,
   .flag "limited" l false, .flag "prior_action" p false]

private def service (e s x d m : Bool) : List Test :=
  [.flag "eligible" e true, .flag "success" s true, .flag "exact_holder" x true,
   .flag "delivered" d true, .flag "message" m true]

private def continuation (a i e u : Bool) : List Test :=
  [.flag "assigned" a true, .flag "own_input" i true,
   .flag "external" e false, .flag "unresolved" u false]

def authorized (head subject : String) (busy queued limited priorAction : Bool) : Bool :=
  (authorization head subject busy queued limited priorAction).all Test.check

def delivered (eligible success exactHolder received message : Bool) : Bool :=
  (service eligible success exactHolder received message).all Test.check

def canResume (assigned ownInput external unresolved : Bool) : Bool :=
  (continuation assigned ownInput external unresolved).all Test.check

private def definitions (isTla : Bool) : String :=
  let define := fun (py tl : String) (tests : List Test) =>
    let args := (tests.flatMap Test.arguments).map fun (n,ty) => if isTla then n else n ++ ": " ++ ty
    let name := if isTla then tl else "def " ++ py
    let intro := if isTla then ") ==\n    " else ") -> bool:\n    return "
    name ++ "(" ++ String.intercalate ", " args ++ intro ++
      String.intercalate (if isTla then " /\\ " else " and ") (tests.map (Test.text isTla))
  String.intercalate (if isTla then "\n\n" else "\n\n\n") [
    define "authorized" "Authorized" (authorization "" "" false false false false),
    define "delivery" "Delivery" (service false false false false false),
    define "can_resume" "CanResume" (continuation false false false false)]

def python : String := definitions false ++ "\n\n\n"
def tla : String := definitions true ++ "\n"

theorem authorized_iff {h s : String} {b q l p : Bool} :
    authorized h s b q l p ↔
      h ≠ "" ∧ s = h ∧ b = false ∧ q = false ∧ l = false ∧ p = false := by
  simp [authorized, authorization, Test.check, and_assoc]

theorem delivery_iff {e s x d m : Bool} :
    delivered e s x d m ↔ e ∧ s ∧ x ∧ d ∧ m := by
  simp [delivered, service, Test.check]

theorem resume_iff {a i e u : Bool} :
    canResume a i e u ↔ a ∧ i ∧ e = false ∧ u = false := by
  simp [canResume, continuation, Test.check]

open Evidence

/-- A positive exit alone is insufficient. A received message additionally
has to belong to this exact commission, holder and instruction. -/
structure Receipt where
  commission : Commission
  target : Address
  request : File
  outcome : Delivery
  status : Nat
  deriving DecidableEq, Repr

def Receipt.message (r : Receipt) : String :=
  match r.outcome with
  | .delivered m => m
  | _ => ""

def credit (eligible : Bool) (p : Commission) (r : Receipt) : Bool :=
  delivered eligible (r.status == 0)
    (decide (r.commission = p ∧ r.target = p.scope.address ∧ r.request = p.scope.request))
    (decide (r.outcome = .delivered r.message)) (Management.supplied r.message)

theorem service_iff {eligible : Bool} {p : Commission} {r : Receipt} :
    credit eligible p r ↔ eligible ∧ r.status = 0 ∧
    r.commission = p ∧ r.target = p.scope.address ∧ r.request = p.scope.request ∧
    r.outcome = .delivered r.message ∧ Management.supplied r.message := by
  simp [credit, delivery_iff, and_assoc]

theorem uncertain_unserved {eligible : Bool} {p : Commission} {r : Receipt}
    (h : r.outcome = .unknown ∨ r.outcome = .failed ∨ r.outcome = .skipped) :
    credit eligible p r = false := by
  apply Bool.eq_false_iff.mpr
  intro ok
  have success := (service_iff.mp ok).2.2.2.2.2.1
  rcases h with h|h|h <;> rw [h] at success <;> contradiction

theorem stale_unserved {eligible : Bool} {p : Commission} {r : Receipt}
    (h : r.commission.scope.generation ≠ p.scope.generation) : credit eligible p r = false := by
  exact Bool.eq_false_iff.mpr fun k =>
    h (congrArg (fun c => c.scope.generation) (service_iff.mp k).2.2.1)

theorem exact_provider {eligible : Bool} {p : Commission} {r : Receipt}
    (h : credit eligible p r) :
    r.target = p.scope.address ∧ r.commission.scope.checkout = p.scope.checkout ∧
    r.request = p.scope.request := by
  obtain ⟨_,_,eq,a,b,_⟩ := service_iff.mp h
  exact ⟨a, congrArg (fun c => c.scope.checkout) eq,b⟩

/- Prerequisite plans are the finite, ordered, transitive input closure of
   the head. All prerequisite operations are bound to that head. The only
   way of moving the cursor is verification at the original consumer. -/

def product (p : Commission) : Required :=
  ⟨p.key.workUnit, p.scope.planRevision, p.scope.checker⟩

def chain (known : List Required) : List Commission → Bool
  | [] => true
  | p :: ps =>
    p.valid && !(known.map Required.id).contains p.key.workUnit &&
    p.scope.inputs.all known.contains &&
    (ps.isEmpty || ps.any (fun later => later.scope.inputs.contains (product p))) &&
    chain (product p :: known) ps

theorem chain_step {known : List Required} {p : Commission} {ps : List Commission} :
    chain known (p :: ps) ↔
    p.valid ∧ p.key.workUnit ∉ known.map Required.id ∧
    (∀ i ∈ p.scope.inputs, i ∈ known) ∧
    (ps = [] ∨ ∃ consumer ∈ ps, product p ∈ consumer.scope.inputs) ∧
    chain (product p :: known) ps := by
  simp [chain, and_assoc]

theorem no_recursive_producer {known : List Required} {p : Commission} {ps : List Commission}
    (ok : chain known (p :: ps)) (q : Commission) (hq : q ∈ ps) :
    q.key.workUnit ≠ p.key.workUnit := by
  suffices ∀ (xs : List Commission) (ks : List Required), chain ks xs →
      q ∈ xs → q.key.workUnit ∉ ks.map Required.id by
    have fresh := this ps (product p :: known) (chain_step.mp ok).2.2.2.2 hq
    exact fun h => fresh (List.mem_cons.mpr (.inl h))
  intro xs
  induction xs with
  | nil => simp
  | cons c cs ih =>
    intro ks cert hm
    obtain ⟨_,h,_,_,tail⟩ := chain_step.mp cert
    rcases List.mem_cons.mp hm with rfl|inTail
    · exact h
    · exact fun mem => ih _ tail inTail (List.mem_cons_of_mem _ mem)

theorem no_circular_input {known : List Required} {p : Commission} {ps : List Commission}
    (ok : chain known (p :: ps)) {i : Required} (h : i ∈ p.scope.inputs)
    {q : Commission} (hq : q ∈ p :: ps) : i.id ≠ q.key.workUnit := by
  have mem := (chain_step.mp ok).2.2.1 i h
  suffices ∀ (xs : List Commission) (ks : List Required), chain ks xs →
      q ∈ xs → i ∈ ks → i.id ≠ q.key.workUnit from this _ _ ok hq mem
  intro xs
  induction xs with
  | nil => simp
  | cons c cs ih =>
    intro ks cert hm hi
    obtain ⟨_,fresh,_,_,tail⟩ := chain_step.mp cert
    rcases List.mem_cons.mp hm with rfl|inTail
    · exact fun he => fresh (List.mem_map.mpr ⟨i,hi,he⟩)
    · exact ih _ tail inTail (List.mem_cons_of_mem _ hi)

theorem necessary_producer {known : List Required} {p q : Commission}
    {ps : List Commission} (ok : chain known (p :: q :: ps)) :
    ∃ consumer ∈ q :: ps, product p ∈ consumer.scope.inputs := by
  exact (chain_step.mp ok).2.2.2.1.resolve_left (by simp)

def head (s : Ordered.State) : String := (s.head.map Ordered.Item.id).getD ""

def eligible (s : Ordered.State) (subject : String) (busy queued limited priorAction : Bool) : Bool :=
  authorized (head s) subject busy queued limited priorAction

theorem eligible_head {s : Ordered.State} {subject : String} {b q l a : Bool}
    (admitted : eligible s subject b q l a) :
    ∃ x, s.head = some x ∧ x.id = subject := by
  obtain ⟨nonempty,same,_⟩ := authorized_iff.mp admitted
  cases h : s.head with
  | none => simp [head,h] at nonempty
  | some x => exact ⟨x,rfl,by simpa [head,h] using same.symm⟩

/-- The initial known inputs are authenticated observations. Pending work
is a frozen sequence of producer operations followed by its sole consumer.
This is an internal procedure of the current task. A different task in
the plan can never be used as a producer. -/
structure Queue where
  known : List Required
  pending : List Commission
  deriving Repr, DecidableEq

def subordinate (s : Ordered.State) (root p : Commission) : Bool :=
  decide (p = root ∨
    (p.key.workUnit ∉ s.plan.order.map Ordered.Item.id ∧
     p.scope.repository = root.scope.repository ∧
     p.scope.planRevision = root.scope.planRevision ∧
     p.scope.checkout = root.scope.checkout ∧
     p.scope.address = root.scope.address ∧
     p.scope.generation = root.scope.generation ∧
     p.key.authority = root.key.authority))

def bound (s : Ordered.State) (root : Commission) (q : Queue) : Bool :=
  chain q.known q.pending &&
  decide (q.pending.getLast? = some root ∧
    root.scope.repository = s.plan.repository ∧ root.scope.planRevision = s.plan.revision ∧
    root.scope.generation = s.epoch ∧ s.phase = .running) &&
  q.pending.all (subordinate s root) &&
  q.known.all (fun i => !(s.pending.map Ordered.Item.id).contains i.id) &&
  s.head.any (fun x => Ordered.authorizedAt s.plan s.epoch x root)

theorem bound_iff {s : Ordered.State} {root : Commission} {q : Queue} :
    bound s root q ↔
      chain q.known q.pending ∧ q.pending.getLast? = some root ∧
      root.scope.repository = s.plan.repository ∧ root.scope.planRevision = s.plan.revision ∧
      root.scope.generation = s.epoch ∧ s.phase = .running ∧
      (∀ p ∈ q.pending, subordinate s root p) ∧
      (∀ i ∈ q.known, i.id ∉ s.pending.map Ordered.Item.id) ∧
      s.head.any (fun x => Ordered.authorizedAt s.plan s.epoch x root) := by
  simp [bound,and_assoc]

theorem no_other_task {s : Ordered.State} {root p : Commission} {q : Queue}
    (h : bound s root q) (mem : p ∈ q.pending) (other : p ≠ root) :
    p.key.workUnit ∉ s.plan.order.map Ordered.Item.id ∧
    p.scope.repository = root.scope.repository ∧
    p.scope.planRevision = root.scope.planRevision ∧
    p.scope.checkout = root.scope.checkout ∧ p.scope.address = root.scope.address ∧
    p.scope.generation = root.scope.generation ∧ p.key.authority = root.key.authority := by
  exact (of_decide_eq_true ((bound_iff.mp h).2.2.2.2.2.2.1 p mem)).resolve_left other

theorem preserves_consumer {s : Ordered.State} {root p q : Commission}
    {known : List Required} {ps : List Commission}
    (v : Ordered.Valid s) (ok : bound s root ⟨known,p::q::ps⟩) :
    bound s root ⟨product p :: known,q::ps⟩ := by
  obtain ⟨c,last,repo,rev,epoch,phase,inside,knownOk,authority⟩ := bound_iff.mp ok
  have tail : (q::ps).getLast? = some root := by simpa only [List.getLast?_cons_cons] using last
  have rootMem : root ∈ q::ps := by
    obtain ⟨ys,h⟩ := List.getLast?_eq_some_iff.mp tail
    simp [h]
  have other : p ≠ root := fun eq =>
    no_recursive_producer c root rootMem (by rw [eq])
  have outside := (no_other_task ok (List.mem_cons_self ..) other).1
  rw [← v.inventory,List.map_append] at outside
  apply bound_iff.mpr
  refine ⟨(chain_step.mp c).2.2.2.2,tail,repo,rev,epoch,phase,
    fun x hx => inside x (List.mem_cons_of_mem _ hx),?_,authority⟩
  intro i hi
  rcases List.mem_cons.mp hi with rfl|mem
  · exact fun h => outside (List.mem_append_right _ h)
  · exact knownOk i mem

/-- Observations are made independently for each repository, again at the
point of effect. The actor is obtained from the actual holder of the head. -/
structure Frame where
  state : Ordered.State
  observed : Ordered.Observation
  queue : Queue
  busy : Bool
  queued : Bool
  limited : Bool
  priorAction : Bool

def ready (f : Frame) (root : Commission) : Bool :=
  decide (f.state.active = some root) &&
  eligible f.state root.key.workUnit f.busy f.queued f.limited f.priorAction &&
  (Ordered.reconcile f.state f.observed).isOk && bound f.state root f.queue

def select (f : Frame) : Option Commission :=
  f.state.active.bind fun root =>
    if ready f root then f.queue.pending.head? else none

theorem ready_iff {f : Frame} {root : Commission} :
    ready f root ↔ f.state.active = some root ∧
      head f.state ≠ "" ∧ root.key.workUnit = head f.state ∧
      f.busy = false ∧ f.queued = false ∧ f.limited = false ∧ f.priorAction = false ∧
      Ordered.reconcile f.state f.observed = .ok () ∧ bound f.state root f.queue := by
  cases h : Ordered.reconcile f.state f.observed <;>
    simp [ready,eligible,authorized_iff,h, Except.isOk, Except.toBool, and_assoc]

theorem select_iff {f : Frame} {p : Commission} :
    select f = some p ↔
    (∃ root, ready f root) ∧ f.queue.pending.head? = some p := by
  constructor
  · intro h
    unfold select at h
    obtain ⟨root,_,k⟩ := Option.bind_eq_some_iff.mp h
    split at k
    · exact ⟨⟨root,by assumption⟩,k⟩
    · contradiction
  · rintro ⟨⟨root,h⟩,first⟩
    simp [select,(ready_iff.mp h).1,h,first]

theorem assigned_first {f : Frame} {p : Commission} (ok : select f = some p) :
    ∃ root, f.state.active = some root ∧ root.key.workUnit = head f.state ∧
      f.state.holder = some p.scope.address.session ∧
      p.scope.address.session ∈ f.observed.live ∧ p.valid ∧
      (∀ i ∈ p.scope.inputs, i ∈ f.queue.known) ∧
      (p = root ∨ ∃ consumer ∈ f.queue.pending.tail, product p ∈ consumer.scope.inputs) := by
  obtain ⟨⟨root,h⟩,first⟩ := select_iff.mp ok
  obtain ⟨active,_,subject,_,_,_,_,reconciled,ok⟩ := ready_iff.mp h
  obtain ⟨ps,pending⟩ := List.head?_eq_some_iff.mp first
  obtain ⟨chainOk,last,_,_,_,_,sub,_⟩ := bound_iff.mp ok
  have holder : f.state.holder = some p.scope.address.session := by
    have own : p.scope.address = root.scope.address := by
      by_cases eq : p = root
      · rw [eq]
      · exact (no_other_task ok (by simp [pending]) eq).2.2.2.2.1
    simp [Ordered.State.holder,active,own]
  have live := (Ordered.reconciled reconciled).2.2.2.2.2.2 _ holder
  rw [pending] at chainOk last ⊢
  obtain ⟨valid,_,inputs,necessary,_⟩ := chain_step.mp chainOk
  refine ⟨root,active,subject,holder,live,valid,inputs,?_⟩
  rcases necessary with rfl|used
  · exact Or.inl (by simpa using last)
  · exact Or.inr used

theorem no_wait_command {f : Frame}
    (hold : f.busy ∨ f.queued ∨ f.limited ∨ f.priorAction ∨ f.state.active = none ∨
      (Ordered.reconcile f.state f.observed).isOk = false) : select f = none := by
  cases h : select f with
  | none => rfl
  | some p =>
    obtain ⟨⟨root,ok⟩,_⟩ := select_iff.mp h
    obtain ⟨a,_,_,b,q,l,x,r,_⟩ := ready_iff.mp ok
    simp [b,q,l,x,a,r,Except.isOk,Except.toBool] at hold

/-- Pointwise execution has no global capacity parameter, sorting or truncation.
Other arrivals, failed gates and their administrative costs cannot displace a
ready producer, even once. -/
def round {ι : Type} (frames : ι → Frame) (i : ι) : Option Commission := select (frames i)

theorem all_ready {ι : Type} (fs : ι → Frame) (i : ι) {root : Commission}
    (ok : ready (fs i) root) :
    ∃ p, round fs i = some p ∧ ∀ q, round fs i = some q → q = p := by
  have last := (bound_iff.mp (ready_iff.mp ok).2.2.2.2.2.2.2.2).2.1
  cases h : (fs i).queue.pending with
  | nil => simp [h] at last
  | cons p ps =>
    have chosen : round fs i = some p := select_iff.mpr ⟨⟨_,ok⟩,by simp [h]⟩
    exact ⟨p,chosen,fun q hq => Option.some.inj (hq.symm.trans chosen)⟩

theorem no_displacement {ι : Type} {fs gs : ι → Frame} {i : ι} (same : fs i = gs i) :
    round fs i = round gs i := congrArg select same

def recheck (planned observed : Frame) (p : Commission) : Bool :=
  decide (planned.state = observed.state ∧ planned.queue = observed.queue ∧
    select planned = some p ∧ select observed = some p)

theorem recheck_iff {f g : Frame} {p : Commission} :
    recheck f g p ↔ f.state = g.state ∧ f.queue = g.queue ∧
      select f = some p ∧ select g = some p := by simp [recheck]

/-- A transport response, intake of the current instruction, and successful
use by the consumer are separate events. The first two can never consume a
producer. A refusal, skip or unknown response leaves the entire queue due. -/
inductive Status where
  | skipped | unresolved | transported | applied
  deriving DecidableEq, Repr

structure Report where
  delivery : Receipt
  intake : List Observation
  completion : Ordered.Receipt

def status (planned observed : Frame) (p : Commission)
    (r : Receipt) (seen : List Observation) : Status :=
  if recheck planned observed p then
    if credit true p r then
      if authorize p r.message seen then .applied else .transported
    else .unresolved
  else .skipped

theorem applied_iff {f g : Frame} {p : Commission} {r : Receipt} {xs : List Observation} :
    status f g p r xs = .applied ↔ recheck f g p ∧ credit true p r ∧
      authorize p r.message xs := by
  unfold status
  split <;> simp_all
  split <;> simp_all

theorem unconfirmed_isolated {f g : Frame} {p : Commission} {r : Receipt}
    (admitted : recheck f g p)
    (h : r.outcome = .unknown ∨ r.outcome = .failed ∨ r.outcome = .skipped)
    (seen : List Observation) : status f g p r seen = .unresolved := by
  simp [status,admitted,uncertain_unserved h]

def verified (f g : Frame) (p : Commission) (r : Report) : Bool :=
  let c := r.completion
  decide (status f g p r.delivery r.intake = .applied ∧
    c.subject.issue = p ∧ c.evidence.message = r.delivery.message ∧
    c.definition.id = p.key.workflow ∧ c.definition.version = p.key.version) &&
  sealRun c.session c.subject c.evidence && Completion.certifies c.definition c.trace

theorem verified_iff {f g : Frame} {p : Commission} {r : Report} :
    verified f g p r ↔
      recheck f g p ∧ credit true p r.delivery ∧
      authorize p r.delivery.message r.intake ∧
      r.completion.subject.issue = p ∧ r.completion.evidence.message = r.delivery.message ∧
      r.completion.definition.id = p.key.workflow ∧
      r.completion.definition.version = p.key.version ∧
      sealRun r.completion.session r.completion.subject r.completion.evidence ∧
      Completion.certifies r.completion.definition r.completion.trace := by
  simp only [verified,Bool.and_eq_true,decide_eq_true_eq,applied_iff,and_assoc]

theorem verified_operation {f g : Frame} {p : Commission} {r : Report}
    (ok : verified f g p r) :
    select f = some p ∧ select g = some p ∧ r.delivery.commission = p ∧
    r.intake = instruction p r.delivery.message ∧ r.completion.subject.issue = p ∧
    r.completion.evidence.observations = protocol r.completion.subject r.delivery.message ∧
    Completion.Successful r.completion.definition := by
  obtain ⟨again,receipt,intake,issue,message,_,_,sealed,path⟩ := verified_iff.mp ok
  obtain ⟨_,_,before,now⟩ := recheck_iff.mp again
  exact ⟨before,now,(service_iff.mp receipt).2.2.1,(authorize_iff.mp intake).2.2,
    issue,by rw [← message]; exact (seal_sound sealed).2.2.trace,Completion.sound _ path⟩

/-- Internal producers alone use this transition. The final consumer has
to close through Ordered.submit with its original declared workflow. -/
def advance (f g : Frame) (p : Commission) (r : Report) : Option Queue :=
  if verified f g p r && !g.queue.pending.tail.isEmpty then
    some ⟨product p :: g.queue.known,g.queue.pending.tail⟩
  else none

theorem advance_iff {f g : Frame} {p : Commission} {r : Report} {q : Queue} :
    advance f g p r = some q ↔ verified f g p r ∧
      ∃ next rest, g.queue.pending = p::next::rest ∧
        q = ⟨product p :: g.queue.known,next::rest⟩ := by
  constructor
  · unfold advance
    split
    · rename_i ok
      obtain ⟨cert,nonempty⟩ := Bool.and_eq_true_iff.mp ok
      obtain ⟨tail,first⟩ := List.head?_eq_some_iff.mp
        (select_iff.mp (verified_operation cert).2.1).2
      cases tail with
      | nil => simp [first] at nonempty
      | cons x xs =>
        intro h
        exact ⟨cert,x,xs,first,by simpa [first] using (Option.some.inj h).symm⟩
    · simp
  · rintro ⟨cert,x,xs,first,rfl⟩
    simp [advance,cert,first]

theorem still_due {f g : Frame} {p : Commission} {r : Report}
    (no : status f g p r.delivery r.intake ≠ .applied) : advance f g p r = none := by
  have absent : verified f g p r = false := Bool.eq_false_iff.mpr fun ok =>
    no (applied_iff.mpr ⟨(verified_iff.mp ok).1,(verified_iff.mp ok).2.1,(verified_iff.mp ok).2.2.1⟩)
  simp [advance,absent]

theorem rank_decreases {f g : Frame} {p : Commission} {r : Report} {q : Queue}
    (took : advance f g p r = some q) :
    q.pending.length + 1 = g.queue.pending.length ∧
    g.queue.pending = p :: q.pending ∧ q.pending ≠ [] ∧
    q.pending.getLast? = g.queue.pending.getLast? := by
  obtain ⟨_,x,xs,first,rfl⟩ := advance_iff.mp took
  simp [first]

theorem next_producer {f g : Frame} {p root : Commission} {r : Report} {q : Queue}
    (v : Ordered.Valid g.state) (ok : ready g root) (took : advance f g p r = some q) :
    ready { g with queue := q } root ∧
    ∃ x, select { g with queue := q } = some x ∧ x.key.workUnit ≠ p.key.workUnit := by
  obtain ⟨cert,x,xs,first,rfl⟩ := advance_iff.mp took
  obtain ⟨a,b,c,d,e,l,h,k,plan⟩ := ready_iff.mp ok
  have before : bound g.state root ⟨g.queue.known, p::x::xs⟩ := by rw [← first]; exact plan
  have active := (ready_iff (f := {g with queue := ⟨product p :: g.queue.known,x::xs⟩})
    (root := root)).mpr ⟨a,b,c,d,e,l,h,k,preserves_consumer v before⟩
  exact ⟨active,x,select_iff.mpr ⟨⟨_,active⟩,rfl⟩,
    no_recursive_producer (bound_iff.mp before).1 x (List.mem_cons_self ..)⟩

/-- At the final boundary the ordinary repository state machine remains
the sole authority for consuming the head. -/
def closeRequest (g : Frame) (x : Ordered.Item) (r : Report) : Ordered.Request :=
  ⟨g.state.plan.repository,g.state.plan.revision,g.state.epoch,x,g.observed,.close r.completion⟩

def finish (f g : Frame) (p : Commission) (r : Report) : Option Ordered.State :=
  if verified f g p r && decide (g.queue.pending = [p]) then
    g.state.head.bind fun x => Ordered.submit g.state (closeRequest g x r)
  else none

theorem finish_certified {f g : Frame} {p : Commission} {r : Report} {t : Ordered.State}
    (ok : finish f g p r = some t) :
    verified f g p r ∧ g.queue.pending = [p] ∧ g.state.active = some p ∧
    ∃ x, g.state.head = some x ∧ Ordered.submit g.state (closeRequest g x r) = some t ∧
      r.completion.definition.document.compress = x.target.declaration ∧
      Completion.Successful r.completion.definition := by
  unfold finish at ok
  split at ok
  · rename_i h
    obtain ⟨cert,single⟩ := Bool.and_eq_true_iff.mp h
    obtain ⟨x,current,done⟩ := Option.bind_eq_some_iff.mp ok
    obtain ⟨_,active,_,_,doc,_⟩ := Ordered.close_certified done (r := r.completion) rfl
    have eq := (verified_iff.mp cert).2.2.2.1
    rw [eq] at active
    exact ⟨cert,of_decide_eq_true single,active,x,current,done,doc,(verified_operation cert).2.2.2.2.2.2⟩
  · contradiction

/-- Count accepted internal operations across fresh observations. This
relation deliberately preserves all pending work across skipped and
unresolved attempts by counting no transition for them. -/
inductive Steps : Nat → Frame → Frame → Prop where
  | start (f : Frame) : Steps 0 f f
  | next {n : Nat} {f g obs : Frame} {p : Commission} {r : Report} {q : Queue} :
      Steps n f g → advance g obs p r = some q → Steps (n+1) f {obs with queue := q}

theorem steps_rank {f g : Frame} {n : Nat} (path : Steps n f g) :
    g.queue.pending.length + n = f.queue.pending.length ∧
    g.queue.pending.getLast? = f.queue.pending.getLast? ∧ g.state = f.state := by
  induction path with
  | start => simp
  | @next n f g obs p r q _ took ih =>
    obtain ⟨cert,_⟩ := advance_iff.mp took
    obtain ⟨st,queue,_⟩ := recheck_iff.mp (verified_iff.mp cert).1
    obtain ⟨len,_,_,last⟩ := rank_decreases took
    change q.pending.length + (n+1) = _ ∧ q.pending.getLast? = _ ∧ obs.state = _
    rw [← queue] at len last
    exact ⟨by have := ih.1; omega,last.trans ih.2.1,st.symm.trans ih.2.2⟩

theorem steps_ready {f g : Frame} {n : Nat} {root : Commission}
    (v : Ordered.Valid f.state) (ok : ready f root) (path : Steps n f g) :
    ready g root := by
  induction path with
  | start => exact ok
  | @next n f g obs p r q prev took ih =>
    obtain ⟨cert,_⟩ := advance_iff.mp took
    obtain ⟨st,_,_,now⟩ := recheck_iff.mp (verified_iff.mp cert).1
    obtain ⟨⟨c,current⟩,_⟩ := select_iff.mp now
    have same : root = c := Option.some.inj <|
      (ready_iff.mp (ih v ok)).1.symm.trans (by rw [st]; exact (ready_iff.mp current).1)
    have valid : Ordered.Valid obs.state := by rw [← st,(steps_rank prev).2.2]; exact v
    rw [same]
    exact (next_producer valid current took).1

/-- On every successful producer transition the distance to the original
consumer strictly decreases. At that bound the *only* possible command is
the original consumer. No fairness or arrival bound is assumed. -/
theorem revisit_consumer {f g : Frame} {n : Nat} {root : Commission}
    (v : Ordered.Valid f.state) (ok : ready f root) (path : Steps n f g) :
    n < f.queue.pending.length ∧
      (n + 1 = f.queue.pending.length → select g = some root) := by
  have active := steps_ready v ok path
  have last := (bound_iff.mp (ready_iff.mp active).2.2.2.2.2.2.2.2).2.1
  have len := (steps_rank path).1
  obtain ⟨xs,ps⟩ := List.getLast?_eq_some_iff.mp last
  rw [ps,List.length_append,List.length_singleton] at len
  refine ⟨by omega, fun bound => ?_⟩
  have empty : xs = [] := List.length_eq_zero_iff.mp (by omega)
  exact select_iff.mpr ⟨⟨_,active⟩,by simp [ps,empty]⟩

theorem no_early_finish {f g h : Frame} {n : Nat} {p : Commission} {r : Report}
    {t : Ordered.State} (path : Steps n f g) (done : finish g h p r = some t) :
    n + 1 = f.queue.pending.length := by
  obtain ⟨cert,single,_⟩ := finish_certified done
  have same := (recheck_iff.mp (verified_iff.mp cert).1).2.1
  have len := (steps_rank path).1
  rw [same,single,List.length_singleton] at len
  omega

end OpenMath.Recovery
