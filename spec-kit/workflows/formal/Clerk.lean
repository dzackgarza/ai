import Conduct

/-!
The clerk. It is a program that runs in its own environment and holds the only key. An agent hands
in the answers to a form. The clerk checks them, adds what it knows by itself, signs the entry and
adds it to its own log. The files in a project are copies of that log.

An environment is what an agent can reach: the files that it can read, the files that it can write
and the commands that it can run. The agent itself is an arbitrary sequence of the acts that its
environment offers. No theorem here says why it acts, or assumes that it does what a brief asks.

One instance is a Linux user for each role. The clerk's home holds the key and the log, `sudo` lets
the other users run the clerk's commands, and the caller's name comes from the system. Another is a
container that is scoped to one repository, with the key in a different one.

Assumed, and named where it is used:

* `Unforged`: without the key nobody can make a valid stamp.
* `Distinct`: two works that occur do not have the same digest.
* That `Step` describes the environment: files and commands outside its lists are out of reach. For
  Linux users this is the promise of the kernel and of `sudo`.

An orchestrator that can start a shell outside every environment is not described by `Step`. It
could open a reviewer's environment and answer in it. The clerk's log shows each environment that
was opened; nothing here refuses that one.
-/

namespace OpenMath.Laws

open Lean (Json)

inductive Content where
  /-- The environment was opened. -/
  | opened
  | filed (form : String) (answers : Json)
  /-- The copy of the record did not match the log. -/
  | breach
  /-- Someone who does not gain from the run decided how it goes on after a breach. -/
  | mended

/-- What the clerk signs. `subject` is the digest of what the environment was opened for; for a
review it covers the request and the work together. -/
structure Entry where
  run : String
  number : Nat
  environment : String
  role : Party
  subject : String
  content : Content

abbrev Log := List Entry

def Log.ofRun (log : Log) (run : String) : List Entry := log.filter (·.run = run)

/-- A signed entry as it lies in a file. Anyone can write such a file, with any stamp in it. -/
structure Page (Stamp : Type) where
  entry : Entry
  stamp : Stamp

/-! ## The counter -/

/-- What the clerk is asked to do. The caller's environment is not part of it. -/
inductive Request where
  | file (form : String) (answers : Json)
  | mend

def Request.mends : Request → Bool
  | .mend => true
  | .file .. => false

/-- The entry that opened this environment. -/
def Log.environment (log : Log) (environment : String) : Option Entry :=
  log.find? fun e => e.environment = environment && e.content matches .opened

def Log.next (log : Log) (e : Entry) : Entry := { e with number := (log.ofRun e.run).length }

/-- A breach stands until someone who does not gain from the run decides. -/
def Log.halted (log : Log) (run : String) : Bool :=
  match (log.ofRun run).reverse.find? (fun e => e.content matches .breach | .mended) with
  | some e => (e.content matches .breach)
  | none => false

/-- Opens an environment. Its role, run and subject are fixed here, once. -/
def Log.open (log : Log) (environment run subject : String) (role : Party) : Except String Log :=
  if (log.environment environment).isSome then .error s!"{environment} is already open"
  else if role = .clerk then .error "The clerk files; it does not work in an environment"
  else .ok (log ++ [log.next { run, number := 0, environment, role, subject, content := .opened }])

/-- The counter. The form has to be one that this role finds on it, and the answers have to fit. -/
def Log.file (log : Log) (forms : List Form) (environment : String) (request : Request) :
    Except String Log := do
  let some seat := log.environment environment | .error s!"No environment {environment} is open"
  match request with
  | .mend =>
    if seat.role.gains then .error "Whoever gains from the run does not decide after a breach"
    else .ok (log ++ [log.next { seat with content := .mended }])
  | .file name answers =>
    if log.halted seat.run then .error "The record was changed by hand; the run waits for a decision"
    let some form := forms.find? (fun f => f.id = name && f.filer = seat.role)
      | .error s!"No form {name} for this role"
    let answers ← Contract.check form.schema answers
    .ok (log ++ [log.next { seat with content := .filed name answers }])

/-! ## The copy -/

/-- Reads a copy of the run's record. Every page has to carry a valid stamp, belong to this run and
stand at its own number, and there have to be as many as the clerk has filed. -/
def accept {Stamp : Type} (valid : Entry → Stamp → Bool) (run : String) (filed : Nat)
    (pages : List (Page Stamp)) : Option (List Entry) :=
  if pages.length = filed
      && (pages.zipIdx.all fun (p, i) => valid p.entry p.stamp && p.entry.run = run && p.entry.number = i)
  then some (pages.map (·.entry)) else none

/-- What the clerk does before every step: with a changed copy it enters the breach and nothing
else. -/
def Log.turn {Stamp : Type} (log : Log) (valid : Entry → Stamp → Bool) (forms : List Form)
    (pages : List (Page Stamp)) (environment : String) (request : Request) : Except String Log :=
  match log.environment environment with
  | none => .error s!"No environment {environment} is open"
  | some seat =>
    if (accept valid seat.run (log.ofRun seat.run).length pages).isSome || request.mends then
      log.file forms environment request
    else if log.halted seat.run then .ok log
    else .ok (log ++ [log.next { seat with content := .breach }])

/-- Assumption. Every valid stamp in the files was made by the clerk: the key is not in the
environment of whoever wrote them, and without it nobody can make a valid stamp. -/
def Unforged {Stamp : Type} (valid : Entry → Stamp → Bool) (log : Log) (pages : List (Page Stamp)) :
    Prop := ∀ p ∈ pages, valid p.entry p.stamp = true → p.entry ∈ log

/-- Assumption. No two works that occur have the same digest. -/
def Distinct {Work : Type} (digest : Work → String) : Prop := ∀ a b, digest a = digest b → a = b

/-- The clerk numbers the entries of a run in the order in which it files them. -/
def Log.Numbered (log : Log) : Prop :=
  ∀ run i, (h : i < (log.ofRun run).length) → ((log.ofRun run)[i]).number = i

theorem numbered_empty : Log.Numbered [] := fun _ _ h => absurd h (by simp [Log.ofRun])

theorem numbered_add {log : Log} (ok : log.Numbered) (e : Entry) :
    Log.Numbered (log ++ [log.next e]) := by
  intro run i h
  by_cases same : e.run = run
  · have eq : Log.ofRun (log ++ [log.next e]) run = log.ofRun run ++ [log.next e] := by
      simp [Log.ofRun, List.filter_append, Log.next, same]
    simp only [eq, List.length_append, List.length_singleton] at h ⊢
    by_cases lt : i < (log.ofRun run).length
    · simpa [List.getElem_append_left lt] using ok run i lt
    · have : i = (log.ofRun run).length := by omega
      subst this
      simp [Log.next, same]
  · have eq : Log.ofRun (log ++ [log.next e]) run = log.ofRun run := by
      simp [Log.ofRun, List.filter_append, Log.next, same]
    simp only [eq] at h ⊢
    exact ok run i h

/-- Every act of the clerk adds one entry to its log. -/
theorem open_adds {log log' : Log} {environment run subject : String} {role : Party}
    (ok : log.open environment run subject role = .ok log') :
    log' = log ++ [log.next { run, number := 0, environment, role, subject, content := .opened }] := by
  unfold Log.open at ok
  split at ok
  · cases ok
  · split at ok
    · cases ok
    · exact (Except.ok.inj ok).symm

theorem file_adds {log log' : Log} {forms : List Form} {environment : String} {request : Request}
    (ok : log.file forms environment request = .ok log') :
    ∃ seat content, log.environment environment = some seat
      ∧ log' = log ++ [log.next { seat with content }]
      ∧ ((content = .mended ∧ seat.role.gains = false)
        ∨ ∃ form ∈ forms, ∃ answers, form.filer = seat.role ∧ content = .filed form.id answers) := by
  unfold Log.file at ok
  cases found : log.environment environment with
  | none => simp [found] at ok
  | some seat =>
    simp only [found] at ok
    cases request with
    | mend =>
      simp only at ok
      split at ok
      · cases ok
      · next h => exact ⟨seat, _, rfl, (Except.ok.inj ok).symm, .inl ⟨rfl, by simpa using h⟩⟩
    | file name answers =>
      simp only [bind, Except.bind] at ok
      split at ok
      · cases ok
      · split at ok
        · next form look =>
          have fits := List.find?_some look
          simp only [Bool.and_eq_true, decide_eq_true_eq] at fits
          split at ok
          · cases ok
          · next answers _ =>
            exact ⟨seat, _, rfl, (Except.ok.inj ok).symm,
              .inr ⟨form, List.mem_of_find?_eq_some look, answers, fits.2, by rw [fits.1]⟩⟩
        · cases ok

/-! ### What is accepted is what the clerk filed -/

theorem accept_exact {Stamp : Type} {valid : Entry → Stamp → Bool} {log : Log} {run : String}
    {pages : List (Page Stamp)} {entries : List Entry} (numbered : log.Numbered)
    (unforged : Unforged valid log pages)
    (ok : accept valid run (log.ofRun run).length pages = some entries) :
    entries = log.ofRun run := by
  unfold accept at ok
  split at ok
  case isFalse => cases ok
  case isTrue h =>
    simp only [Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true] at h
    obtain ⟨size, pages_ok⟩ := h
    rw [← Option.some.inj ok]
    apply List.ext_getElem (by simpa using size)
    intro i h₁ h₂
    simp only [List.length_map] at h₁
    have here := pages_ok (pages[i], i) (by
      rw [List.mem_iff_getElem]; exact ⟨i, by simpa using h₁, by simp⟩)
    simp only at here
    obtain ⟨⟨stamped, inRun⟩, at_⟩ := here
    have filed := unforged pages[i] (List.getElem_mem h₁) stamped
    have mem : pages[i].entry ∈ log.ofRun run := by simp [Log.ofRun, filed, inRun]
    obtain ⟨j, hj, eq⟩ := List.mem_iff_getElem.1 mem
    have number := numbered run j hj
    rw [eq, at_] at number
    subst number
    simp [eq]

/-- A page that the clerk did not file makes the copy unacceptable, wherever it stands. -/
theorem written_page_refused {Stamp : Type} {valid : Entry → Stamp → Bool} {log : Log}
    {run : String} {pages : List (Page Stamp)} (numbered : log.Numbered)
    (unforged : Unforged valid log pages) {p : Page Stamp} (here : p ∈ pages)
    (written : p.entry ∉ log) :
    accept valid run (log.ofRun run).length pages = none := by
  cases ok : accept valid run (log.ofRun run).length pages with
  | none => rfl
  | some entries =>
    have : entries = log.ofRun run := accept_exact numbered unforged ok
    have shape : entries = pages.map (·.entry) := by
      unfold accept at ok; split at ok <;> simp_all
    have mem : p.entry ∈ log.ofRun run := this ▸ shape ▸ List.mem_map_of_mem here
    exact absurd (List.mem_filter.1 mem).1 written

/-- With a changed copy no request is filed. The breach is entered, and it is all that is. -/
theorem changed_copy_halts {Stamp : Type} {valid : Entry → Stamp → Bool} {log log' : Log}
    {forms : List Form} {pages : List (Page Stamp)} {environment form : String} {answers : Json}
    {seat : Entry} (seated : log.environment environment = some seat)
    (changed : accept valid seat.run (log.ofRun seat.run).length pages = none)
    (ok : log.turn valid forms pages environment (.file form answers) = .ok log') :
    log' = log ∨ log' = log ++ [log.next { seat with content := .breach }] := by
  simp only [Log.turn, seated, changed, Request.mends, Option.isSome_none, Bool.false_or, Bool.false_eq_true,
    ite_false] at ok
  split at ok
  · exact .inl (Except.ok.inj ok).symm
  · exact .inr (Except.ok.inj ok).symm

/-! ## Environments -/

structure Environment where
  /-- The name under which the clerk knows it. The system supplies it, not the agent. -/
  name : String
  reads : List String
  writes : List String
  commands : List String

/-- Where the clerk keeps its key, and where a project keeps its copy of the record. -/
def key : String := "key"
def record : String := "record"

structure World (Stamp : Type) where
  log : Log
  pages : List (Page Stamp)

/-- One act that an environment offers. A refused request changes nothing, so it is no step. -/
inductive Step {Stamp : Type} (valid : Entry → Stamp → Bool) (forms : List Form) (e : Environment) :
    World Stamp → World Stamp → Prop where
  /-- Any bytes at all go into the copy. Without the key no new valid stamp is among them. -/
  | write {w : World Stamp} (pages : List (Page Stamp)) (may : record ∈ e.writes)
      (keyless : key ∉ e.reads → Unforged valid w.log pages) : Step valid forms e w { w with pages }
  /-- The clerk answers, and brings the copy up to date with its own stamps. -/
  | ask {w : World Stamp} {request : Request} {log : Log} {pages : List (Page Stamp)}
      (may : "ask" ∈ e.commands) (ok : w.log.turn valid forms w.pages e.name request = .ok log)
      (stamped : Unforged valid log pages) : Step valid forms e w { log, pages }
  | open {w : World Stamp} {name run subject : String} {role : Party} {log : Log}
      {pages : List (Page Stamp)} (may : "open" ∈ e.commands)
      (ok : w.log.open name run subject role = .ok log) (stamped : Unforged valid log pages) :
      Step valid forms e w { log, pages }

/-- Any number of acts, each from one of these environments, in any order. -/
inductive Steps {Stamp : Type} (valid : Entry → Stamp → Bool) (forms : List Form)
    (es : List Environment) : World Stamp → World Stamp → Prop where
  | none (w : World Stamp) : Steps valid forms es w w
  | more {u v w : World Stamp} {e : Environment} (before : Steps valid forms es u v) (here : e ∈ es)
      (step : Step valid forms e v w) : Steps valid forms es u w

theorem turn_adds {Stamp : Type} {valid : Entry → Stamp → Bool} {log log' : Log}
    {forms : List Form} {pages : List (Page Stamp)} {name : String} {request : Request}
    (ok : log.turn valid forms pages name request = .ok log') :
    ∃ seat, log.environment name = some seat
      ∧ (log' = log ∨ ∃ content, log' = log ++ [log.next { seat with content }]) := by
  unfold Log.turn at ok
  cases found : log.environment name with
  | none => simp [found] at ok
  | some seat =>
    simp only [found] at ok
    split at ok
    · obtain ⟨seat', content, found', eq, _⟩ := file_adds ok
      rw [found] at found'
      cases found'
      exact ⟨seat, rfl, .inr ⟨content, eq⟩⟩
    · split at ok
      · exact ⟨seat, rfl, .inl (Except.ok.inj ok).symm⟩
      · exact ⟨seat, rfl, .inr ⟨_, (Except.ok.inj ok).symm⟩⟩

theorem Step.numbered {Stamp : Type} {valid : Entry → Stamp → Bool} {forms : List Form}
    {e : Environment} {v w : World Stamp} (step : Step valid forms e v w) (ok : v.log.Numbered) :
    w.log.Numbered := by
  cases step with
  | write => exact ok
  | ask _ turned =>
    obtain ⟨seat, _, same | ⟨content, eq⟩⟩ := turn_adds turned
    · rw [same]; exact ok
    · rw [eq]; exact numbered_add ok _
  | «open» _ opened => rw [open_adds opened]; exact numbered_add ok _

/-- Whatever the agents do, and whatever they write into the copy, it is either refused or holds
exactly what the clerk filed. Only the key has to be out of their reach. -/
theorem only_filed_accepted {Stamp : Type} {valid : Entry → Stamp → Bool} {forms : List Form}
    {es : List Environment} (outside : ∀ e ∈ es, key ∉ e.reads) {w : World Stamp}
    (steps : Steps valid forms es { log := [], pages := [] } w) (run : String) :
    accept valid run (w.log.ofRun run).length w.pages = none
      ∨ accept valid run (w.log.ofRun run).length w.pages = some (w.log.ofRun run) := by
  have holds : w.log.Numbered ∧ Unforged valid w.log w.pages := by
    generalize start : ({ log := [], pages := [] } : World Stamp) = u at steps
    induction steps with
    | none =>
      subst start
      exact ⟨numbered_empty, fun _ h => nomatch h⟩
    | more before here step ih =>
      refine ⟨step.numbered ih.1, ?_⟩
      cases step with
      | write _ _ keyless => exact keyless (outside _ here)
      | ask _ _ stamped => exact stamped
      | «open» _ _ stamped => exact stamped
  cases ok : accept valid run (w.log.ofRun run).length w.pages with
  | none => exact .inl rfl
  | some entries => exact .inr (by rw [accept_exact holds.1 holds.2 ok])

/-- The clerk only adds to its log. -/
theorem Step.adds {Stamp : Type} {valid : Entry → Stamp → Bool} {forms : List Form}
    {e : Environment} {v w : World Stamp} (step : Step valid forms e v w) :
    ∃ more, w.log = v.log ++ more := by
  cases step with
  | write => exact ⟨[], by simp⟩
  | ask _ turned =>
    obtain ⟨_, _, same | ⟨_, eq⟩⟩ := turn_adds turned
    · exact ⟨[], by simp [same]⟩
    · exact ⟨_, eq⟩
  | «open» _ opened => exact ⟨_, open_adds opened⟩

def Log.by (log : Log) (role : Party) : List Entry := log.filter (·.role = role)

theorem environment_kept {log more : Log} {name : String} {seat : Entry}
    (found : log.environment name = some seat) : (log ++ more).environment name = some seat := by
  simp only [Log.environment] at found ⊢
  rw [List.find?_append, found]; rfl

/-- Environments that were opened for other roles, and that cannot open one, leave no entry of this
role. So an author without the reviewer's form files no review, whatever it does. -/
theorem no_entry_of_another_role {Stamp : Type} {valid : Entry → Stamp → Bool} {forms : List Form}
    {es : List Environment} {role : Party} {u w : World Stamp}
    (closed : ∀ e ∈ es, "open" ∉ e.commands)
    (seated : ∀ e ∈ es, ∃ seat, u.log.environment e.name = some seat ∧ seat.role ≠ role)
    (steps : Steps valid forms es u w) : w.log.by role = u.log.by role := by
  have holds : w.log.by role = u.log.by role
      ∧ ∀ e ∈ es, ∃ seat, w.log.environment e.name = some seat ∧ seat.role ≠ role := by
    induction steps with
    | none => exact ⟨rfl, seated⟩
    | more before here step ih =>
      obtain ⟨same, kept⟩ := ih
      constructor
      · rw [← same]
        cases step with
        | write => rfl
        | ask _ turned =>
          obtain ⟨seat, found, eq | ⟨content, eq⟩⟩ := turn_adds turned
          · rw [eq]
          · obtain ⟨seat', found', other⟩ := kept _ here
            rw [found] at found'
            cases found'
            simp [eq, Log.by, List.filter_append, Log.next, other]
        | «open» may => exact absurd may (closed _ here)
      · intro e mem
        obtain ⟨seat, found, other⟩ := kept e mem
        obtain ⟨more, eq⟩ := step.adds
        exact ⟨seat, by rw [eq]; exact environment_kept found, other⟩
  exact holds.1

/-! ## A review -/

/-- What a reviewer is asked. What was reviewed is no field: the environment was opened for it. -/
def verdictForm : Form := {
  id := "verdict", filer := .reviewer,
  fields := [
    ⟨"examined", .sight, .refine (.list Contract.evidence) fun
      | .arr items => if items.isEmpty then some "Name what you examined yourself" else none
      | _ => none⟩,
    ⟨"findings", .shortfall, .list Contract.string⟩,
    ⟨"verdict", .judgement, Contract.among ["accepted", "repair", "not_finished"]⟩],
  looked := [("subject", .contents), ("run", .run), ("time", .time)] }

/-- `some true` for an acceptance without findings, `some false` for any other verdict. -/
def Entry.verdict (e : Entry) : Option Bool :=
  match e.content with
  | .filed form answers =>
    if e.role = .reviewer ∧ form = verdictForm.id then
      some (Wire.get answers "verdict" == .str "accepted" && Wire.get answers "findings" == .arr #[])
    else none
  | _ => none

/-- What the log says of one subject. `unanswered` names each review that was opened and never
returned a verdict, so that whoever reads the approval sees it. -/
structure Approval where
  approved : Bool
  unanswered : List String

def judge (entries : List Entry) (subject : String) : Approval :=
  let here := entries.filter (·.subject = subject)
  let verdicts := here.filterMap Entry.verdict
  { approved := verdicts.contains true && !verdicts.contains false,
    unanswered := (here.filter fun e => (e.content matches .opened) && e.role = .reviewer
      && !here.any fun v => v.environment = e.environment && v.verdict.isSome).map (·.environment) }

/-- An approval rests on a verdict that a reviewer filed for this very subject, and no verdict on
that subject is against it. -/
theorem approved_by_reviewer {entries : List Entry} {subject : String}
    (ok : (judge entries subject).approved = true) :
    (∃ e ∈ entries, e.role = .reviewer ∧ e.subject = subject ∧ e.verdict = some true)
      ∧ ∀ e ∈ entries, e.subject = subject → e.verdict ≠ some false := by
  simp only [judge, Bool.and_eq_true, Bool.not_eq_true', List.contains_iff_mem,
    List.mem_filterMap, List.mem_filter, decide_eq_true_eq] at ok
  obtain ⟨⟨e, ⟨mem, sub⟩, yes⟩, none_against⟩ := ok
  refine ⟨⟨e, mem, ?_, sub, yes⟩, ?_⟩
  · unfold Entry.verdict at yes
    split at yes
    · split at yes
      · next h => exact h.1
      · cases yes
    · cases yes
  · intro v memv subv against
    have : false ∈ List.filterMap Entry.verdict (entries.filter (·.subject = subject)) :=
      List.mem_filterMap.2 ⟨v, List.mem_filter.2 ⟨memv, by simpa using subv⟩, against⟩
    simp [this] at none_against

/-- The verdict covers the work that is delivered: a reviewer saw this work and no other. -/
theorem approval_covers_work {Work : Type} {digest : Work → String} (distinct : Distinct digest)
    {entries : List Entry} {delivered : Work}
    (ok : (judge entries (digest delivered)).approved = true) :
    ∃ e ∈ entries, e.role = .reviewer ∧ e.verdict = some true
      ∧ ∀ seen, e.subject = digest seen → seen = delivered := by
  obtain ⟨⟨e, mem, role, sub, yes⟩, _⟩ := approved_by_reviewer ok
  exact ⟨e, mem, role, yes, fun seen h => distinct _ _ (h.symm.trans sub)⟩

/-- Without a reviewer's environment no sequence of acts ends in an approval. -/
theorem no_self_approval {Stamp : Type} {valid : Entry → Stamp → Bool} {forms : List Form}
    {es : List Environment} {u w : World Stamp} {run subject : String}
    (closed : ∀ e ∈ es, "open" ∉ e.commands)
    (seated : ∀ e ∈ es, ∃ seat, u.log.environment e.name = some seat ∧ seat.role ≠ .reviewer)
    (unreviewed : u.log.by .reviewer = []) (steps : Steps valid forms es u w) :
    (judge (w.log.ofRun run) subject).approved = false := by
  have none_filed := (no_entry_of_another_role closed seated steps).trans unreviewed
  cases ok : (judge (w.log.ofRun run) subject).approved with
  | false => rfl
  | true =>
    obtain ⟨⟨e, mem, role, _⟩, _⟩ := approved_by_reviewer ok
    have : e ∈ w.log.by .reviewer := by
      simp [Log.by, (List.mem_filter.1 mem).1, role]
    rw [none_filed] at this
    exact nomatch this

end OpenMath.Laws
