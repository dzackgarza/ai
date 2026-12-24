import Completion
import Evidence

/-!
The plan is the explicit ordered inventory of one repository. Its order is
authoritative even when two elements have no dependency edge. The observed
checkbox projection, admission and recovery all use the same head.

Tasks that the plan gives to open agents are the exception. The planner has
already fixed their statements and checks, so nothing is learned from the tasks
written before them, and many agents finish them at the same time. They stand
apart from the order and wait only for their prerequisites.
-/

namespace OpenMath.Ordered

private def present (x : String) : Bool := !x.trimAscii.isEmpty

inductive Scan where
  | keep | select | outOfOrder
  deriving Repr, DecidableEq

def scanRule (pending checked : Bool) : Scan :=
  match pending, checked with
  | false, false => .select
  | true, true => .outOfOrder
  | _, _ => .keep

def scan (head : Option String) : List (String × Bool) → Except String (Option String)
  | [] => .ok head
  | (key, checked) :: rest =>
    match scanRule head.isSome checked with
    | .keep => scan head rest
    | .select => scan (some key) rest
    | .outOfOrder => .error ("Checked after an unfinished task: " ++ key)

def orderedHead (rows : List (String × Bool)) : Except String (Option String) :=
  if (rows.map Prod.fst).Nodup ∧ rows.all (fun row => present row.1) then scan none rows
  else .error "Duplicate or empty task identity"

section
variable {rows : List (String × Bool)} {key : String} {candidate : Option String}

theorem remaining_open :
    scan (some key) rows = .ok candidate ↔
      candidate = some key ∧ ∀ r ∈ rows, r.2 = false := by
  induction rows with
  | nil => simp only [scan, Except.ok.injEq, List.not_mem_nil, false_implies, implies_true, and_true]; exact eq_comm
  | cons row tail ih =>
    rcases row with ⟨k, _|_⟩ <;> simp [scan, scanRule, ih]

/-- A malformed sequence cannot be interpreted as an exhausted task list. -/
theorem checked_prefix :
    scan none rows = .ok candidate ↔
      ∃ done todo : List (String × Bool), rows = done ++ todo ∧
        (∀ r ∈ done, r.2 = true) ∧ (∀ r ∈ todo, r.2 = false) ∧
        candidate = todo.head?.map Prod.fst := by
  constructor
  · induction rows with
    | nil =>
      intro h
      exact ⟨[], [], rfl, by simp, by simp, (Except.ok.inj h).symm⟩
    | cons row tail ih =>
      rcases row with ⟨k, _|_⟩
      · intro h
        obtain ⟨head,rest⟩ := remaining_open.mp (show scan (some k) tail = .ok candidate from h)
        exact ⟨[], (k,false) :: tail, rfl, by simp, by simp only [List.forall_mem_cons]; exact ⟨trivial,rest⟩, head⟩
      · intro h
        obtain ⟨done,todo,eq,checked,unchecked,head⟩ := ih h
        exact ⟨(k,true) :: done, todo, by simp [eq], by simp only [List.forall_mem_cons]; exact ⟨trivial,checked⟩, unchecked, head⟩
  · rintro ⟨done,todo,rfl,hd,ht,rfl⟩
    induction done with
    | nil =>
      cases todo with
      | nil => rfl
      | cons row tail =>
        obtain ⟨k, f⟩ := row
        have e : f = false := ht (k,f) (by simp)
        subst f
        exact remaining_open.mpr ⟨rfl, fun r hr => ht r (List.mem_cons_of_mem _ hr)⟩
    | cons row tail ih =>
      obtain ⟨k, f⟩ := row
      have e : f = true := hd (k,f) (by simp)
      subst f
      exact ih (fun r hr => hd r (List.mem_cons_of_mem _ hr))

theorem ordered_head_exact :
    orderedHead rows = .ok candidate ↔ (rows.map Prod.fst).Nodup ∧
      (∀ r ∈ rows, present r.1) ∧
      ∃ done todo : List (String × Bool), rows = done ++ todo ∧
        (∀ r ∈ done, r.2 = true) ∧ (∀ r ∈ todo, r.2 = false) ∧
        candidate = todo.head?.map Prod.fst := by
  unfold orderedHead
  simp only [List.all_eq_true]
  split
  · rename_i h; rw [and_iff_right h.1, and_iff_right h.2, checked_prefix]
  · rename_i h; exact ⟨fun k => by contradiction, fun z => False.elim (h ⟨z.1,z.2.1⟩)⟩

end

/-- A task of an execution order. An `apart` task is one that its plan gives to
an open agent. Many of them are written side by side, so their place in the
list says nothing about when they finish: only their prerequisites order them.
Every other task belongs to the lane, which keeps the written order. -/
structure Row where
  key : String
  done : Bool
  apart : Bool
  deriving Repr, DecidableEq

def lane (rows : List Row) : List (String × Bool) :=
  (rows.filter fun row => !row.apart).map fun row => (row.key, row.done)

def laneHead (rows : List Row) : Except String (Option String) :=
  if (rows.map Row.key).Nodup ∧ rows.all (fun row => present row.key) then orderedHead (lane rows)
  else .error "Duplicate or empty task identity"

def standing (rows : List Row) (key : String) : Bool :=
  rows.any fun row => row.key == key && row.apart && !row.done

/-- The tasks outside the open agents' part obey the prefix rule of
`ordered_head_exact`; an open agent's task has no influence on it. -/
theorem lane_head_exact {rows : List Row} {candidate : Option String} :
    laneHead rows = .ok candidate ↔ (rows.map Row.key).Nodup ∧
      (∀ row ∈ rows, present row.key) ∧
      ∃ done todo : List (String × Bool), lane rows = done ++ todo ∧
        (∀ r ∈ done, r.2 = true) ∧ (∀ r ∈ todo, r.2 = false) ∧
        candidate = todo.head?.map Prod.fst := by
  unfold laneHead
  simp only [List.all_eq_true]
  split
  · rename_i h
    rw [and_iff_right h.1, and_iff_right h.2, ordered_head_exact]
    have names : ((lane rows).map Prod.fst).Sublist (rows.map Row.key) := by
      have same : (lane rows).map Prod.fst = (rows.filter fun row => !row.apart).map Row.key := by
        simp [lane, Function.comp_def]
      rw [same]
      exact List.filter_sublist.map _
    refine ⟨fun k => k.2.2, fun k => ⟨names.nodup h.1, ?_, k⟩⟩
    intro r member
    simp only [lane, List.mem_map, List.mem_filter] at member
    obtain ⟨row, ⟨inside, _⟩, rfl⟩ := member
    exact h.2 row inside
  · rename_i h; exact ⟨fun k => by contradiction, fun z => False.elim (h ⟨z.1, z.2.1⟩)⟩

def finish (key : String) (rows : List Row) : List Row :=
  rows.map fun row => if row.key == key && row.apart then { row with done := true } else row

theorem lane_finish (rows : List Row) (key : String) : lane (finish key rows) = lane rows := by
  induction rows with
  | nil => rfl
  | cons row tail ih =>
    simp only [lane, finish, List.map_cons] at ih ⊢
    rcases row with ⟨name, done, _|_⟩
    · simpa using ih
    · by_cases same : name = key <;> simpa [same] using ih

/-- Checking an open agent's task never moves the head of the lane and never
turns an accepted list into a refused one. -/
theorem apart_keeps_head (rows : List Row) (key : String) : laneHead (finish key rows) = laneHead rows := by
  have keys : (finish key rows).map Row.key = rows.map Row.key := by
    simp only [finish, List.map_map]
    refine List.map_congr_left fun row _ => ?_
    simp only [Function.comp]
    split <;> rfl
  have named : (finish key rows).all (fun row => present row.key) = rows.all fun row => present row.key := by
    have through (list : List Row) :
        (list.all fun row => present row.key) = (list.map Row.key).all present := by
      simp [List.all_map, Function.comp_def]
    rw [through, through, keys]
  unfold laneHead
  rw [keys, named, lane_finish]

/-- A shorter path describes an aggregate obligation. An issue without a
feature can be represented by the milestone field alone. The repository is
the unique root above every path. -/
structure Scope where
  milestone : String
  feature : String
  taskList : String
  task : String
  deriving Repr, DecidableEq

def Scope.valid (s : Scope) : Bool :=
  present s.milestone && (s.feature == "" || present s.feature) &&
    (s.taskList == "" || (present s.feature && present s.taskList)) &&
    (s.task == "" || (present s.taskList && present s.task))

def Scope.contains (parent child : Scope) : Bool :=
  parent.milestone == child.milestone &&
    (parent.feature == "" || parent.feature == child.feature) &&
    (parent.taskList == "" || parent.taskList == child.taskList) &&
    (parent.task == "" || parent.task == child.task)

/-- The exact authorized workflow document, not just its mutable name,
and the target of its eventual acceptance check. -/
structure Target where
  authority : String
  version : String
  declaration : String
  checkout : String
  artifact : String
  consumer : String
  correction : String
  deriving Repr, DecidableEq

structure Item where
  id : String
  scope : Scope
  workflow : String
  requires : List String
  acceptance : String
  target : Target
  deriving Repr, DecidableEq

structure Plan where
  repository : String
  revision : String
  order : List Item
  root : String
  deriving Repr, DecidableEq

def Item.valid (x : Item) : Bool :=
  x.scope.valid && decide x.requires.Nodup &&
    [x.id, x.workflow, x.acceptance, x.target.authority, x.target.version,
      x.target.declaration, x.target.checkout, x.target.artifact, x.target.consumer,
      x.target.correction].all present

/-- Every edge points backward in the owner's order. Explicit aggregate
acceptance occurs only after all strictly subordinate work. -/
def legal (before : List Item) : List Item → Bool
  | [] => true
  | x :: xs =>
    x.valid && x.requires.all (fun k => (before.map Item.id).contains k) &&
    xs.all (fun y => !x.scope.contains y.scope || x.scope == y.scope) &&
    legal (before ++ [x]) xs

def Plan.valid (p : Plan) : Bool :=
  present p.repository && present p.revision && present p.root &&
    decide (p.order.map Item.id).Nodup && legal [] p.order

inductive Phase where
  | available | running | repair (reason : String)
  deriving DecidableEq, Repr

structure State where
  plan : Plan
  accepted : List Item
  pending : List Item
  active : Option Evidence.Commission := none
  epoch : Nat := 0
  phase : Phase := .available
  deriving DecidableEq, Repr

def State.holder (s : State) : Option String := s.active.map (·.scope.address.session)
def State.head (s : State) : Option Item := s.pending.head?
def State.terminal (s : State) : Bool := s.pending.isEmpty && s.active.isNone

def State.complete (s : State) (path : Scope) : Bool :=
  (s.plan.order.any (fun x => path.contains x.scope)) &&
    !(s.pending.any (fun x => path.contains x.scope))

def State.rows (s : State) : List (String × Bool) :=
  s.accepted.map (fun x => (x.id,true)) ++ s.pending.map (fun x => (x.id,false))

structure Valid (s : State) : Prop where
  definition : s.plan.valid
  inventory : s.accepted ++ s.pending = s.plan.order
  free : s.pending = [] → s.active = none

def begin? (p : Plan) : Option State :=
  if p.valid then some { plan := p, accepted := [], pending := p.order } else none

theorem initial {p : Plan} {s : State} (ok : begin? p = some s) :
    Valid s ∧ s.head = p.order.head? ∧ s.holder = none := by
  unfold begin? at ok
  split at ok
  · cases ok
    exact ⟨⟨by assumption,rfl,fun _ => rfl⟩, rfl, rfl⟩
  · contradiction

/-- Observation failures do not manufacture an empty inventory. Compare the
source inventory, authoritative plan revision and checkbox projection with
the persisted accepted prefix before using either one for dispatch. -/
inductive Fault where
  | missingIndex | roots (observed : List String) | changedRevision | coverage
  | invalidPlan | checkmarks | absentHolder | foreignRun
  | blocked (reason : String)
  deriving Repr, DecidableEq

structure Observation where
  repository : String
  revision : String
  roots : List String
  inventory : Option (List Item)
  checked : List (String × Bool)
  live : List String
  openRuns : List String

def reconcile (s : State) (o : Observation) : Except Fault Unit :=
  if o.repository ≠ s.plan.repository ∨ o.revision ≠ s.plan.revision then .error .changedRevision
  else if o.roots ≠ [s.plan.root] ∨ !o.roots.all present then .error (.roots o.roots)
  else if !s.plan.valid ∨ s.accepted ++ s.pending ≠ s.plan.order then .error .invalidPlan
  else if o.checked ≠ s.rows then .error .checkmarks
  else if o.openRuns ≠ s.active.toList.map (·.key.runId) then .error .foreignRun
  else if ¬s.holder.toList.all (fun a => o.live.contains a) then .error .absentHolder
  else match o.inventory with
    | none => .error .missingIndex
    | some items => if items = s.plan.order then .ok () else .error .coverage

theorem reconciled {s : State} {o : Observation} (ok : reconcile s o = .ok ()) :
    o.repository = s.plan.repository ∧ o.revision = s.plan.revision ∧
    o.roots.length = 1 ∧ (∃ items, o.inventory = some items ∧ items.Perm s.plan.order) ∧
    o.checked = s.rows ∧ o.openRuns = s.active.toList.map (·.key.runId) ∧
    (∀ actor, s.holder = some actor → actor ∈ o.live) := by
  unfold reconcile at ok
  split at ok <;> try contradiction
  split at ok <;> try contradiction
  split at ok <;> try contradiction
  split at ok <;> try contradiction
  split at ok <;> try contradiction
  split at ok <;> try contradiction
  rename_i available
  split at ok <;> try contradiction
  split at ok <;> try contradiction
  have live : ∀ actor, s.holder = some actor → actor ∈ o.live := by
    intro actor owner
    simpa [owner] using available
  have perm := List.Perm.refl s.plan.order
  grind

theorem head_correct {s : State} (h : Valid s) :
    orderedHead s.rows = .ok (s.head.map Item.id) := by
  have src := h.definition
  simp only [Plan.valid, Bool.and_eq_true, decide_eq_true_eq] at src
  have written : s.rows.map Prod.fst = s.plan.order.map Item.id := by
    rw [← h.inventory]
    simp [State.rows, Function.comp_def]
  refine ordered_head_exact.mpr ⟨written.symm ▸ src.1.2, ?_, ?_⟩
  · intro r hr
    have mem : r.fst ∈ s.plan.order.map Item.id := by
      rw [← written]; exact List.mem_map_of_mem hr
    obtain ⟨item,hi,eq⟩ := List.mem_map.mp mem
    have all {before xs : List Item} (good : legal before xs) (deep : item ∈ xs) :
        present item.id = true := by
      induction xs generalizing before with
      | nil => contradiction
      | cons x xs ih =>
        simp only [legal, Bool.and_eq_true] at good
        rcases List.mem_cons.mp deep with rfl | later
        · exact List.all_eq_true.mp (Bool.and_eq_true_iff.mp good.1.1.1).2 _ (List.mem_cons_self ..)
        exact ih good.2 later
    rw [← eq]
    exact all src.2 hi
  · refine ⟨_, _, show s.rows = _ ++ _ from rfl, ?_, ?_, ?_⟩
    · intro r hr
      obtain ⟨_,_,rfl⟩ := List.mem_map.mp hr
      rfl
    · intro r hr
      obtain ⟨_,_,rfl⟩ := List.mem_map.mp hr
      rfl
    · simp [State.head,Function.comp_def]

private theorem legal_suffix (done todo : List Item) {acc : List Item}
    (h : legal acc (done ++ todo)) : legal (acc ++ done) todo := by
  induction done generalizing acc with
  | nil => simpa using h
  | cons x rest ih =>
    have next := (Bool.and_eq_true_iff.mp h).2
    simpa [List.append_assoc] using ih (acc := acc ++ [x]) next

theorem enabled_dependencies {s : State} {x : Item} (h : Valid s) (head : s.head = some x) :
    ∀ need ∈ x.requires, need ∈ s.accepted.map Item.id := by
  have p := (Bool.and_eq_true_iff.mp h.definition).2
  rw [← h.inventory] at p
  have ready : legal s.accepted s.pending := by simpa using legal_suffix _ _ p
  cases e : s.pending with
  | nil => simp [State.head,e] at head
  | cons y ys =>
    simp only [State.head,e,List.head?_cons,Option.some.injEq] at head
    subst y
    rw [e] at ready
    exact fun need req => List.contains_iff_mem.mp (List.all_eq_true.mp
      (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp ready).1).1).2 need req)

theorem parent_incomplete {s : State} {a : Scope} {x : Item}
    (member : x ∈ s.pending) (within : a.contains x.scope) : s.complete a = false := by
  have existsChild : s.pending.any (fun t => a.contains t.scope) :=
    List.any_eq_true.mpr ⟨x,member,within⟩
  simp [State.complete,existsChild]

theorem terminal_iff {s : State} (v : Valid s) :
    s.terminal ↔ s.accepted = s.plan.order := by
  rw [← v.inventory]
  cases h : s.pending
  · simp [State.terminal,h,v.free h]
  · simp [State.terminal,h]

theorem outstanding {s : State} {x : Item} (h : x ∈ s.pending) : s.terminal = false := by
  cases p : s.pending with
  | nil => simp [p] at h
  | cons => simp [State.terminal,p]

inductive Directive where
  | repair (target : Option Item) (fault : Fault)
  | assign (item : Item)
  | supervise (item : Item) (commission : Evidence.Commission)
  | finished
  deriving DecidableEq, Repr

/-- This is total on raw observations. Even an apparently empty repository
requires current, complete source evidence before it can finish. -/
def next (s : State) (o : Observation) : Directive :=
  match reconcile s o with
  | .error f => .repair s.head f
  | .ok () =>
    match s.head, s.phase, s.active with
    | none, _, none => .finished
    | none, _, some _ => .repair none .foreignRun
    | some x, .repair why, _ => .repair (some x) (.blocked why)
    | some x, _, some c => .supervise x c
    | some x, _, none => .assign x

theorem finished_iff (s : State) (o : Observation) :
    next s o = .finished ↔ reconcile s o = .ok () ∧ s.terminal := by
  unfold next
  cases reconcile s o <;> cases hp : s.pending <;> cases s.phase <;> cases ha : s.active <;>
    simp [State.head,State.terminal,hp,ha]

theorem nonterminal_action {s : State} {x : Item} (h : s.head = some x) (o : Observation) :
    next s o = .assign x ∨ (∃ c, next s o = .supervise x c) ∨
    ∃ f, next s o = .repair (some x) f := by
  unfold next
  rw [h]
  cases reconcile s o <;> cases s.phase <;> cases s.active <;> simp

theorem first_assignment {p : Plan} {s : State} {o : Observation} {x : Item}
    (began : begin? p = some s) (ready : reconcile s o = .ok ())
    (first : p.order.head? = some x) : next s o = .assign x := by
  unfold begin? at began
  split at began
  · cases began
    unfold next
    rw [ready]
    simp [State.head,first]
  · contradiction

def authorizedAt (p : Plan) (epoch : Nat) (x : Item) (c : Evidence.Commission) : Bool :=
  c.valid && decide (
    c.key.workflow = x.workflow ∧ c.key.workUnit = x.id ∧
    c.key.authority = x.target.authority ∧ c.key.version = x.target.version ∧
    c.scope.repository = p.repository ∧ c.scope.planRevision = p.revision ∧
    c.scope.generation = epoch ∧ c.scope.checkout = x.target.checkout ∧
    c.scope.artifact = x.target.artifact ∧ c.scope.consumer = x.target.consumer ∧
    c.scope.correction = x.target.correction ∧ c.scope.acceptance = x.acceptance)

def authorized (s : State) (x : Item) (c : Evidence.Commission) : Bool :=
  authorizedAt s.plan (s.epoch + 1) x c

/-- Source authentication is external. A seal and the actual successful
workflow trace are both required. Merely receiving a dispatch cannot close
a unit. -/
structure Receipt where
  session : Management.Session
  subject : Evidence.Subject
  evidence : Evidence.Certificate
  definition : Workflow
  trace : Completion.Witness
  operations : List Management.Request
  replayed : (Management.admit subject.ticket.key definition.code
    (Completion.environment trace.1)).bind (fun t => Management.applyAll t operations) = some session

/-- Build the session from the submitted history. The caller cannot substitute a
terminal cursor for some different workflow, owner, inputs, or run. -/
def receipt? (p : Evidence.Subject) (c : Evidence.Certificate) (w : Workflow)
    (trace : Completion.Witness) (ops : List Management.Request) : Option Receipt :=
  match eq : (Management.admit p.ticket.key w.code (Completion.environment trace.1)).bind
      (fun t => Management.applyAll t ops) with
  | none => none
  | some session => some ⟨session,p,c,w,trace,ops,eq⟩

def Receipt.valid (r : Receipt) (s : State) (x : Item) : Bool :=
  authorizedAt s.plan s.epoch x r.subject.issue &&
  decide (s.active = some r.subject.issue ∧ s.phase = .running ∧
    r.subject.generation = s.epoch ∧ r.definition.id = x.workflow ∧
    r.definition.version = x.target.version ∧
    r.definition.document.compress = x.target.declaration ∧
    r.operations.all (fun op => op.actor == r.subject.address.session)) &&
  Evidence.sealRun r.session r.subject r.evidence &&
  Completion.certifies r.definition r.trace

/-- Acknowledging an interrupt or observing an idle chat is insufficient.
This event is produced by the adapter that revoked the old authority. -/
structure Revocation where
  issue : Evidence.Commission
  stopped : Evidence.Verdict
  effectsReconciled : Evidence.Verdict

structure Resolution where
  fault : String
  operation : String
  checked : Evidence.Verdict

inductive Operation where
  | claim (c : Evidence.Commission)
  | refuse (reason : String)
  | fence (revocation : Revocation)
  | recover (resolution : Resolution)
  | close (receipt : Receipt)

structure Request where
  repository : String
  revision : String
  epoch : Nat
  item : Item
  observed : Observation
  op : Operation

def admissible (s : State) (x : Item) : Operation → Bool
  | .claim c => s.active.isNone && s.phase == .available && authorized s x c
  | .refuse why => present why && !(s.phase matches .repair _)
  | .fence v => decide (s.active = some v.issue ∧ v.stopped = .passed ∧
      v.effectsReconciled = .passed) && (s.phase matches .repair _)
  | .recover r => s.active.isNone && present r.operation &&
      decide (s.phase = .repair r.fault ∧ r.checked = .passed)
  | .close r => r.valid s x

def requiresSnapshot : Operation → Bool
  | .claim _ | .close _ | .recover _ => true
  | .refuse _ | .fence _ => false

private def advance (s : State) (x : Item) : Operation → State
  | .claim c => {s with active := some c, phase := .running, epoch := s.epoch + 1}
  | .refuse why => {s with phase := .repair why, epoch := s.epoch + 1}
  | .fence _ => {s with active := none, epoch := s.epoch + 1}
  | .recover _ => {s with phase := .available, epoch := s.epoch + 1}
  | .close _ => {s with active := none, phase := .available, epoch := s.epoch + 1,
                        accepted := s.accepted ++ [x], pending := s.pending.tail}

def submit (s : State) (q : Request) : Option State :=
  if s.head = some q.item ∧ q.repository = s.plan.repository ∧
      q.revision = s.plan.revision ∧ q.epoch = s.epoch ∧
      (!requiresSnapshot q.op || (reconcile s q.observed).isOk) ∧
      admissible s q.item q.op then some (advance s q.item q.op)
  else none

variable {s t : State} {q : Request}

private theorem took (h : submit s q = some t) :
    s.head = some q.item ∧ q.repository = s.plan.repository ∧
    q.revision = s.plan.revision ∧ q.epoch = s.epoch ∧
    (!requiresSnapshot q.op || (reconcile s q.observed).isOk) ∧
    admissible s q.item q.op ∧ t = advance s q.item q.op := by
  unfold submit at h
  split at h
  · rename_i ok
    exact ⟨ok.1,ok.2.1,ok.2.2.1,ok.2.2.2.1,ok.2.2.2.2.1,
      ok.2.2.2.2.2,(Option.some.inj h).symm⟩
  · contradiction

theorem no_skip (h : submit s q = some t) : s.head = some q.item := (took h).1

theorem bound_request (h : submit s q = some t) :
    q.repository = s.plan.repository ∧ q.revision = s.plan.revision ∧ q.epoch = s.epoch ∧
    t.plan = s.plan ∧ t.epoch = s.epoch + 1 := by
  obtain ⟨_,repo,revision,epoch,_,_,rfl⟩ := took h
  exact ⟨repo,revision,epoch,by cases q.op <;> exact ⟨rfl,rfl⟩⟩

theorem stale (h : submit s q = some t) {r : Request} (old : r.epoch ≤ q.epoch) :
    submit t r = none := by
  obtain ⟨_,_,epoch,_,fresh⟩ := bound_request h
  have ne : r.epoch ≠ t.epoch := by omega
  simp [submit,ne]

theorem exclusive (h : submit s q = some t) {c : Evidence.Commission}
    (assign : q.op = .claim c) :
    s.active = none ∧ t.active = some c ∧ authorized s q.item c ∧
    t.holder = some c.scope.address.session := by
  obtain ⟨_,_,_,_,_,allowed,rfl⟩ := took h
  rw [assign] at allowed ⊢
  simp [admissible] at allowed
  exact ⟨allowed.1.1,rfl,allowed.2,rfl⟩

theorem close_certified (h : submit s q = some t) {r : Receipt}
    (closed : q.op = .close r) :
    authorizedAt s.plan s.epoch q.item r.subject.issue ∧
    s.active = some r.subject.issue ∧ r.subject.generation = s.epoch ∧
    r.definition.id = q.item.workflow ∧
    r.definition.document.compress = q.item.target.declaration ∧
    (∀ op ∈ r.operations, op.actor = r.subject.address.session) ∧
    Evidence.sealRun r.session r.subject r.evidence ∧
    Completion.Successful r.definition := by
  have ok := (took h).2.2.2.2.2.1
  rw [closed] at ok
  simp only [admissible,Receipt.valid,Bool.and_eq_true,decide_eq_true_eq] at ok
  obtain ⟨⟨⟨authorized,active,_,gen,definition,_,doc,actors⟩,sealRun⟩,certified⟩ := ok
  exact ⟨authorized,active,gen,definition,doc,by simpa using actors,sealRun,Completion.sound _ certified⟩

theorem step_prefix (h : submit s q = some t) :
    (t.accepted = s.accepted ∧ t.pending = s.pending) ∨
    ∃ r, q.op = .close r ∧ t.accepted = s.accepted ++ [q.item] ∧
      s.pending = q.item :: t.pending ∧ t.active = none := by
  obtain ⟨head,_,_,_,_,_,rfl⟩ := took h
  cases e : q.op with
  | close r =>
    refine Or.inr ⟨r,rfl,rfl,?_,rfl⟩
    cases p : s.pending with
    | nil => simp [State.head,p] at head
    | cons y ys =>
      simp only [State.head,p,List.head?_cons,Option.some.injEq] at head
      simp [advance,p,head]
  | _ => exact Or.inl ⟨rfl,rfl⟩

theorem valid_submit (v : Valid s) (h : submit s q = some t) : Valid t := by
  have same := (bound_request h).2.2.2.1
  refine ⟨same.symm ▸ v.definition,?_,?_⟩
  · rcases step_prefix h with ⟨a,b⟩ | ⟨r,_,a,b,_⟩
    · rw [a,b,same,v.inventory]
    · rw [a,List.append_assoc,List.singleton_append,← b,same,v.inventory]
  · intro empty
    rcases step_prefix h with ⟨_,b⟩ | ⟨_,_,_,_,free⟩
    · have head := no_skip h
      simp [State.head,← b,empty] at head
    · exact free

open Execution in
theorem close_replayed (h : submit s q = some t) {r : Receipt} (closed : q.op = .close r) :
    ∃ rs, Execution.replay (start r.definition.code (Completion.environment r.trace.1)) rs =
        some r.session.cursor ∧
      Trace rs.length (start r.definition.code (Completion.environment r.trace.1)) r.session.cursor ∧
      rs.countP Execution.Receipt.advances ≤ r.definition.code.cost ∧ Evidence.Closed r.session ∧
      r.session.ticket = r.evidence.ticket ∧
      r.evidence.observations = Evidence.protocol r.subject r.evidence.message := by
  obtain ⟨_,_,_,_,_,_,sealed,_⟩ := close_certified h closed
  have replayed := r.replayed
  obtain ⟨_,began,ops⟩ := Option.bind_eq_some_iff.mp replayed
  exact Evidence.sealed_trace began ops sealed

/-- The owner can update a workflow version, checkout or correction when
amending a plan. Neither its meaning nor the consuming task may disappear.
Completed items that change must be reopened. -/
structure Duty where
  id : String
  scope : Scope
  workflow : String
  requires : List String
  acceptance : String
  authority : String
  artifact : String
  consumer : String
  deriving DecidableEq, Repr

def Item.duty (x : Item) : Duty :=
  ⟨x.id, x.scope, x.workflow, x.requires, x.acceptance, x.target.authority,
    x.target.artifact, x.target.consumer⟩

structure Amendment where
  previous : Plan
  generation : Nat
  revision : String
  kept : List Item
  reopened : List Item
  queue : List Item
  reason : String
  review : Evidence.Verdict

def Amendment.plan (a : Amendment) : Plan :=
  ⟨a.previous.repository, a.revision, a.kept ++ a.queue, a.previous.root⟩

/-- Review is an authenticated verdict on the whole amendment. A reader may
never import a run of newly checked boxes as accepted work. Reopening an
earlier item invalidates the entire suffix, including independent items. -/
def amend (s : State) (a : Amendment) : Option State :=
  if a.previous = s.plan ∧ a.generation = s.epoch ∧ s.active = none ∧
      present a.reason ∧ a.review = .passed ∧ a.revision ≠ s.plan.revision ∧
      a.plan.valid ∧ s.accepted = a.kept ++ a.reopened ∧
      ((a.reopened ++ s.pending).map Item.duty).Sublist (a.queue.map Item.duty) ∧
      (a.reopened = [] ∨ a.queue.head?.map Item.duty = a.reopened.head?.map Item.duty)
  then some {plan := a.plan, accepted := a.kept, pending := a.queue, epoch := s.epoch + 1}
  else none

theorem valid_amend {a : Amendment} (ok : amend s a = some t) :
    Valid t ∧ t.plan.repository = s.plan.repository ∧ t.plan.revision ≠ s.plan.revision ∧
    t.epoch = s.epoch + 1 ∧ s.active = none ∧ t.active = none ∧
    s.accepted = t.accepted ++ a.reopened ∧
    ((a.reopened ++ s.pending).map Item.duty).Sublist (t.pending.map Item.duty) ∧
    (a.reopened = [] ∨ t.head.map Item.duty = a.reopened.head?.map Item.duty) := by
  unfold amend at ok
  split at ok
  · rename_i checks
    obtain ⟨base,_,none,_,_,fresh,legit,split,queue,head⟩ := checks
    cases ok
    exact ⟨⟨legit,rfl,fun _ => rfl⟩,show a.previous.repository = _ from congrArg Plan.repository base,fresh,rfl,none,rfl,split,queue,head⟩
  · contradiction

theorem no_deletion (v : Valid s) {a : Amendment} (h : amend s a = some t) :
    (s.plan.order.map Item.duty).Sublist (t.plan.order.map Item.duty) ∧
    t.accepted <+: s.accepted := by
  obtain ⟨w,_,_,_,_,_,kept,order,_⟩ := valid_amend h
  rw [← v.inventory,← w.inventory,kept,List.append_assoc,List.map_append,List.map_append (l₁ := t.accepted) (l₂ := t.pending)]
  exact ⟨order.append_left _,⟨_,rfl⟩⟩

theorem correction_first {a : Amendment} {x : Item} {xs : List Item}
    (ok : amend s a = some t) (bad : a.reopened = x :: xs) :
    t.head.map Item.duty = some x.duty ∧ t.terminal = false ∧
    ((x :: xs ++ s.pending).map Item.duty).Sublist (t.pending.map Item.duty) := by
  obtain ⟨_,_,_,_,_,_,_,hold,head⟩ := valid_amend ok
  rw [bad] at hold head
  have front : t.head.map Item.duty = some x.duty := by simpa using head
  refine ⟨front,?_,hold⟩
  cases e : t.pending
  · simp [State.head,e] at front
  · simp [State.terminal,e]

/-- An arbitrary dependency path is strictly increasing in the owner's order.
This also proves that missing source vertices and cycles are rejected. -/
def Plan.position (p : Plan) (k : String) := (p.order.map Item.id).idxOf k

def Plan.Edge (p : Plan) (a b : String) :=
  ∃ x ∈ p.order, x.id = b ∧ a ∈ x.requires

inductive Path (p : Plan) : String → String → Prop where
  | edge {a b} (h : p.Edge a b) : Path p a b
  | step {a b c} (h : Path p a b) (k : p.Edge b c) : Path p a c

theorem edge_order {p : Plan} {a b : String} (v : p.valid) (h : p.Edge a b) :
    a ∈ p.order.map Item.id ∧ p.position a < p.position b := by
  obtain ⟨x,mem,rfl,dep⟩ := h
  obtain ⟨before,after,split⟩ := List.mem_iff_append.mp mem
  simp only [Plan.valid,Bool.and_eq_true,decide_eq_true_eq,split] at v
  have tail : legal before (x :: after) := by simpa using legal_suffix _ _ v.2
  simp only [legal,Bool.and_eq_true,List.all_eq_true,List.contains_iff_mem] at tail
  have early : a ∈ before.map Item.id := tail.1.1.2 _ dep
  have fresh : x.id ∉ before.map Item.id := by
    have unique := v.1.2
    rw [List.map_append,List.nodup_append] at unique
    exact fun e => unique.2.2 _ e _ (by simp) rfl
  have lt := List.idxOf_lt_length_iff.mpr early
  unfold Plan.position
  rw [split,List.map_append,List.idxOf_append,List.idxOf_append]
  exact ⟨List.mem_append_left _ early,by simpa [early,fresh] using lt⟩

theorem path_order {p : Plan} {a b : String} (v : p.valid) (h : Path p a b) :
    p.position a < p.position b := by
  induction h with
  | edge e => exact (edge_order v e).2
  | step _ e ih => exact Nat.lt_trans ih (edge_order v e).2

theorem acyclic {p : Plan} (v : p.valid) (id : String) : ¬ Path p id id :=
  fun h => Nat.lt_irrefl _ (path_order v h)

theorem aggregate_postorder (v : Valid s) {x y : Item} (head : s.head = some x)
    (child : x.scope.contains y.scope) (strict : x.scope ≠ y.scope) :
    y ∉ s.pending := by
  have p := (Bool.and_eq_true_iff.mp v.definition).2
  rw [← v.inventory] at p
  have ready : legal s.accepted s.pending := by simpa using legal_suffix _ _ p
  obtain ⟨rest,eq⟩ := List.head?_eq_some_iff.mp head
  rw [eq] at ready ⊢
  simp only [legal,Bool.and_eq_true,List.all_eq_true] at ready
  intro mem
  rcases List.mem_cons.mp mem with rfl|later
  · contradiction
  · simpa [child,strict] using ready.1.2 y later

theorem scope_complete (v : Valid s) {path : Scope} :
    s.complete path ↔ (∃ x ∈ s.plan.order, path.contains x.scope) ∧
      ∀ x ∈ s.plan.order, path.contains x.scope → x ∈ s.accepted := by
  simp only [State.complete,Bool.and_eq_true,Bool.not_eq_true',List.any_eq_true]
  constructor
  · rintro ⟨existsItem,done⟩
    refine ⟨existsItem,fun x member within => ?_⟩
    rw [← v.inventory] at member
    rcases List.mem_append.mp member with accepted|pending
    · exact accepted
    · have bad : s.pending.any (fun y => path.contains y.scope) := List.any_eq_true.mpr ⟨x,pending,within⟩
      simp [done] at bad
  · rintro ⟨existsItem,all⟩
    refine ⟨existsItem,?_⟩
    have unique := v.definition
    simp only [Plan.valid,Bool.and_eq_true,decide_eq_true_eq,← v.inventory,List.map_append,
      List.nodup_append] at unique
    cases h : s.pending.any (fun x => path.contains x.scope)
    · rfl
    · obtain ⟨x,hp,child⟩ := List.any_eq_true.mp h
      have ha := all x (by rw [← v.inventory]; exact List.mem_append_right _ hp) child
      exact False.elim (unique.1.2.2.2 x.id (List.mem_map_of_mem ha) x.id
        (List.mem_map_of_mem hp) rfl)

theorem closed_successor (ok : submit s q = some t) {r : Receipt} (done : q.op = .close r)
    {y : Item} {ys : List Item} (successor : s.pending = q.item :: y :: ys)
    {o : Observation} (snapshot : reconcile t o = .ok ()) :
    t.head = some y ∧ next t o = .assign y := by
  have step := (took ok).2.2.2.2.2.2
  rw [done] at step
  have front : t.head = some y := by simp [step,advance,State.head,successor]
  exact ⟨front,by unfold next; rw [snapshot,front]; simp [step,advance]⟩

theorem retained_until_close (h : submit s q = some t)
    (wait : ∀ r, q.op ≠ .close r) : t.head = s.head ∧ t.accepted = s.accepted := by
  rcases step_prefix h with ⟨a,b⟩|⟨r,done,_⟩
  · exact ⟨by simp [State.head,b],a⟩
  · exact False.elim (wait r done)

theorem refused (ok : submit s q = some t) {why : String} (failed : q.op = .refuse why) :
    t.active = s.active ∧ t.head = some q.item ∧ t.phase = .repair why ∧
    ∀ o, ∃ f, next t o = .repair (some q.item) f := by
  obtain ⟨head,_,_,_,_,_,e⟩ := took ok
  rw [failed] at e
  have front : t.head = some q.item := by rw [e]; exact head
  have blocked : t.phase = .repair why := by rw [e]; rfl
  refine ⟨by rw [e]; rfl,front,blocked,fun o => ?_⟩
  unfold next
  rw [front,blocked]
  cases reconcile t o <;> simp

theorem unobserved_holder {o : Observation} {actor : String}
    (owner : s.holder = some actor) (missing : actor ∉ o.live) :
    ∃ f, next s o = .repair s.head f := by
  unfold next
  cases h : reconcile s o with
  | ok => exact False.elim (missing ((reconciled h).2.2.2.2.2.2 actor owner))
  | error f => exact ⟨f,rfl⟩

theorem abnormal_runs {o : Observation}
    (other : o.openRuns ≠ s.active.toList.map (·.key.runId)) :
    ∃ f, next s o = .repair s.head f := by
  unfold next
  cases h : reconcile s o with
  | ok => exact False.elim (other (reconciled h).2.2.2.2.2.1)
  | error f => exact ⟨f,rfl⟩

/-- The ordinal for an epoch after the last *new* fault. It counts four
possible operations per item: fence a previous owner, recover, reserve,
close. A new refusal keeps the item and resets its recovery obligations. -/
def rank (s : State) : Nat :=
  s.pending.length * 4 + match s.phase with
    | .repair _ => if s.active.isSome then 3 else 2
    | .available => 1
    | .running => 0

theorem descent (h : submit s q = some t) (stable : ∀ why, q.op ≠ .refuse why) :
    rank t < rank s := by
  obtain ⟨head,_,_,_,_,allow,rfl⟩ := took h
  cases op : q.op with
  | refuse why => exact False.elim (stable _ op)
  | claim c =>
    rw [op] at allow
    simp only [admissible,Bool.and_eq_true,beq_iff_eq] at allow
    simp [rank,advance,allow.1.2]
  | fence v =>
    rw [op] at allow
    simp only [admissible,Bool.and_eq_true,decide_eq_true_eq] at allow
    cases phase : s.phase <;> simp [phase] at allow
    simp [rank,advance,phase,allow.1]
  | recover r =>
    rw [op] at allow
    simp only [admissible,Bool.and_eq_true,decide_eq_true_eq,Option.isNone_iff_eq_none] at allow
    simp [rank,advance,allow.2.1,allow.1.1]
  | close r =>
    obtain ⟨xs,p⟩ := List.head?_eq_some_iff.mp head
    simp only [rank,advance,p,List.tail_cons,List.length_cons]
    omega

theorem fault_cost (h : submit s q = some t) {why : String} (err : q.op = .refuse why) :
    rank t ≤ rank s + 3 := by
  have e := (took h).2.2.2.2.2.2
  rw [err] at e
  simp only [e,rank,advance]
  split <;> omega

/-- Count accepted protocol operations, not elapsed time. This theorem allows
an arbitrary finite number of refusals at arbitrary points. Its hypotheses
require responses and finite fresh faults. No assumption promises a close,
selects a later unit, or imposes an order on different repositories. -/
theorem progress (states : Nat → State) (budget : Nat → Nat)
    (responds : ∀ i, ¬(states i).terminal → ∃ req,
      submit (states i) req = some (states (i+1)) ∧ budget (i+1) ≤ budget i ∧
      ∀ why, req.op = .refuse why → budget (i+1) < budget i) (start : Nat) :
    ∃ n, start ≤ n ∧ n ≤ start + rank (states start) + 4 * budget start ∧
      (states n).terminal := by
  suffices go : ∀ fuel i, rank (states i) + 4 * budget i ≤ fuel →
      ∃ n, i ≤ n ∧ n ≤ i + fuel ∧ (states n).terminal by
    simpa only [Nat.add_assoc] using go (rank (states start) + 4 * budget start) start (Nat.le_refl _)
  intro fuel
  induction fuel using Nat.strongRecOn with
  | ind fuel ih =>
    intro i limit
    by_cases done : (states i).terminal
    · exact ⟨i,Nat.le_refl _,Nat.le_add_right ..,done⟩
    obtain ⟨req,ok,coast,pay⟩ := responds i done
    have lower : rank (states (i+1)) + 4 * budget (i+1) < fuel := by
      by_cases refusal : ∃ why, req.op = .refuse why
      · obtain ⟨why,err⟩ := refusal
        have cost := fault_cost ok err
        have paid := pay why err
        omega
      · have less := descent ok (fun why err => refusal ⟨why,err⟩)
        omega
    obtain ⟨n,lo,hi,finished⟩ := ih _ lower (i+1) (Nat.le_refl _)
    exact ⟨n,by omega,by omega,finished⟩

theorem source_order {o : Observation} (ok : reconcile s o = .ok ()) :
    o.inventory = some s.plan.order ∧ o.roots = [s.plan.root] ∧
    s.accepted ++ s.pending = s.plan.order := by
  unfold reconcile at ok
  repeat' (split at ok <;> try contradiction)
  grind

/-- A running authority always belongs to the current first item. A retained
authority in repair is quarantined until revocation. -/
def Coherent (s : State) : Prop :=
  match s.phase with
  | .available => s.active = none
  | .running => ∃ x c, s.head = some x ∧ s.active = some c ∧ authorizedAt s.plan s.epoch x c
  | .repair _ => ∀ c, s.active = some c →
      ∃ x, s.head = some x ∧ authorizedAt s.plan (s.epoch - 1) x c

theorem coherent_submit (coh : Coherent s) (h : submit s q = some t) : Coherent t := by
  obtain ⟨head,_,_,_,_,ok,rfl⟩ := took h
  cases e : q.op with
  | claim c =>
    exact ⟨q.item,c,head,rfl,(Bool.and_eq_true_iff.mp (e ▸ ok :
        admissible s q.item (.claim c))).2⟩
  | close => rfl
  | recover r =>
    rw [e] at ok
    simp only [admissible,Bool.and_eq_true,Option.isNone_iff_eq_none] at ok
    exact ok.1.1
  | fence v =>
    rw [e] at ok
    simp only [admissible,Bool.and_eq_true] at ok
    cases phase : s.phase <;> simp [phase] at ok
    simp [advance,Coherent,phase]
  | refuse why =>
    rw [e] at ok
    intro c active
    change s.active = some c at active
    unfold Coherent at coh
    cases phase : s.phase <;> simp [admissible,phase] at ok coh
    · simp [coh] at active
    obtain ⟨x,first,other,hold,key⟩ := coh
    rw [active] at hold
    cases hold
    exact ⟨x,first,key⟩

/-- Check any finite sequence of commissioned changes or unit operations,
including deletion attempts disguised as a new revision. -/
inductive History (initial : Plan) : State → Prop where
  | begin {s : State} : begin? initial = some s → History initial s
  | take {s t : State} {q : Request} : History initial s → submit s q = some t → History initial t
  | change {s t : State} {a : Amendment} : History initial s → amend s a = some t → History initial t

structure Invariant (p : Plan) (s : State) : Prop where
  valid : Valid s
  coherent : Coherent s
  original : (p.order.map Item.duty).Sublist (s.plan.order.map Item.duty)
  verified : ∀ x ∈ s.accepted, ∃ r : Receipt,
    r.subject.ticket.key.workUnit = x.id ∧ r.definition.id = x.workflow ∧
    r.definition.document.compress = x.target.declaration ∧
    Evidence.sealRun r.session r.subject r.evidence ∧ Completion.Successful r.definition

theorem invariant {p : Plan} (history : History p s) : Invariant p s := by
  induction history with
  | begin ok =>
    have v := (initial ok).1
    unfold begin? at ok
    split at ok
    · cases ok
      exact ⟨v,rfl,List.Sublist.refl _,by simp⟩
    · contradiction
  | @take a b req _ h ih =>
    have same := (bound_request h).2.2.2.1
    refine ⟨valid_submit ih.valid h,coherent_submit ih.coherent h,by rw [same]; exact ih.original,?_⟩
    rcases step_prefix h with ⟨stay,_⟩ | ⟨r,done,accept,_⟩
    · rw [stay]; exact ih.verified
    intro x hx
    rw [accept] at hx
    rcases List.mem_append.mp hx with old|new
    · exact ih.verified x old
    · obtain rfl := List.mem_singleton.mp new
      obtain ⟨auth,_,_,defn,document,_,sealed,success⟩ := close_certified h done
      simp only [authorizedAt,Bool.and_eq_true,decide_eq_true_eq] at auth
      exact ⟨r,auth.2.2.1,defn,document,sealed,success⟩
  | change _ h ih =>
    have noLoss := no_deletion ih.valid h
    refine ⟨(valid_amend h).1,?_,ih.original.trans noLoss.1,?_⟩
    · unfold amend at h
      split at h
      · cases h; rfl
      · contradiction
    · exact fun x hx => ih.verified x (noLoss.2.sublist.subset hx)

/-- Form the command from the admission snapshot. Only this repository's
current assignment can be named, including for repair. -/
def request (s : State) (x : Item) (o : Observation) (op : Operation) : Request :=
  ⟨s.plan.repository,s.plan.revision,s.epoch,x,o,op⟩

theorem enabled_iff {x : Item} {o : Observation} {op : Operation} :
    (∃ t, submit s (request s x o op) = some t) ↔
    s.head = some x ∧ (requiresSnapshot op → reconcile s o = .ok ()) ∧ admissible s x op := by
  cases snap : reconcile s o <;> cases req : requiresSnapshot op <;>
    simp [submit,request,snap,req,Except.isOk,Except.toBool]

/-- No previous run or sibling repository is needed for the first reservation. -/
theorem reserve {x : Item} {c : Evidence.Commission} {o : Observation}
    (head : s.head = some x) (idle : s.phase = .available) (free : s.active = none)
    (snapshot : reconcile s o = .ok ()) (grant : authorized s x c) :
    ∃ t, submit s (request s x o (.claim c)) = some t :=
  enabled_iff.mpr ⟨head,fun _ => snapshot,by simp [admissible,free,idle,grant]⟩

theorem revoke {x : Item} {v : Revocation} (o : Observation) {why : String}
    (head : s.head = some x) (blocked : s.phase = .repair why) (owns : s.active = some v.issue)
    (stopped : v.stopped = .passed) (checked : v.effectsReconciled = .passed) :
    ∃ t, submit s (request s x o (.fence v)) = some t ∧
      t.active = none ∧ t.phase = .repair why ∧ t.head = some x := by
  obtain ⟨u,ok⟩ := (enabled_iff (op := .fence v) (o := o)).mpr
    ⟨head,by simp [requiresSnapshot],by simp [admissible,blocked,owns,stopped,checked]⟩
  exact ⟨u,ok,by rw [(took ok).2.2.2.2.2.2]; exact ⟨rfl,blocked,head⟩⟩

theorem resume {x : Item} {r : Resolution} {o : Observation}
    (head : s.head = some x) (blocked : s.phase = .repair r.fault) (free : s.active = none)
    (snapshot : reconcile s o = .ok ()) (proof : r.checked = .passed) (named : present r.operation) :
    ∃ t, submit s (request s x o (.recover r)) = some t ∧
      t.active = none ∧ t.phase = .available ∧ t.head = some x := by
  obtain ⟨u,ok⟩ := (enabled_iff (op := .recover r) (o := o)).mpr
    ⟨head,fun _ => snapshot,by simp [admissible,blocked,free,proof,named]⟩
  exact ⟨u,ok,by rw [(took ok).2.2.2.2.2.2]; exact ⟨free,rfl,head⟩⟩

theorem close_available {x : Item} {r : Receipt} {o : Observation} (head : s.head = some x)
    (snapshot : reconcile s o = .ok ()) (proof : r.valid s x) :
    ∃ t, submit s (request s x o (.close r)) = some t :=
  enabled_iff.mpr ⟨head,fun _ => snapshot,proof⟩

theorem no_internal_deadlock {p : Plan} (h : History p s) (o : Observation) :
    (s.terminal ∧ ((next s o = .finished ∧ reconcile s o = .ok ()) ∨
      ∃ f, next s o = .repair none f)) ∨
    (∃ x, s.head = some x ∧ (next s o = .assign x ∨
      (∃ c, next s o = .supervise x c) ∨ ∃ f, next s o = .repair (some x) f)) := by
  cases front : s.pending with
  | nil =>
    have available := (invariant h).valid.free front
    have done : s.terminal := by simp [State.terminal,front,available]
    refine Or.inl ⟨done,?_⟩
    cases result : reconcile s o with
    | ok => exact Or.inl ⟨(finished_iff ..).mpr ⟨result,done⟩,rfl⟩
    | error f => exact Or.inr ⟨f,by simp [next,result,State.head,front]⟩
  | cons x xs =>
    have head : s.head = some x := by simp [State.head,front]
    exact Or.inr ⟨x,head,nonterminal_action head _⟩
