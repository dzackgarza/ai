import Lean.Data.Json
import Management

namespace OpenMath.Supervision

/-! A controller's decision is scoped to one occurrence of the repo head. The
    driver epoch fences its whole session tree. The assignment generation
    fences a previous worker even within the same driver epoch. -/

open Management (supplied)

structure Gate where
  repository : String
  workUnit : String
  holder : String
  generation : Nat
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

def owns (g : Gate) (repo unit actor : String) (epoch : Nat) : Bool :=
  decide (g = ⟨repo, unit, actor, epoch⟩)

inductive Role where
  | driver | watch | engineer
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

inductive Command where
  | dispatch | inspect | remediate
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

def Command.authority : Command → Role
  | .dispatch => .driver
  | .inspect => .watch
  | .remediate => .engineer

inductive Pool where
  | research | oversight | engineering
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

def Role.pool : Role → Pool
  | .driver => .research
  | .engineer => .engineering
  | .watch => .oversight

structure Host where
  node : String
  productionNode : String
  testing : Bool
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

def Host.production (h : Host) : Bool :=
  !h.testing && supplied h.node && decide (h.node = h.productionNode)

structure Authority where
  host : Host
  role : Role
  permitted : List Command
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

inductive Phase where
  | dormant | running | draining
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

structure Wake where
  authority : Authority
  epoch : Nat
  phase : Phase
  now : Nat
  deadline : Nat
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

/-- Time and the process-tree census are external inputs from the supervisor.
    The client cannot extend an active lease or announce its own quiescence. -/
structure SessionRef where
  epoch : Nat
  session : String
  title : Option String
  deriving DecidableEq, Repr

inductive Signal where
  | start (budget : Nat)
  | clock
  | interrupt
  | interruptAck
  | census (epoch : Nat) (sessions : List SessionRef)
  deriving Repr

def stop (w : Wake) : Wake :=
  { w with phase := .draining, epoch := w.epoch + 1 }

def advance (w : Wake) : Signal → Wake
  | .start budget =>
    if w.phase = .dormant ∧ w.authority.host.production ∧ 0 < budget then
      { w with phase := .running, deadline := w.now + budget }
    else w
  | .clock =>
    let w' := { w with now := w.now + 1 }
    if w.phase = .running ∧ w.deadline ≤ w'.now then stop w' else w'
  | .interrupt => stop w
  | .interruptAck => w
  | .census epoch sessions =>
    if w.phase = .draining ∧ epoch = w.epoch ∧
        (sessions.all fun p => decide (w.epoch ≤ p.epoch)) then
      { w with phase := .dormant }
    else w

theorem fixed_authority (w : Wake) (s : Signal) :
    (advance w s).authority = w.authority := by
  cases s <;> simp [advance,stop] <;> split <;> rfl

theorem epoch_mono (w : Wake) (s : Signal) : w.epoch ≤ (advance w s).epoch := by
  cases s <;> simp [advance,stop] <;> split <;> simp

theorem cannot_restart {w : Wake} (stopping : w.phase = .draining) (budget : Nat) :
    advance (advance w .interruptAck) (.start budget) = w := by
  simp [advance,stopping]

theorem live_descendant {w : Wake} {epoch : Nat} {sessions : List SessionRef}
    {p : SessionRef} (seen : p ∈ sessions) (alive : p.epoch < w.epoch) :
    advance w (.census epoch sessions) = w := by
  simp only [advance]
  split
  · next h =>
    have := (List.all_eq_true.mp h.2.2) p seen
    simp [Nat.not_le.mpr alive] at this
  · rfl

theorem ignores_titles (w : Wake) (epoch : Nat) (sessions : List SessionRef) :
    advance w (.census epoch (sessions.map (fun p => { p with title := none }))) =
      advance w (.census epoch sessions) := by
  simp [advance,List.all_map,Function.comp_def]

/-- Every external clock step strictly decreases the remaining lease or revokes it. -/
theorem deadline_step {w : Wake} (active : w.phase = .running) :
    (advance w .clock).epoch > w.epoch ∨
    (advance w .clock).deadline - (advance w .clock).now < w.deadline - w.now := by
  simp only [advance, active, true_and]
  split <;> simp [stop] <;> omega

def ticks (w : Wake) : Nat → Wake
  | 0 => w
  | n+1 => ticks (advance w .clock) n

theorem bounded_wake {w : Wake} {n : Nat} (active : w.phase = .running)
    (bound : w.deadline ≤ w.now + n) (time : w.now < w.deadline) :
    (ticks w n).epoch > w.epoch := by
  induction n generalizing w with
  | zero => omega
  | succ n ih =>
    rw [ticks]
    by_cases h : w.deadline ≤ w.now + 1
    · have aux (x : Wake) (k : Nat) : x.epoch ≤ (ticks x k).epoch := by
        induction k generalizing x with
        | zero => exact Nat.le_refl _
        | succ k kk => exact Nat.le_trans (epoch_mono x .clock) (kk _)
      exact Nat.lt_of_lt_of_le (by simp [advance,active,h,stop]) (aux (advance w .clock) n)
    · have eq : advance w .clock = { w with now := w.now + 1 } := by
        simp [advance,active,h]
      rw [eq]
      exact ih active (by simp; omega) (by simp; omega)

structure Environment where
  machine : String
  uid : Nat
  mount : String
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

structure Demand where
  target : Gate
  epoch : Nat
  command : Command
  environment : Environment
  requiredBytes : Nat
  reserveBytes : Nat
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

inductive Agent where
  | idle (session : String)
  | grant (session : String)
  | busy
  | absent
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

/-- A grant is a provider reservation for this operation. An already running
    idle agent consumes no reservation. No repo-local shared-slot counter. -/
def Agent.available (a : Agent) (holder : String) : Bool :=
  match a with
  | .idle actor | .grant actor => decide (actor = holder)
  | .busy | .absent => false

inductive Meter where
  | available
  | depleted (reset : Nat)
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

structure Sample where
  target : Gate
  epoch : Nat
  environment : Environment
  pool : Pool
  authenticated : Bool
  executable : Bool
  freeBytes : Nat
  measuredAt : Nat
  expires : Nat
  agent : Agent
  allowance : Meter
  budget : Meter
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

inductive Measured where
  | observed (sample : Sample)
  | timeout
  | malformed
  | lost
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

/-- Diagnostics are not mixed into the structured transport channel. -/
def observe (frame : String) (_diagnostics : String) : Measured :=
  match Lean.Json.parse frame >>= Lean.fromJson? (α := Sample) with
  | .ok s => .observed s
  | .error _ => .malformed

theorem separate_channels (frame a b : String) : observe frame a = observe frame b := rfl

inductive Fault where
  | isolation | fence | command | binding | timeout | malformed | transport
  | stale | wrongAccount | provider | missingTool | disk | noAgent | noReset
  | quota (untilTime : Nat)
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

/-- A repair request names the exact consumer. The owner is determined by the
    machine. It never authorizes the driver to execute the repair itself. -/
inductive Outcome where
  | perform (d : Demand)
  | commission (g : Gate) (cause : Fault) (owner : Role)
  | wakeAt (g : Gate) (reset : Nat)
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

private def firstFault : List (Bool × Fault) → Option Fault
  | [] => none
  | (ok, why) :: rest => if ok then firstFault rest else some why

private theorem firstFault_cons (ok : Bool) (why : Fault) (tail : List (Bool × Fault)) :
    (firstFault ((ok,why) :: tail)).isNone = true ↔
    ok = true ∧ (firstFault tail).isNone = true := by cases ok <;> simp [firstFault]

def admitFault (g : Gate) (w : Wake) (d : Demand) : Option Fault :=
  firstFault [
    (w.authority.host.production, .isolation),
    (decide (w.phase = .running ∧ d.epoch = w.epoch ∧ w.now < w.deadline), .fence),
    (decide (d.command.authority = w.authority.role ∧
      d.command ∈ w.authority.permitted), .command),
    (decide (d.target = g) && supplied g.repository && supplied g.workUnit &&
      supplied g.holder && supplied d.environment.machine && supplied d.environment.mount,
      .binding)]

def Meter.fault : Meter → Bool × Fault
  | .available => (true, .noReset)
  | .depleted untilTime => (false, .quota untilTime)

private theorem meter_available (meter : Meter) :
    meter.fault.1 = true ↔ meter = .available := by cases meter <;> simp [Meter.fault]

def sampleFault (g : Gate) (w : Wake) (d : Demand) (s : Sample) : Option Fault :=
  firstFault [
    (decide (s.target = g ∧ s.epoch = w.epoch ∧ s.measuredAt ≤ w.now ∧ w.now < s.expires),
      .stale),
    (decide (s.environment = d.environment), .wrongAccount),
    (decide (s.pool = w.authority.role.pool) && s.authenticated, .provider),
    (s.executable, .missingTool),
    s.allowance.fault, s.budget.fault,
    (decide (d.requiredBytes + d.reserveBytes ≤ s.freeBytes), .disk),
    (s.agent.available g.holder, .noAgent)]

def admission (g : Gate) (w : Wake) (d : Demand) : Bool := (admitFault g w d).isNone

def usable (g : Gate) (w : Wake) (d : Demand) (s : Sample) : Bool :=
  (sampleFault g w d s).isNone

private theorem firstFault_test (test : Bool × Fault) (tail : List (Bool × Fault)) :
    (firstFault (test :: tail)).isNone = true ↔
    test.1 = true ∧ (firstFault tail).isNone = true := firstFault_cons _ _ _

private theorem firstFault_empty : (firstFault []).isNone = true := rfl

theorem admission_iff (g : Gate) (w : Wake) (d : Demand) :
    admission g w d ↔ w.authority.host.production ∧ w.phase = .running ∧
      d.epoch = w.epoch ∧ w.now < w.deadline ∧ d.command.authority = w.authority.role ∧
      d.command ∈ w.authority.permitted ∧ d.target = g ∧ supplied g.repository ∧
      supplied g.workUnit ∧ supplied g.holder ∧ supplied d.environment.machine ∧
      supplied d.environment.mount := by
  simp only [admission, admitFault, firstFault_test, firstFault_empty, decide_eq_true_eq,
    Bool.and_eq_true, and_true, and_assoc]

theorem usable_iff (g : Gate) (w : Wake) (d : Demand) (s : Sample) :
    usable g w d s ↔
      s.target = g ∧ s.epoch = w.epoch ∧ s.measuredAt ≤ w.now ∧
      w.now < s.expires ∧ s.environment = d.environment ∧
      s.pool = w.authority.role.pool ∧ s.authenticated ∧ s.executable ∧
      s.allowance = .available ∧ s.budget = .available ∧
      d.requiredBytes + d.reserveBytes ≤ s.freeBytes ∧ s.agent.available g.holder := by
  simp only [usable, sampleFault, firstFault_test, firstFault_empty, meter_available,
    decide_eq_true_eq, Bool.and_eq_true, and_true, and_assoc]

def allowed (g : Gate) (w : Wake) (d : Demand) (m : Measured) : Bool :=
  admission g w d && match m with
    | .observed s => usable g w d s
    | _ => false

def researchAllowed (g : Gate) (w : Wake) (d : Demand) (m : Measured) : Bool :=
  decide (d.command = .dispatch) && allowed g w d m

theorem allowed_iff (g : Gate) (w : Wake) (d : Demand) (m : Measured) :
    allowed g w d m ↔ admission g w d ∧ ∃ s, m = .observed s ∧ usable g w d s := by
  cases m <;> simp [allowed]

theorem grant_authority {g : Gate} {w : Wake} {d : Demand} {m : Measured}
    (ok : allowed g w d m) :
    w.authority.host.production ∧ w.phase = .running ∧ d.epoch = w.epoch ∧
    w.now < w.deadline ∧ d.command.authority = w.authority.role ∧
    d.command ∈ w.authority.permitted ∧ d.target = g := by
  have h := ((allowed_iff ..).mp ok).1
  obtain ⟨a,b,c,e,f,h,i,_⟩ := (admission_iff ..).mp h
  exact ⟨a,b,c,e,f,h,i⟩

theorem research_only {g : Gate} {w : Wake} {d : Demand} {m : Measured}
    (ok : researchAllowed g w d m) :
    d.command = .dispatch ∧ w.authority.role = .driver ∧ d.target = g := by
  simp only [researchAllowed, Bool.and_eq_true, decide_eq_true_eq] at ok
  have h := (grant_authority ok.2).2.2.2.2
  exact ⟨ok.1,by rw [←h.1,ok.1]; rfl,h.2.2⟩

theorem production_only {g : Gate} {w : Wake} {d : Demand} {m : Measured}
    (ok : allowed g w d m) :
    w.authority.host.testing = false ∧
    w.authority.host.node = w.authority.host.productionNode := by
  have h := (grant_authority ok).1
  simp [Host.production] at h
  exact ⟨h.1.1,h.2⟩

theorem fenced_tree {d : Demand} {w : Wake} (old : d.epoch ≤ w.epoch)
    (history : List Signal) (g : Gate) (m : Measured) :
    allowed g (history.foldl advance (stop w)) d m = false := by
  have later (ws : List Signal) (u : Wake) : u.epoch ≤ (ws.foldl advance u).epoch := by
    induction ws generalizing u with
    | nil => exact Nat.le_refl _
    | cons e es ih => exact Nat.le_trans (epoch_mono u e) (ih _)
  apply Bool.eq_false_iff.mpr
  intro ok
  have eq := (grant_authority ok).2.2.1
  have h := later history (stop w)
  change w.epoch + 1 ≤ _ at h
  omega

/-! The native preflight rechecks the same occurrence after collection. A nullable
    holder is the one legitimate empty field, and it must be present on both sides. -/

inductive Field where
  | repository | checkout | runId | workUnit | step | updated | holder
  deriving DecidableEq, Repr

def fields : List Field :=
  [.repository, .checkout, .runId, .workUnit, .step, .updated, .holder]

def Field.key : Field → String
  | .repository => "repository"
  | .checkout => "checkout"
  | .runId => "run_id"
  | .workUnit => "work_unit"
  | .step => "step"
  | .updated => "updated"
  | .holder => "holder"

def Field.nullable (f : Field) : Bool := decide (f = .holder)

abbrev Projection := Field → Option (Option String)

def present (f : Field) : Option (Option String) → Bool
  | none => false
  | some none => f.nullable
  | some (some v) => supplied v

def matchesEpoch (expected actual : Projection) : Bool :=
  fields.all fun f => present f (expected f) && decide (expected f = actual f)

theorem exact_epoch (expected actual : Projection) :
    matchesEpoch expected actual ↔
      expected = actual ∧ ∀ f, present f (expected f) := by
  have complete (f : Field) : f ∈ fields := by cases f <;> simp [fields]
  simp only [matchesEpoch,List.all_eq_true,Bool.and_eq_true,decide_eq_true_eq]
  exact ⟨fun h => ⟨funext fun f => (h f (complete f)).2, fun f => (h f (complete f)).1⟩,
    fun ⟨eq,h⟩ f _ => ⟨h f, by rw [eq]⟩⟩

theorem missing_field_rejected {expected actual : Projection} {f : Field}
    (missing : expected f = none ∨ actual f = none) :
    matchesEpoch expected actual = false := by
  apply Bool.eq_false_iff.mpr
  intro h
  rcases (exact_epoch ..).mp h with ⟨rfl, all⟩
  have empty := missing.elim id id
  simpa [empty, present] using all f

/-- Native projection table. Both key spellings and nullability are generated
    from the same Field list quantified by exact_epoch. -/
def python : String :=
  let table := fields.map fun f => "        (" ++ (Lean.toJson f.key).compress ++ ", " ++
      (if f.nullable then "True" else "False") ++ "),"
  String.intercalate "\n" <|
    ["", "", "def matches_epoch(expected: dict, actual: dict) -> bool:",
     "    if not isinstance(expected, dict) or not isinstance(actual, dict):",
     "        return False", "    for key, nullable in ("] ++ table ++
    ["    ):","        if key not in expected or key not in actual:",
     "            return False", "        v = expected[key]",
     "        if not (nullable and v is None) and not (isinstance(v, str) and v.strip()):",
     "            return False", "        if v != actual[key]:", "            return False",
     "    return True", "", ""]

def decisionFault (g : Gate) (w : Wake) (d : Demand) (m : Measured) : Option Fault :=
  match admitFault g w d with
  | some f => some f
  | none => match m with
    | .observed s => sampleFault g w d s
    | .timeout => some .timeout
    | .malformed => some .malformed
    | .lost => some .transport

def remedy (g : Gate) (now : Nat) : Fault → Outcome
  | .quota atTime => if now < atTime then .wakeAt g atTime else .commission g .noReset .engineer
  | failure => .commission g failure .engineer

def decideAction (g : Gate) (w : Wake) (d : Demand) (m : Measured) : Outcome :=
  match decisionFault g w d m with
  | none => .perform d
  | some failure => remedy g w.now failure

theorem no_fault_iff (g : Gate) (w : Wake) (d : Demand) (m : Measured) :
    decisionFault g w d m = none ↔ allowed g w d m := by
  cases h : admitFault g w d <;> cases m <;>
    simp [decisionFault,h,allowed,admission,usable]

theorem action_iff (g : Gate) (w : Wake) (d : Demand) (m : Measured) (cmd : Demand) :
    decideAction g w d m = .perform cmd ↔ allowed g w d m ∧ cmd = d := by
  rw [← no_fault_iff]
  unfold decideAction
  cases decisionFault g w d m with
  | none => simp [eq_comm]
  | some f => cases f <;> simp [remedy]; split <;> simp

theorem denied_has_owner {g : Gate} {w : Wake} {d : Demand} {m : Measured}
    (denied : allowed g w d m = false) :
    (∃ f, decideAction g w d m = .commission g f .engineer) ∨
    (∃ t > w.now, decideAction g w d m = .wakeAt g t) := by
  unfold decideAction
  cases h : decisionFault g w d m with
  | none => have yes := (no_fault_iff ..).mp h; simp [denied] at yes
  | some f =>
    cases f <;> simp [remedy]
    split <;> simp_all

theorem metered {g : Gate} {w : Wake} {d e : Demand} {s : Sample}
    (effect : decideAction g w d (.observed s) = .perform e) :
    s.environment = d.environment ∧ s.authenticated ∧ s.pool = d.command.authority.pool ∧
    s.executable ∧ s.allowance = .available ∧ s.budget = .available ∧
    d.requiredBytes + d.reserveBytes ≤ s.freeBytes := by
  have ok := ((action_iff ..).mp effect).1
  have role := (grant_authority ok).2.2.2.2.1
  have checked : usable g w d s := (Bool.and_eq_true _ _).mp ok |>.2
  obtain ⟨_,_,_,_,account,pool,auth,tool,window,budget,bytes,_⟩ := (usable_iff ..).mp checked
  exact ⟨account, auth, role.symm ▸ pool, tool, window, budget, bytes⟩

theorem authorization_scope {g : Gate} {w : Wake} {d e : Demand} {s : Sample}
    (effect : decideAction g w d (.observed s) = .perform e) :
    (w.authority.role = .watch → e.command = .inspect ∧ s.pool = .oversight) ∧
    (w.authority.role = .driver → e.command = .dispatch ∧ s.pool = .research) ∧
    (w.authority.role = .engineer → e.command = .remediate ∧ s.pool = .engineering) := by
  obtain ⟨ok,rfl⟩ := (action_iff ..).mp effect
  have role := (grant_authority ok).2.2.2.2.1
  have pool := (metered effect).2.2.1
  rw [←role,pool]
  cases e.command <;> simp [Command.authority,Role.pool]

/-- The reserve and working space are for this operation and this mount alone.
    Reusing a live idle agent changes no other precondition. -/
theorem reuse_idle (g : Gate) (w : Wake) (d : Demand) (s : Sample) :
    allowed g w d (.observed {s with agent := .idle g.holder}) =
      allowed g w d (.observed {s with agent := .grant g.holder}) := by
  simp [allowed,usable,sampleFault,Agent.available]

theorem smaller_job {g : Gate} {w : Wake} {d : Demand} {s : Sample} {bytes : Nat}
    (ok : allowed g w d (.observed s)) (size : bytes ≤ d.requiredBytes) :
    allowed g w {d with requiredBytes := bytes} (.observed s) := by
  have checked : usable g w d s := ((Bool.and_eq_true ..).mp ok).2
  have auth : admission g w d := ((Bool.and_eq_true ..).mp ok).1
  obtain ⟨a,b,c,e,f,h,i,j,k,l,m,n⟩ := (usable_iff ..).mp checked
  exact (Bool.and_eq_true ..).mpr ⟨auth, (usable_iff ..).mpr
    ⟨a,b,c,e,f,h,i,j,k,l,Nat.le_trans (Nat.add_le_add_right size _) m,n⟩⟩

/-- Credits for reclamation require a new measurement taken in the original
    operation's environment and a successful admission of that same demand. -/
def reclaimed (g : Gate) (w : Wake) (d : Demand) (before after : Sample) : Bool :=
  before.environment == d.environment && before.target == g &&
    decide (before.measuredAt < after.measuredAt ∧
      before.freeBytes < d.requiredBytes + d.reserveBytes) &&
    allowed g w d (.observed after)

theorem reclaimed_bytes {g : Gate} {w : Wake} {d : Demand} {before after : Sample}
    (ok : reclaimed g w d before after) :
    before.environment = after.environment ∧ before.freeBytes < after.freeBytes ∧
    decideAction g w d (.observed after) = .perform d := by
  simp only [reclaimed,Bool.and_eq_true,beq_iff_eq,decide_eq_true_eq] at ok
  have effect := (action_iff g w d (.observed after) d).mpr ⟨ok.2,rfl⟩
  obtain ⟨eq,_,_,_,_,_,bytes⟩ := metered effect
  exact ⟨ok.1.1.1.trans eq.symm, Nat.lt_of_lt_of_le ok.1.2.2 bytes, effect⟩

/-! Durable operation supervision. Gate identifies the exact original obligation.
    Frame is local to a repository. Missing observations yield local repairs.
    A single operation owns one ledger through every wake. -/

structure Frame where
  wake : Wake
  demand : Demand
  measured : Measured
  deriving Repr

inductive Duty where
  | send
  | consume (message : String)
  | validate (message : String)
  | closed
  deriving DecidableEq, Repr

inductive Incident where
  | preflight (cause : Fault)
  | uncertain (attempt : Nat)
  | noUptake (message : String)
  | noAcceptance (message : String)
  deriving DecidableEq, Repr

inductive Scope where
  | consumer | mechanism
  deriving DecidableEq, Repr

inductive Order where
  | transmit (demand : Demand)
  | inspect (message : String)
  | check (message : String)
  | repair (incident : Incident) (owner : Role) (scope : Scope)
  | alarm (reset : Nat)
  | retired
  deriving DecidableEq, Repr

inductive Result where
  | rejected (incident : Incident)
  | confirmed (message : String)
  | consumed (message : String)
  | accepted (message : String)
  | remedied
  | waiting (reset : Nat)
  | inactive
  deriving DecidableEq, Repr

structure Entry where
  attempt : Nat
  issued : Order
  outcome : Result
  deriving Repr

structure Ledger where
  target : Gate
  environment : Environment
  duty : Duty := .send
  incident : Option Incident := none
  failures : Nat := 0
  reset : Nat := 0
  history : List Entry := []
  deriving Repr

def Ledger.openWork (s : Ledger) : Bool :=
  decide (s.duty ≠ .closed ∨ s.incident ≠ none ∨ s.reset ≠ 0)

def Ledger.scope (s : Ledger) : Scope :=
  if 1 < s.failures then .mechanism else .consumer

def request (s : Ledger) (f : Frame) : Order :=
  match s.incident with
  | some incident => .repair incident .engineer s.scope
  | none =>
    if f.wake.now < s.reset then .alarm s.reset else
    match s.duty with
    | .send =>
      if s.environment ≠ f.demand.environment then
        .repair (.preflight .wrongAccount) .engineer s.scope
      else match decideAction s.target f.wake f.demand f.measured with
      | .perform d => .transmit d
      | .commission _ fault owner => .repair (.preflight fault) owner s.scope
      | .wakeAt _ reset => .alarm reset
    | .consume id => .inspect id
    | .validate id => .check id
    | .closed => if s.reset = 0 then .retired else .repair (.preflight .stale) .engineer s.scope

theorem no_abandonment (s : Ledger) (f : Frame) :
    request s f = .retired ↔ s.openWork = false := by
  simp only [request,Ledger.openWork,decide_eq_false_iff_not,not_or]
  cases s.incident with
  | some _ => simp
  | none =>
    cases s.duty <;> simp
    · split
      · simp
      · split
        · split <;> simp
        · simp
    · split <;> simp
    · split <;> simp
    · split <;> rename_i h
      · have : s.reset ≠ 0 := by omega
        simp [this]
      · split <;> simp_all

theorem transmit_safe {s : Ledger} {f : Frame} {d : Demand}
    (sent : request s f = .transmit d) :
    s.incident = none ∧ s.duty = .send ∧ d = f.demand ∧ s.environment = f.demand.environment ∧
    allowed s.target f.wake d f.measured := by
  unfold request at sent
  split at sent
  · contradiction
  · rename_i clean
    split at sent
    · contradiction
    · split at sent
      · rename_i ready
        split at sent
        · contradiction
        rename_i matchEnv
        split at sent
        · rename_i cmd selected
          have eq := ((action_iff ..).mp selected)
          cases sent
          exact ⟨clean, ready, eq.2, Classical.byContradiction matchEnv, eq.2.symm ▸ eq.1⟩
        · contradiction
        · contradiction
      · contradiction
      · contradiction
      · split at sent <;> contradiction

theorem dispatch_complete {s : Ledger} {f : Frame} (clean : s.incident = none)
    (due : s.reset ≤ f.wake.now) (ready : s.duty = .send)
    (env : s.environment = f.demand.environment)
    (ok : allowed s.target f.wake f.demand f.measured) :
    request s f = .transmit f.demand := by
  simp [request,clean,ready,env,Nat.not_lt.mpr due, (action_iff _ _ _ _ f.demand).mpr ⟨ok,rfl⟩]

/-- A delivery is checked against an exact obligation and monotonically issued
    attempt number. A lost reply requires reconciliation of that same attempt
    before transmission may be repeated. -/
structure Delivery where
  gate : Gate
  attempt : Nat
  message : String
  deriving DecidableEq, Repr

def Delivery.matches (receipt : Delivery) (target : Gate) (n : Nat) : Bool :=
  decide (receipt.gate = target ∧ receipt.attempt = n) && supplied receipt.message

inductive Feedback (α : Type) where
  | missing
  | delivery (receipt : Delivery)
  | applied (receipt : Delivery)
  | certified (receipt : Delivery) (certificate : α)
  | repaired (engineer : Frame) (receipt : Delivery) (certificate : α)

/-- An external checker binds an accepted work product to its exact target
    and message. The repair checker independently requires consumer evidence.
    For uncertain transmissions it must certify non-delivery. A discovered
    delivery takes the other reconciliation branch. -/
structure Checks (α : Type) where
  accept : Gate → String → α → Bool
  repair : Gate → Incident → Scope → α → Bool

variable {α : Type}

/-- Repair execution has its own authorization, meter, process and allowance.
    The engineering action must reach the same consumer environment. -/
def engineeringReady (g : Gate) (environment : Environment) (engineer : Frame) : Bool :=
  decide (engineer.demand.command = .remediate ∧ engineer.demand.environment = environment) &&
  allowed g engineer.wake engineer.demand engineer.measured

theorem engineering_authority {g : Gate} {environment : Environment} {engineer : Frame}
    (ok : engineeringReady g environment engineer) :
    engineer.wake.authority.role = .engineer ∧ engineer.demand.target = g ∧
      ∃ s, engineer.measured = .observed s ∧ s.environment = environment ∧
        s.pool = .engineering ∧ s.executable ∧ s.allowance = .available ∧ s.budget = .available := by
  simp only [engineeringReady, Bool.and_eq_true, decide_eq_true_eq] at ok
  obtain ⟨_,s,h,service⟩ := (allowed_iff ..).mp ok.2
  obtain ⟨_,_,_,_,env,pool,_,exec,grant,budget,_⟩ := (usable_iff ..).mp service
  have a := (grant_authority ok.2).2.2.2.2
  have role : engineer.wake.authority.role = .engineer := by rw [←a.1,ok.1.1]; rfl
  exact ⟨role,a.2.2,s,h,env.trans ok.1.2,by rw [pool,role]; rfl,exec,grant,budget⟩

def assess (checks : Checks α) (s : Ledger) (a : Order) (response : Feedback α) : Result :=
  match a with
  | .retired => .inactive
  | .alarm reset => .waiting reset
  | .transmit _ =>
    if let .delivery r := response then
      if r.matches s.target s.history.length then .confirmed r.message
      else .rejected (.uncertain s.history.length)
    else .rejected (.uncertain s.history.length)
  | .inspect msg =>
    if let .applied r := response then
      if r.matches s.target s.history.length && r.message == msg then .consumed msg
      else .rejected (.noUptake msg)
    else .rejected (.noUptake msg)
  | .check msg =>
    if let .certified r c := response then
      if r.matches s.target s.history.length && r.message == msg && checks.accept s.target msg c
      then .accepted msg else .rejected (.noAcceptance msg)
    else .rejected (.noAcceptance msg)
  | .repair fault _ scope =>
    match response with
    | .repaired engineer r c =>
      if engineeringReady s.target s.environment engineer && r.matches s.target s.history.length && checks.repair s.target fault scope c
      then .remedied else .rejected fault
    | .delivery r =>
      if let .uncertain n := fault then
        if r.matches s.target n then .confirmed r.message else .rejected fault
      else .rejected fault
    | _ => .rejected fault

def storeResult (s : Ledger) (a : Order) (r : Result) : Ledger :=
  let written := { s with history := ⟨s.history.length, a, r⟩ :: s.history }
  match r with
  | .inactive => s
  | .rejected error =>
    { written with incident := some error, failures := s.failures + 1, reset := 0 }
  | .remedied => { written with incident := none, reset := 0 }
  | .waiting t => { written with reset := t }
  | .confirmed msg => { written with duty := .consume msg, incident := none, reset := 0 }
  | .consumed msg => { written with duty := .validate msg, incident := none, reset := 0 }
  | .accepted _ => { written with duty := .closed, incident := none, reset := 0 }

def tick (checks : Checks α) (s : Ledger) (f : Frame) (response : Feedback α) : Ledger :=
  let a := request s f
  storeResult s a (assess checks s a response)

theorem same_obligation (checks : Checks α) (s : Ledger) (f : Frame) (r : Feedback α) :
    (tick checks s f r).target = s.target := by
  simp only [tick]
  cases assess checks s (request s f) r <;> rfl

theorem failure_ownership (checks : Checks α) (s : Ledger) (f next : Frame) (r : Feedback α)
    (err : Incident) (failure : assess checks s (request s f) r = .rejected err) :
    let t := tick checks s f r
    t.history = ⟨s.history.length,request s f,.rejected err⟩ :: s.history ∧
    t.duty = s.duty ∧ t.openWork ∧
    request t next = .repair err .engineer t.scope := by
  simp only [tick,failure,storeResult]
  simp [Ledger.openWork,request]

theorem repeated_failure_escalates (checks : Checks α) (s : Ledger) (f next : Frame)
    (r : Feedback α) (earlier : 0 < s.failures)
    (err : Incident) (failure : assess checks s (request s f) r = .rejected err) :
    request (tick checks s f r) next = .repair err .engineer .mechanism := by
  rw [(failure_ownership checks s f next r err failure).2.2.2]
  simp only [Ledger.scope,tick,failure,storeResult]
  simp [earlier]

theorem missed_repair (checks : Checks α) (s : Ledger) (f : Frame) {i : Incident}
    (pending : s.incident = some i) :
    (tick checks s f .missing).incident = some i ∧
    (tick checks s f .missing).duty = s.duty := by
  simp [tick,request,pending,assess,storeResult]

theorem delivery_credit {s : Ledger} {a : Order} {checks : Checks α} {r : Feedback α}
    {id : String} (ok : assess checks s a r = .confirmed id) :
    ∃ receipt, r = .delivery receipt ∧ receipt.gate = s.target ∧
      receipt.message = id ∧ supplied id ∧
      ((∃ d, a = .transmit d ∧ receipt.attempt = s.history.length) ∨
       (∃ owner scope, a = .repair (.uncertain receipt.attempt) owner scope)) := by
  cases a <;> cases r <;> simp [assess] at ok
  all_goals first | split at ok <;> simp_all [Delivery.matches] | contradiction
  all_goals split at ok <;> simp_all

theorem acceptance_chain {s : Ledger} {f : Frame} {checks : Checks α} {r : Feedback α}
    {id : String} (ok : assess checks s (request s f) r = .accepted id) :
    request s f = .check id ∧ ∃ receipt c, r = .certified receipt c ∧
      receipt.gate = s.target ∧ receipt.attempt = s.history.length ∧
      receipt.message = id ∧ supplied id ∧ checks.accept s.target id c := by
  generalize request s f = a at *
  cases a <;> cases r <;> simp [assess] at ok
  all_goals split at ok <;> try contradiction
  · rename_i msg receipt c h
    simp only [Bool.and_eq_true,Delivery.matches,decide_eq_true_eq] at h
    cases ok
    exact ⟨rfl, receipt, c, rfl, h.1.1.1.1, h.1.1.1.2, h.1.2, h.1.2 ▸ h.1.1.2, h.2⟩
  · split at ok <;> contradiction

theorem closure_requires_certificate {s : Ledger} {f : Frame} {checks : Checks α}
    {r : Feedback α} (unfinished : s.duty ≠ .closed)
    (complete : (tick checks s f r).duty = .closed) :
    ∃ id receipt c, request s f = .check id ∧ r = .certified receipt c ∧
      receipt.gate = s.target ∧ receipt.attempt = s.history.length ∧
      receipt.message = id ∧ supplied id ∧ checks.accept s.target id c := by
  simp only [tick] at complete
  cases h : assess checks s (request s f) r <;> simp [h,storeResult,unfinished] at complete
  obtain ⟨eq,d,c,p⟩ := acceptance_chain h
  exact ⟨_,d,c,eq,p⟩

theorem immutable_history (checks : Checks α) (s : Ledger) (f : Frame) (r : Feedback α)
    (openDuty : s.openWork) :
    (tick checks s f r).history = ⟨s.history.length,request s f,
      assess checks s (request s f) r⟩ :: s.history := by
  have active : request s f ≠ .retired := fun h => by
    have := (no_abandonment s f).mp h
    simp [openDuty] at this
  simp only [tick]
  cases k : assess checks s (request s f) r <;> try rfl
  unfold assess at k
  split at k <;> try contradiction
  all_goals repeat (first | contradiction | split at k)

theorem retry_after_alarm {s : Ledger} {f next : Frame} {checks : Checks α}
    {r : Feedback α} {t : Nat} (ready : s.duty = .send)
    (clean : s.incident = none) (waited : request s f = .alarm t)
    (reset : t ≤ next.wake.now) (env : s.environment = next.demand.environment)
    (ok : allowed s.target next.wake next.demand next.measured) :
    let after := tick checks s f r
    after.openWork ∧ after.target = s.target ∧ request after next = .transmit next.demand := by
  simp only [tick,waited,assess,storeResult]
  exact ⟨by simp [Ledger.openWork,ready], trivial, dispatch_complete clean reset ready env ok⟩

/-! Composition indexes obligations by canonical repository, with no queue of
    winners. A blocked repository receives an order in the same round as an
    independent repository's transmission. -/

variable {ι : Type}

def round (checks : Checks α) (ledgers : ι → Ledger) (frames : ι → Frame)
    (responses : ι → Feedback α) : ι → Ledger :=
  fun i => tick checks (ledgers i) (frames i) (responses i)

theorem noninterference {checks : Checks α} {s t : ι → Ledger} {f g : ι → Frame}
    {r u : ι → Feedback α} {i : ι}
    (localState : s i = t i) (localFrame : f i = g i) (localReply : r i = u i) :
    request (s i) (f i) = request (t i) (g i) ∧
      round checks s f r i = round checks t g u i := by
  simp [round,localState,localFrame,localReply]

def green (repositories : List ι) (ledgers : ι → Ledger) : Bool :=
  repositories.all fun i => !(ledgers i).openWork

theorem no_false_green {repositories : List ι} {ledgers : ι → Ledger}
    (cover : ∀ i, i ∈ repositories) :
    green repositories ledgers ↔
      ∀ i, (ledgers i).duty = .closed ∧ (ledgers i).incident = none ∧ (ledgers i).reset = 0 := by
  simp [green,List.all_eq_true,cover,Ledger.openWork]

/-- Resource availability and receipts are external facts. None of these
    assumptions mention which order is issued, the next state or the rank. -/
def RepairEvidence (checks : Checks α) (s : Ledger) (i : Incident) (r : Feedback α) : Prop :=
  ∃ frame receipt c, r = .repaired frame receipt c ∧
    engineeringReady s.target s.environment frame ∧
    receipt.matches s.target s.history.length ∧
    checks.repair s.target i s.scope c

def Adequate (checks : Checks α) (s : Ledger) (f : Frame) (r : Feedback α) : Prop :=
  match s.incident with
  | some i => RepairEvidence checks s i r
  | none => s.reset ≤ f.wake.now ∧
    match s.duty with
    | .send => s.environment = f.demand.environment ∧
      allowed s.target f.wake f.demand f.measured ∧
      ∃ receipt, r = .delivery receipt ∧ receipt.matches s.target s.history.length
    | .consume id => ∃ receipt, r = .applied receipt ∧
      receipt.matches s.target s.history.length ∧ receipt.message = id
    | .validate id => ∃ receipt c, r = .certified receipt c ∧
      receipt.matches s.target s.history.length ∧ receipt.message = id ∧
      checks.accept s.target id c
    | .closed => s.reset = 0 ∨ RepairEvidence checks s (.preflight .stale) r

def rank (s : Ledger) : Nat :=
  (if s.incident ≠ none ∨ s.duty = .closed ∧ s.reset ≠ 0 then 1 else 0) +
  match s.duty with
  | .send => 3
  | .consume _ => 2
  | .validate _ => 1
  | .closed => 0

theorem rank_bound (s : Ledger) : rank s ≤ 4 := by
  unfold rank
  split <;> split <;> decide

theorem rank_zero (s : Ledger) : rank s = 0 ↔ s.openWork = false := by
  unfold rank
  cases d : s.duty <;> simp [Ledger.openWork,d]

theorem descent {checks : Checks α} {s : Ledger} {f : Frame} {r : Feedback α}
    (active : s.openWork) (env : Adequate checks s f r) :
    rank (tick checks s f r) < rank s := by
  cases h : s.incident with
  | some i =>
    simp only [Adequate,h] at env
    obtain ⟨frame,d,c,rfl,a,b,e⟩ := env
    simp [tick,request,h,assess,a,b,e,storeResult,rank]
  | none =>
    simp only [Adequate,h] at env
    obtain ⟨due,env⟩ := env
    cases k : s.duty with
    | send =>
      simp only [k] at env
      obtain ⟨env,ok,d,rfl,matchD⟩ := env
      simp [tick,dispatch_complete h due k env ok,assess,matchD,storeResult,rank,h,k]
    | consume id =>
      simp only [k] at env
      obtain ⟨d,rfl,matchD,eq⟩ := env
      simp [tick,request,h,k,Nat.not_lt.mpr due,assess,matchD,eq,storeResult,rank]
    | validate id =>
      simp only [k] at env
      obtain ⟨d,c,rfl,matchD,eq,cert⟩ := env
      simp [tick,request,h,k,Nat.not_lt.mpr due,assess,matchD,eq,cert,storeResult,rank]
    | closed =>
      simp only [k] at env
      have ne : s.reset ≠ 0 := by simpa [Ledger.openWork,k,h] using active
      obtain ⟨frame,d,c,rfl,a,b,e⟩ := env.resolve_left ne
      simp [tick,request,h,k,Nat.not_lt.mpr due,ne,assess,a,b,e,storeResult,rank]

theorem closed_fixed (checks : Checks α) (s : Ledger) (f : Frame) (r : Feedback α)
    (done : s.openWork = false) :
    tick checks s f r = s := by
  simp only [tick,(no_abandonment s f).mpr done,assess,storeResult]

/-- After any prefix, four consecutive adequate rounds suffice even from a
    pending incident. No hypothesis on the other repositories, their arrivals,
    provider availability, clock, observations or eventual responses. -/
theorem no_starvation {checks : Checks α} {s : Nat → ι → Ledger} {f : Nat → ι → Frame}
    {r : Nat → ι → Feedback α} (next : ∀ n, s (n+1) = round checks (s n) (f n) (r n))
    (i : ι) (t : Nat)
    (healthy : ∀ n, t ≤ n → n < t + 4 → Adequate checks (s n i) (f n i) (r n i)) :
    (s (t + 4) i).openWork = false := by
  have advanceRank (n : Nat) (a : t ≤ n) (b : n < t + 4) :
      rank (s (n+1) i) ≤ rank (s n i) - 1 := by
    rw [next n,round]
    cases h : (s n i).openWork with
    | false => rw [closed_fixed _ _ _ _ h, (rank_zero _).mpr h]; exact Nat.le_refl _
    | true => have := descent h (healthy n a b); omega
  apply (rank_zero _).mp
  have b := rank_bound (s t i)
  have h0 := advanceRank t (by omega) (by omega)
  have h1 := advanceRank (t+1) (by omega) (by omega)
  have h2 := advanceRank (t+2) (by omega) (by omega)
  have h3 := advanceRank (t+3) (by omega) (by omega)
  change rank (s (t + 2) i) ≤ _ at h1
  change rank (s (t + 3) i) ≤ _ at h2
  change rank (s (t + 4) i) ≤ _ at h3
  omega

/-- A commissioned repair must present the engineering environment, admission
    and consumer evidence. A timeout alone can never discharge an incident. -/
theorem repair_authorized {checks : Checks α} {s : Ledger} {f : Frame} {r : Feedback α}
    {i : Incident} (pending : s.incident = some i)
    (removed : assess checks s (request s f) r = .remedied) :
    RepairEvidence checks s i r := by
  simp only [request,pending] at removed
  cases r <;> simp only [assess] at removed <;> try contradiction
  · split at removed <;> try contradiction
    split at removed <;> contradiction
  · split at removed <;> try contradiction
    rename_i h
    simp only [Bool.and_eq_true] at h
    exact ⟨_,_,_,rfl,h.1.1,h.1.2,h.2⟩

end OpenMath.Supervision
