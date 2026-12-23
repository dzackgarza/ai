import Lean.Data.Json
import Management

/-!
A consumer accepts a native execution only after the observations for that
assignment, candidate and operation have been replayed in order. Inputs to
this checker must come from the authoritative plan and authenticated event
sources. The checker establishes linkage and ordering, while the source
checker, reviewer and deployment adapter attest to the effects they observe.
-/
namespace OpenMath.Evidence
open Management

deriving instance Lean.FromJson, Lean.ToJson for Management.Binding
deriving instance Lean.FromJson, Lean.ToJson for Management.Ticket

structure Address where
  team : String
  project : String
  session : String
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

/-- Paths are relative to a registered checkout ID, including sibling worktrees. -/
structure File where
  path : List String
  digest : String
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

def File.valid (f : File) : Bool :=
  supplied f.digest && !f.path.isEmpty && f.path.all fun s =>
    supplied s && s != "." && s != ".." && !s.contains '/' && !s.contains '\\' && !s.contains '\u0000'

inductive Route where
  | provider
  | git
  | local
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

/-- A prerequisite is a revision of an input with its own native checker.
It cannot be introduced by an observation or a failed execution guard. -/
structure Required where
  id : String
  revision : String
  checker : String
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

/-- Frozen when the assignment is authorized. The correction identifies the
single operative instruction. Archived instructions are never concatenated. -/
structure Scope where
  repository : String
  planRevision : String
  checkout : String
  artifact : String
  acceptance : String
  consumer : String
  correction : String
  generation : Nat
  address : Address
  checker : String
  reviewer : String
  publisher : String
  executor : String
  route : Route
  request : File
  paths : List (List String)
  inputs : List Required := []
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

structure Commission where
  key : Binding
  scope : Scope
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

/-- Only the sealer serializes the canonical UTF-8 commission. Store its
literal bytes alongside the parsed observation. Admission never reconstructs
them via the JSON library of a different runtime. -/
def Commission.text (p : Commission) : String := (Lean.toJson p).compress

def Commission.bytes (p : Commission) : ByteArray := p.text.toUTF8

/-- Content identity is independent of the mutable tip of the author's checkout. -/
structure Candidate where
  revision : String
  files : List File
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

/-- A ticket for closing a managed run. No output or final cursor is required
to authorize work. The candidate is fixed when review is requested. -/
structure Subject extends Scope where
  ticket : Ticket
  candidate : Candidate
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

def Subject.issue (e : Subject) : Commission := ⟨e.ticket.key, e.toScope⟩

inductive Verdict where
  | passed | refused | pending | retracted
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

inductive Delivery where
  | delivered (message : String)
  | skipped | unknown | failed
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

structure Review where
  commission : Commission
  candidate : Candidate
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

def Subject.review (e : Subject) : Review := ⟨e.issue,e.candidate⟩

/-- Every observed effect carries its subject. Transport, intake, review,
publication, installation and the original operation are distinct events. -/
inductive Observation where
  | commissioned (unit : Commission) (wire : String)
  | delivered (unit : Commission) (destination : Address) (instruction : File) (outcome : Delivery)
  | consumed (unit : Commission) (recipient : Address) (message : String) (instruction : File)
      (inputs : List (Required × Verdict))
  | checked (request : Review) (checker : String) (result : Verdict)
  | reviewed (request : Review) (reviewer : String) (readback : File)
      (inputs : List (Required × Verdict)) (result : Verdict)
  | published (request : Review) (publisher : String) (route : Route) (readback : Candidate)
  | installed (request : Review) (executor : String) (readback : Candidate)
  | used (request : Review) (ticket : Ticket) (executor operation : String) (result : Verdict)
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

/-- The trusted adapter reads this per-operation journal independently of
the claimant. Each record contains the authenticated writer, its monotone
position in the source and the actual event. The current subject includes
the repository, plan revision, authority, generation and terminal ticket. -/
structure Record where
  issuer : String
  position : Nat
  event : Observation
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

structure Source where
  current : Subject
  journal : List Record
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

structure Certificate where
  ticket : Ticket
  message : String
  observations : List Observation
  source : Source
  deriving DecidableEq, Repr, Lean.FromJson, Lean.ToJson

def issuers (p : Subject) : List String :=
  [p.ticket.key.authority, p.ticket.key.authority, p.address.session,
    p.checker, p.reviewer, p.publisher, p.executor, p.executor]

def sourced (p : Subject) (c : Certificate) : Bool :=
  decide (c.source.current = p ∧
    c.source.journal.map Record.event = c.observations ∧
    c.source.journal.map Record.issuer = issuers p ∧
    (c.source.journal.map Record.position).Pairwise (· < ·) ∧
    p.checker ≠ p.address.session)

def Commission.valid (p : Commission) : Bool :=
  let t := p.scope
  p.key.valid && [t.repository,t.planRevision,t.checkout,t.artifact,t.acceptance,
    t.consumer,t.correction,t.address.team,t.address.project,t.address.session,
    t.checker,t.reviewer,t.publisher,t.executor].all supplied &&
    t.address.session != "@CHAT@" && t.reviewer != t.address.session &&
    t.request.valid && t.request.digest == t.correction &&
    !t.paths.isEmpty && (t.paths.map fun path => File.valid ⟨path,t.artifact⟩).all id &&
    decide t.paths.Nodup && decide (t.inputs.map (·.id)).Nodup &&
    t.inputs.all (fun x => x.id != p.key.workUnit && [x.id,x.revision,x.checker].all supplied)

def Subject.valid (p : Subject) : Bool :=
  p.issue.valid && decide (p.ticket.holder = some p.address.session) &&
    supplied p.candidate.revision && p.candidate.files.all File.valid &&
    decide (p.candidate.files.map (·.path) = p.paths)

def instruction (p : Commission) (message : String) : List Observation :=
  [.commissioned p p.text,
   .delivered p p.scope.address p.scope.request (.delivered message),
   .consumed p p.scope.address message p.scope.request (p.scope.inputs.map fun i => (i, .passed))]

def checks (p : Subject) : List Observation :=
  [.checked p.review p.checker .passed,
   .reviewed p.review p.reviewer p.request (p.inputs.map fun i => (i, .passed)) .passed,
   .published p.review p.publisher p.route p.candidate,
   .installed p.review p.executor p.candidate,
   .used p.review p.ticket p.executor p.consumer .passed]

def protocol (p : Subject) (message : String) : List Observation :=
  instruction p.issue message ++ checks p

/-- Consume exactly the next event. A mismatch preserves the full pending
suffix at the caller. Reconciliation obtains a corrected observation. -/
def consume : List Observation → Observation → Option (List Observation)
  | x :: xs, y => if x = y then some xs else none
  | [], _ => none

def replay : List Observation → List Observation → Option (List Observation)
  | todo, [] => some todo
  | todo, e :: es => (consume todo e).bind (replay · es)

def accept (p : Subject) (c : Certificate) : Bool :=
  p.valid && supplied c.message && decide (p.ticket = c.ticket) &&
    decide (replay (protocol p c.message) c.observations = some []) && sourced p c

def closed (s : Session) : Bool :=
  match s.cursor with
  | .active ⟨[],env⟩ => s.blocked.isNone && env "$failed" == ""
  | _ => false

def sealRun (s : Session) (p : Subject) (c : Certificate) : Bool :=
  closed s && decide (s.ticket = p.ticket) && accept p c

/-- The execution adapter can check intake against a frozen commission
before any candidate exists. -/
def authorize (p : Commission) (message : String) (seen : List Observation) : Bool :=
  p.valid && supplied message && decide (replay (instruction p message) seen = some [])

theorem consume_iff {todo rest : List Observation} {e : Observation} :
    consume todo e = some rest ↔ todo = e :: rest := by
  cases todo with
  | nil => simp [consume]
  | cons x xs => by_cases h : x = e <;> simp [consume,h]

/-- Every accepted prefix leaves exactly the unconsumed suffix. A gap,
reordering, duplicate or substituted subject fails even if the tail matches. -/
theorem replay_exact {todo xs rest : List Observation} :
    replay todo xs = some rest ↔ todo = xs ++ rest := by
  induction xs generalizing todo with
  | nil => simp [replay]
  | cons e xs ih =>
    simp only [replay,Option.bind_eq_some_iff,consume_iff,ih,List.cons_append]
    constructor
    · rintro ⟨_,rfl,rfl⟩; rfl
    · intro h; exact ⟨_,h,rfl⟩

theorem replay_shrinks {todo xs rest : List Observation} (ok : replay todo xs = some rest)
    (progress : xs ≠ []) : rest.length < todo.length := by
  rw [replay_exact.mp ok, List.length_append]
  have h : xs.length ≠ 0 := by simpa using progress
  omega

/-- A valid nonterminal prefix has a unique next admissible observation
and one fewer outstanding checks afterwards. External observation delivery
is a separate assumption. The rejected transition has no successor. -/
theorem pending_step {todo seen rest : List Observation} (h : replay todo seen = some rest)
    (pending : rest ≠ []) :
    ∃ e next, replay todo (seen ++ [e]) = some next ∧ next.length + 1 = rest.length ∧
      ∀ x tail, replay todo (seen ++ [x]) = some tail → x = e ∧ tail = next := by
  cases rest with
  | nil => contradiction
  | cons e next =>
    refine ⟨e,next, replay_exact.mpr ?_,rfl,?_⟩
    · simp [replay_exact.mp h]
    · intro x tail ok
      have eq := (replay_exact.mp ok).symm.trans (replay_exact.mp h)
      simp at eq
      exact eq

theorem unique_completion {todo seen rest : List Observation} (h : replay todo seen = some rest)
    (more : List Observation) : replay todo (seen ++ more) = some [] ↔ more = rest := by
  simp [replay_exact,replay_exact.mp h,eq_comm (a := rest)]

theorem authorize_iff {p : Commission} {message : String} {xs : List Observation} :
    authorize p message xs ↔ p.valid ∧ supplied message ∧ xs = instruction p message := by
  simp only [authorize,Bool.and_eq_true,decide_eq_true_eq,replay_exact,List.append_nil,
    and_assoc,eq_comm (a := instruction p message)]

structure Accepted (p : Subject) (c : Certificate) : Prop where
  valid : p.valid
  message : supplied c.message
  ticket : p.ticket = c.ticket
  trace : c.observations = protocol p c.message
  source : sourced p c

theorem accept_iff {p : Subject} {c : Certificate} : accept p c ↔ Accepted p c := by
  simp only [accept,Bool.and_eq_true,decide_eq_true_eq,replay_exact,List.append_nil]
  constructor
  · rintro ⟨⟨⟨⟨v,m⟩,t⟩,tr⟩,src⟩
    exact ⟨v,m,t,tr.symm,src⟩
  · intro h
    exact ⟨⟨⟨⟨h.valid,h.message⟩,h.ticket⟩,h.trace.symm⟩,h.source⟩

structure Closed (s : Session) : Prop where
  active : s.cursor = .active s.cursor.current
  done : s.cursor.current.stack = []
  clear : s.blocked = none
  success : s.cursor.current.env "$failed" = ""

theorem closed_iff {s : Session} : closed s ↔ Closed s := by
  cases s with
  | mk k r h b n =>
    cases r with
    | active st =>
      cases st with
      | mk stack env =>
        cases stack with
        | nil =>
          simp only [closed,Bool.and_eq_true, Option.isNone_iff_eq_none,beq_iff_eq]
          exact ⟨fun ⟨hb,he⟩ => ⟨rfl,rfl,hb,he⟩,fun ok => ⟨ok.clear,ok.success⟩⟩
        | cons f fs =>
          constructor
          · simp [closed]
          · intro ok; cases ok.done
    | held st =>
      constructor
      · simp [closed]
      · intro ok; cases ok.active

theorem seal_iff {s : Session} {p : Subject} {c : Certificate} :
    sealRun s p c ↔ Closed s ∧ s.ticket = p.ticket ∧ Accepted p c := by
  simp only [sealRun,Bool.and_eq_true,decide_eq_true_eq,closed_iff,accept_iff,and_assoc]

theorem seal_sound {s : Session} {p : Subject} {c : Certificate} (h : sealRun s p c) :
    Closed s ∧ s.ticket = p.ticket ∧ Accepted p c := seal_iff.mp h

open Execution in
theorem sealed_trace {key : Binding} {program : Code} {env : Env}
    {s t : Session} {qs : List Request} {p : Subject} {c : Certificate}
    (initial : admit key program env = some s) (steps : applyAll s qs = some t)
    (h : sealRun t p c) :
    ∃ rs, Execution.replay (start program env) rs = some t.cursor ∧
      Trace rs.length (start program env) t.cursor ∧
      rs.countP Receipt.advances ≤ program.cost ∧ Closed t ∧
      t.ticket = c.ticket ∧ c.observations = protocol p c.message := by
  obtain ⟨rs,path,trace,bound⟩ := managed_trace initial steps
  obtain ⟨done,ticket,ok⟩ := seal_sound h
  exact ⟨rs,path,trace, Nat.le_trans (Nat.le_add_right _ _) bound,
    done,ticket.trans ok.ticket,ok.trace⟩

/-- Functional dependency from a certificate to its entire expected subject.
This covers all fields, including amended instructions and actor assignments. -/
theorem unique_subject {p q : Subject} {c : Certificate} (h : Accepted p c) (k : Accepted q c) :
    p = q := by
  have ht := h.ticket.trans k.ticket.symm
  have tr := h.trace.symm.trans k.trace
  have hr : p.review = q.review := by
    have hi := congrArg (fun xs => (xs.drop 3).head?) tr
    exact (Observation.checked.inj (Option.some.inj hi)).1
  have hs : p.toScope = q.toScope := congrArg (fun r => r.commission.scope) hr
  have hc : p.candidate = q.candidate := congrArg Review.candidate hr
  cases p; cases q
  cases hs; cases ht; cases hc
  rfl

theorem obsolete_rejected {p q : Subject} {c : Certificate}
    (h : accept p c) (change : p ≠ q) : accept q c = false := by
  exact Bool.eq_false_iff.mpr fun hq =>
    change (unique_subject (accept_iff.mp h) (accept_iff.mp hq))

theorem correction_invalidates {p q : Subject} {c : Certificate}
    (h : accept p c) (change : p.correction ≠ q.correction ∨ p.generation ≠ q.generation) :
    accept q c = false := by
  apply obsolete_rejected h
  rintro rfl
  simp at change

theorem amendment_invalidates {p q : Subject} {c : Certificate}
    (h : accept p c) (change : p.issue ≠ q.issue ∨ p.candidate ≠ q.candidate) :
    accept q c = false := by
  apply obsolete_rejected h
  rintro rfl
  simp at change

theorem valid_subject {p : Subject} : p.valid ↔
    p.issue.valid ∧ p.ticket.holder = some p.address.session ∧
    supplied p.candidate.revision ∧ (∀ f ∈ p.candidate.files, f.valid) ∧
    p.candidate.files.map File.path = p.paths := by
  simp [Subject.valid,and_assoc]

theorem exact_commission {p : Commission} (h : p.valid) :
    p.key.valid ∧ p.scope.address.session ≠ "@CHAT@" ∧
    p.scope.reviewer ≠ p.scope.address.session ∧
    p.scope.request.valid ∧ p.scope.request.digest = p.scope.correction ∧
    p.scope.paths ≠ [] ∧ p.scope.paths.Nodup ∧
    (p.scope.inputs.map Required.id).Nodup ∧
    (∀ i ∈ p.scope.inputs, i.id ≠ p.key.workUnit ∧ supplied i.id ∧
      supplied i.revision ∧ supplied i.checker) := by
  simp only [Commission.valid,Bool.and_eq_true,bne_iff_ne,beq_iff_eq,
    Bool.not_eq_true',List.all_eq_true,decide_eq_true_eq] at h
  obtain ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨key,_⟩,dest⟩,indep⟩,request⟩,digest⟩,paths⟩,_⟩,unique⟩,ids⟩,inputs⟩ := h
  refine ⟨key,dest,indep,request,digest,by simpa using paths,unique,ids,?_⟩
  intro i hi
  obtain ⟨distinct,fields⟩ := inputs i hi
  exact ⟨distinct, fields _ (by simp),fields _ (by simp),fields _ (by simp)⟩

theorem Accepted.independent {p : Subject} {c : Certificate} (ok : Accepted p c) :
    c.ticket.holder = some p.address.session ∧ c.ticket.holder ≠ some p.reviewer := by
  obtain ⟨valid,actor,_⟩ := valid_subject.mp ok.valid
  have notSelf : p.reviewer ≠ p.address.session := (exact_commission valid).2.2.1
  rw [← ok.ticket,actor]
  exact ⟨rfl, fun eq => notSelf (Option.some.inj eq.symm)⟩

theorem Accepted.authenticated_source {p : Subject} {c : Certificate} (ok : Accepted p c) :
    c.source.current = p ∧
    c.source.journal.map Record.event = protocol p c.message ∧
    c.source.journal.map Record.issuer = [p.ticket.key.authority, p.ticket.key.authority,
      p.address.session, p.checker, p.reviewer, p.publisher, p.executor, p.executor] ∧
    (c.source.journal.map Record.position).Pairwise (· < ·) ∧
    c.ticket.holder ≠ some p.checker ∧ c.ticket.holder ≠ some p.reviewer := by
  obtain ⟨current,events,writers,order,distinct⟩ := of_decide_eq_true ok.source
  obtain ⟨actor,reviewer⟩ := ok.independent
  refine ⟨current,events.trans ok.trace,writers,order,?_,reviewer⟩
  rw [actor]
  exact fun eq => distinct (Option.some.inj eq.symm)

theorem source_rejection {p : Subject} {c : Certificate}
    (changed : c.source.current ≠ p ∨ c.source.journal.map Record.event ≠ c.observations ∨
      c.source.journal.map Record.issuer ≠ issuers p) : accept p c = false := by
  apply Bool.eq_false_iff.mpr
  intro h
  obtain ⟨current,events,writers,_⟩ := of_decide_eq_true (accept_iff.mp h).source
  rcases changed with a|a|a
  · exact a current
  · exact a events
  · exact a writers

theorem Accepted.exact_scope {p : Subject} {c : Certificate} (ok : Accepted p c) :
    p.paths ≠ [] ∧ p.candidate.files.map File.path = p.paths ∧
    (p.candidate.files.map File.path).Nodup ∧
    (∀ path ∈ p.paths, ∃ f ∈ p.candidate.files, f.path = path ∧ f.valid) := by
  obtain ⟨valid,_,_,files,all⟩ := valid_subject.mp ok.valid
  obtain ⟨_,_,_,_,_,ne,unique,_⟩ := exact_commission valid
  refine ⟨ne,all,by rw [all]; exact unique,?_⟩
  intro path hp
  rw [← all,List.mem_map] at hp
  obtain ⟨f,hf,eq⟩ := hp
  exact ⟨f,hf,eq,files f hf⟩

theorem Accepted.intake {p : Subject} {c : Certificate} (ok : Accepted p c) :
    authorize p.issue c.message (c.observations.take 3) ∧
    c.observations.drop 3 = checks p := by
  rw [ok.trace]
  exact ⟨authorize_iff.mpr ⟨(valid_subject.mp ok.valid).1,ok.message,rfl⟩,rfl⟩

theorem consumed_before_execution {p : Commission} {message : String} {xs : List Observation}
    (h : authorize p message xs) :
    xs = [.commissioned p p.text,
      .delivered p p.scope.address p.scope.request (.delivered message),
      .consumed p p.scope.address message p.scope.request (p.scope.inputs.map fun i => (i,.passed))] ∧
    (∀ i ∈ p.scope.inputs, i.id ≠ p.key.workUnit ∧
      (i,Verdict.passed) ∈ p.scope.inputs.map (fun j => (j,.passed))) := by
  obtain ⟨valid,_,eq⟩ := authorize_iff.mp h
  obtain ⟨_,_,_,_,_,_,_,_,inputs⟩ := exact_commission valid
  exact ⟨eq,fun i hi => ⟨(inputs _ hi).1,List.mem_map.mpr ⟨i,hi,rfl⟩⟩⟩

theorem checked_before_publication {p : Subject} {c : Certificate} (h : accept p c) :
    c.observations.drop 3 =
      [.checked p.review p.checker .passed,
       .reviewed p.review p.reviewer p.request (p.inputs.map fun i => (i, .passed)) .passed,
       .published p.review p.publisher p.route p.candidate,
       .installed p.review p.executor p.candidate,
       .used p.review p.ticket p.executor p.consumer .passed] :=
  (accept_iff.mp h).intake.2

theorem no_premature_acceptance {p : Subject} {c : Certificate}
    (partialTrace : c.observations.length < 8) : accept p c = false := by
  apply Bool.eq_false_iff.mpr
  intro ok
  rw [(accept_iff.mp ok).trace] at partialTrace
  exact Nat.lt_irrefl _ partialTrace


theorem admitted_bytes {p q : Commission} {message text : String} {xs : List Observation}
    (h : authorize p message (.commissioned q text :: xs)) :
    p = q ∧ text.toUTF8 = p.bytes := by
  obtain ⟨_,_,eq⟩ := authorize_iff.mp h
  have initial : Observation.commissioned q text = .commissioned p p.text := (List.cons.inj eq).1
  obtain ⟨unit,raw⟩ := Observation.commissioned.inj initial
  exact ⟨unit.symm,congrArg String.toUTF8 raw⟩

/-- Even a replacement certificate with a different holder or terminal
revision cannot reuse observations from a different operation. -/
theorem no_borrowed_trace {p q : Subject} {c d : Certificate}
    (hc : accept p c) (hd : accept q d) (same : c.observations = d.observations) :
    p = q ∧ c.ticket = d.ticket ∧ c.message = d.message := by
  have h := accept_iff.mp hc
  have k := accept_iff.mp hd
  have tr := h.trace.symm.trans (same.trans k.trace)
  have used := congrArg (fun xs => (xs.drop 7).head?) tr
  have sent := congrArg (fun xs => (xs.drop 1).head?) tr
  have ht := (Observation.used.inj (Option.some.inj used)).2.1
  have hm := Delivery.delivered.inj (Observation.delivered.inj (Option.some.inj sent)).2.2.2
  have ticket := h.ticket.symm.trans (ht.trans k.ticket)
  have hr : p.review = q.review := (Observation.used.inj (Option.some.inj used)).1
  have hs : p.toScope = q.toScope := congrArg (fun r => r.commission.scope) hr
  have hc : p.candidate = q.candidate := congrArg Review.candidate hr
  refine ⟨?_,ticket,hm⟩
  cases p; cases q; cases hs; cases ht; cases hc; rfl

open Lean (Json toJson fromJson?)

structure Bundle where
  expected : Subject
  certificate : Certificate
  deriving Lean.FromJson, Lean.ToJson

/-- Reject silent defaults, extra keys and noncanonical encodings. The
expected subject must be independently read from authority. Supplying a JSON
document alone cannot authenticate either side of this comparison. -/
def decode (input : Json) : Except String Bundle := do
  let b : Bundle ← fromJson? input
  unless toJson b == input do throw "noncanonical evidence or unrecognized field"
  return b

def receipt (b : Bundle) (managed : Bool) : Json :=
  Json.mkObj [("accepted", toJson true),("sealed",toJson managed),
    ("subject",toJson b.expected),("message",toJson b.certificate.message),
    ("observations",toJson b.certificate.observations.length)]

def checkJSON (input : Json) : Except String Json := do
  let b ← decode input
  unless accept b.expected b.certificate do throw "evidence does not discharge the expected subject"
  return receipt b false

def checkSessionJSON (s : Session) (input : Json) : Except String Json :=
  match decode input with
  | .error msg => .error msg
  | .ok b =>
    if sealRun s b.expected b.certificate then .ok (receipt b true)
    else .error "managed session and evidence must close the same successful operation"

theorem checked_session {s : Session} {input output : Json}
    (ok : checkSessionJSON s input = .ok output) :
    ∃ b, decode input = .ok b ∧ output = receipt b true ∧ Closed s ∧
      s.ticket = b.expected.ticket ∧ Accepted b.expected b.certificate := by
  cases parsed : decode input with
  | error msg => simp [checkSessionJSON,parsed] at ok
  | ok b =>
    cases checked : sealRun s b.expected b.certificate with
    | false => simp [checkSessionJSON,parsed,checked] at ok
    | true =>
      simp [checkSessionJSON,parsed,checked] at ok
      exact ⟨b,rfl,ok.symm,seal_sound checked⟩

/- The fixture uses a real managed transition and exercises the wire codec.
   No worker, checker, publication adapter or orchestration job is invoked. -/
def exampleSubject : Subject where
  ticket := ⟨⟨"run", "example", "1", "T001", "owner"⟩, some "author", 2, [], ""⟩
  repository := "example"
  planRevision := "plan-1"
  checkout := "registered-worktree"
  artifact := "result"
  acceptance := "∀ x, f x = x"
  consumer := "import"
  correction := "request-hash"
  generation := 1
  address := ⟨"team","project","author"⟩
  checker := "lean"
  reviewer := "independent"
  publisher := "provider"
  executor := "consumer"
  route := .provider
  request := ⟨["request.md"],"request-hash"⟩
  paths := [["Proof.lean"],["spec.md"]]
  inputs := [⟨"source","source-v1","lean"⟩]
  candidate := ⟨"commit", [⟨["Proof.lean"],"proof-hash"⟩,⟨["spec.md"],"spec-hash"⟩]⟩

private def fixture (p : Subject) (events : List Observation) : Certificate :=
  let journal := ((issuers p).zip events).zipIdx.map fun ((issuer,event),position) =>
    Record.mk issuer position event
  ⟨p.ticket,"message",events,⟨p,journal⟩⟩

def exampleBundle : Bundle :=
  ⟨exampleSubject,fixture exampleSubject (protocol exampleSubject "message")⟩

def exampleJSON : Json := toJson exampleBundle

def regressions : Except String Unit := do
  let p := exampleSubject
  let c := exampleBundle.certificate
  let observations := c.observations
  let raw ← Json.parse exampleJSON.compress
  let _ ← checkJSON raw
  let some s := admit p.ticket.key (.gate "verify" "ok" []) (fun _ => "")
    | throw "fixture admission failed"
  let some t := submit s ⟨s.ticket,"author",.claim⟩ | throw "fixture claim failed"
  let some u := submit t ⟨t.ticket,"author",.record (.move (.choose "verify" "ok") (fun _ => ""))⟩
    | throw "fixture advance failed"
  let _ ← checkSessionJSON u raw
  let other := { p.ticket.key with authority := "other" }
  let forged := { p with ticket := { p.ticket with key := other } }
  let forgedBundle := Bundle.mk forged (fixture forged (protocol forged c.message))
  if (checkSessionJSON u (toJson forgedBundle)).isOk then
    throw "self-consistent evidence issued by a different authority was accepted"
  for idx in [2,3,4] do
    let journal := c.source.journal.modify idx (fun r => {r with issuer := "impostor"})
    if accept p {c with source := {c.source with journal}} then throw "wrong event issuer accepted"
  let duplicate := c.source.journal.modify 4 (fun r => {r with position := 3})
  if accept p {c with source := {c.source with journal := duplicate}} then
    throw "duplicate journal position accepted"
  if (checkSessionJSON t raw).isOk then throw "evidence sealed an unfinished operation"
  if (checkSessionJSON {u with revision := 3} raw).isOk then throw "stale revision accepted"
  if (checkSessionJSON {u with cursor := .active ⟨[],fun _ => "failed"⟩} raw).isOk then
    throw "failed operation sealed"
  if (checkJSON (raw.setObjVal! "unexpected" .null)).isOk then throw "unknown field accepted"
  unless authorize p.issue c.message (observations.take 3) do throw "valid intake refused"
  if authorize p.issue c.message (observations.take 2) then throw "unread instructions accepted"
  for i in List.range observations.length do
    if accept p (fixture p (observations.eraseIdx i)) then
      throw s!"missing observation {i} accepted"
  let held : Observation := .reviewed p.review p.reviewer p.request
    (p.inputs.map fun i => (i,.passed)) .pending
  let retracted : Observation := .consumed p.issue p.address c.message p.request
    (p.inputs.map fun i => (i,.retracted))
  let stale : Candidate := {p.candidate with revision := "obsolete"}
  for xs in [observations.set 0 (.commissioned p.issue (p.issue.text ++ " ")),
      observations.set 1 (.delivered p.issue p.address p.request .unknown),
      observations.set 2 retracted, observations.set 4 held,
      observations.set 5 (.published p.review p.publisher .git p.candidate),
      observations.set 6 (.installed p.review p.executor stale),
      observations.set 7 (.used p.review p.ticket "other" p.consumer .passed),
      observations ++ observations] do
    if (checkJSON (toJson (Bundle.mk p (fixture p xs)))).isOk then
      throw "altered receipt accepted"
  for q in [{p with generation := 2}, {p with planRevision := "other"},
            {p with acceptance := "weaker"}, {p with consumer := "other"},
            {p with correction := "other", request := {p.request with digest := "other"}},
            {p with candidate := stale}] do
    if accept q c then throw "evidence crossed subject boundary"
  for q in [{p with reviewer := "author"}, {p with inputs := [⟨"T001","rev","lean"⟩]},
            {p with paths := [["Proof.lean"]]}, {p with paths := []},
            {p with request := ⟨["..","request.md"],p.correction⟩}] do
    if accept q (fixture q (protocol q c.message)) then
      throw "invalid subject accepted by self-consistent observations"

end OpenMath.Evidence
