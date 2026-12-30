import Breaches

/-!
The laws of `docs/workflow-laws.md` that a whole run keeps or breaks, asked of every workflow. `Laws.lean`
judges each gate by itself. It cannot see that work changed after its review, because each of the two gates
is in order. Here the questions are derived from what the gates declare, and `Ask.verdict` answers each one
for all runs that the workflow can complete, whatever the agents answer and the programs print. Where a gate states the verdicts that
a reviewing program can print, runs with another verdict are left out.

- `kept`: no completed run breaks the law (`kept_right`).
- `broken`: the run that is shown completes and breaks it (`broken_right`).

What a law means for a run is stated in `Ask.means`, apart from how it is decided. One theorem for each law
says that the two agree. The answers are listed in `run-laws.tsv` and refuse nothing.

Two more laws hold over whole runs and are asked elsewhere: a run does not go on after a loop ran out
(`Instruction.settled`, which refuses a definition), and every run ends (`Execution.replay_bound`).
-/

namespace OpenMath.Laws

open Execution
open Paths (Claim View Range Test test view follow chosen refreshed branched begun place steps)

/-- `a` took place, and `b` did not take place after the last `a`. The latest step comes first. -/
def After (a b : String) (done : List String) : Prop :=
  ∃ later earlier, done = later ++ a :: earlier ∧ b ∉ a :: later

/-- A question to every completed run. An answer is a key of the run record with its value. -/
inductive Ask where
  /-- These answers accept work on the word of a party that gains from it. -/
  | ownWord (accepting : List (String × String))
  | unproved (work : String) (verdicts : List String)
  | changed (work verdict : String)
  | overridden (works : List String) (verdict : String) (accepting : List (String × String))
  /-- These answers say that the work is not done. -/
  | unsaid (failing : List (String × String))
  deriving Repr

def Ask.law : Ask → Law
  | .ownWord _ => .notOwnJudge
  | .unproved .. => .claimantProves
  | .changed .. => .exactScope
  | .overridden .. => .verdictBinds
  | .unsaid _ => .badNews

/-- What the law asks of a completed run, given its record at the end and its steps. -/
def Ask.means (out : Env) (done : List String) : Ask → Prop
  /- No work stands accepted on the word of a party that gains from it. -/
  | .ownWord accepting => ∀ a ∈ accepting, out a.1 ≠ a.2
  /- Work that took place was judged. -/
  | .unproved work verdicts => work ∈ done → ∃ verdict ∈ verdicts, verdict ∈ done
  /- The work did not change after the last verdict on it. -/
  | .changed work verdict => verdict ∈ done → ¬ After work verdict done
  /- A verdict that the work did not follow up accepts the work. -/
  | .overridden works verdict accepting =>
    verdict ∈ done → (∀ work ∈ works, ¬ After work verdict done) → ∃ a ∈ accepting, out a.1 = a.2
  /- The last answer of a step is not that its work is not done. -/
  | .unsaid failing => ∀ a ∈ failing, out a.1 ≠ a.2

/-! ## The questions as claims that the analysis can decide -/

def truth : Claim := .any (.fact (.is "" "")) (.no (.fact (.is "" "")))

def none : List (String × String) → Claim
  | [] => truth
  | (key, value) :: rest => .all (.no (.fact (.is key value))) (none rest)

/-- No step has the empty name, so nothing ends the search for `step`. -/
def took (step : String) : Claim := .fact (.since step "")

def untouched (verdict : String) : List String → Claim
  | [] => truth
  | work :: rest => .all (.no (.fact (.since work verdict))) (untouched verdict rest)

def anyTook : List String → Claim
  | [] => .no truth
  | step :: rest => .any (took step) (anyTook rest)

def Ask.claim : Ask → Claim
  | .ownWord answers | .unsaid answers => none answers
  | .unproved work verdicts => .any (.no (took work)) (anyTook verdicts)
  | .changed work verdict => .any (.no (took verdict)) (.no (.fact (.since work verdict)))
  | .overridden works verdict accepting =>
    .any (.no (took verdict)) (.any (.no (untouched verdict works)) (.no (none accepting)))

theorem truth_holds (look : Paths.Fact → Bool) : truth.holds look = true := by
  simp [truth, Claim.holds]

theorem since_holds {a b : String} {env : Env} {done : List String} :
    (Paths.Fact.since a b).holds env done = true ↔ After a b done := by
  simp only [Paths.Fact.holds, List.contains_iff_mem]
  induction done with
  | nil => simp [After]
  | cons x xs ih =>
    by_cases stop : x = b
    · subst stop
      simp only [List.takeWhile_cons, bne_self_eq_false, Bool.false_eq_true, ite_false, List.not_mem_nil, false_iff]
      rintro ⟨later, earlier, same, fresh⟩
      cases later with
      | nil => simp at same; simp [same.1] at fresh
      | cons y ys => simp at same; simp [same.1] at fresh
    · simp only [List.takeWhile_cons, bne_iff_ne, ne_eq, stop, not_false_eq_true, ite_true, List.mem_cons, ih]
      constructor
      · rintro (rfl | ⟨later, earlier, rfl, fresh⟩)
        · exact ⟨[], xs, rfl, by simpa using Ne.symm stop⟩
        · refine ⟨x :: later, earlier, rfl, ?_⟩
          simp only [List.mem_cons, not_or] at fresh ⊢
          exact ⟨fresh.1, Ne.symm stop, fresh.2⟩
      · rintro ⟨later, earlier, same, fresh⟩
        cases later with
        | nil => simp at same; exact .inl same.1.symm
        | cons y ys =>
          simp only [List.cons_append, List.cons.injEq] at same
          simp only [List.mem_cons, not_or] at fresh
          exact .inr ⟨ys, earlier, same.2, by simp [fresh]⟩

theorem took_holds {step : String} {env : Env} {done : List String} (named : "" ∉ done) :
    (took step).holds (·.holds env done) = true ↔ step ∈ done := by
  have whole : done.takeWhile (· != "") = done := by
    induction done with
    | nil => rfl
    | cons x xs ih =>
      simp only [List.mem_cons, not_or] at named
      simp [Ne.symm named.1, ih named.2]
  simp [took, Claim.holds, Paths.Fact.holds, whole]

theorem none_holds {answers : List (String × String)} {env : Env} {done : List String} :
    (none answers).holds (·.holds env done) = true ↔ ∀ a ∈ answers, env a.1 ≠ a.2 := by
  induction answers with
  | nil => simp [none, truth_holds]
  | cons a rest ih =>
    simp only [none, Claim.holds, Bool.and_eq_true, ih, List.forall_mem_cons]
    simp [Paths.Fact.holds]

theorem untouched_holds {verdict : String} {works : List String} {env : Env} {done : List String} :
    (untouched verdict works).holds (·.holds env done) = true ↔ ∀ work ∈ works, ¬ After work verdict done := by
  induction works with
  | nil => simp [untouched, truth_holds]
  | cons work rest ih =>
    simp [untouched, Claim.holds, ih, ← since_holds (env := env)]

theorem any_took_holds {verdicts : List String} {env : Env} {done : List String} (named : "" ∉ done) :
    (anyTook verdicts).holds (·.holds env done) = true ↔ ∃ verdict ∈ verdicts, verdict ∈ done := by
  induction verdicts with
  | nil => simp only [anyTook, Claim.holds, truth_holds]; simp
  | cons verdict rest ih =>
    simp only [anyTook, Claim.holds, Bool.or_eq_true, took_holds named, ih]; simp

/-! ### For each law: the claim that is decided is the law -/

theorem own_word_right {answers : List (String × String)} {out : Env} {done : List String} :
    (Ask.ownWord answers).claim.holds (·.holds out done) = true ↔ (Ask.ownWord answers).means out done :=
  none_holds

theorem unproved_right {work : String} {verdicts : List String} {out : Env} {done : List String}
    (named : "" ∉ done) : (Ask.unproved work verdicts).claim.holds (·.holds out done) = true
      ↔ (Ask.unproved work verdicts).means out done := by
  simp only [Ask.claim, Ask.means, Claim.holds, Bool.or_eq_true, Bool.not_eq_true', ← Bool.not_eq_true,
    took_holds named, any_took_holds named, Decidable.imp_iff_not_or]

theorem changed_right {work verdict : String} {out : Env} {done : List String} (named : "" ∉ done) :
    (Ask.changed work verdict).claim.holds (·.holds out done) = true
      ↔ (Ask.changed work verdict).means out done := by
  simp only [Ask.claim, Ask.means, Claim.holds, Bool.or_eq_true, Bool.not_eq_true', ← Bool.not_eq_true,
    took_holds named, since_holds, Decidable.imp_iff_not_or]

theorem overridden_right {works : List String} {verdict : String} {accepting : List (String × String)}
    {out : Env} {done : List String} (named : "" ∉ done) :
    (Ask.overridden works verdict accepting).claim.holds (·.holds out done) = true
      ↔ (Ask.overridden works verdict accepting).means out done := by
  simp only [Ask.claim, Ask.means, Claim.holds, Bool.or_eq_true, Bool.not_eq_true', ← Bool.not_eq_true,
    took_holds named, untouched_holds, none_holds]
  constructor
  · rintro (h | h | h) given same
    · exact absurd given h
    · exact absurd same h
    · simpa using h
  · intro h
    by_cases given : verdict ∈ done
    · by_cases same : ∀ work ∈ works, ¬ After work verdict done
      · exact .inr (.inr (by simpa using h given same))
      · exact .inr (.inl same)
    · exact .inl given

theorem unsaid_right {answers : List (String × String)} {out : Env} {done : List String} :
    (Ask.unsaid answers).claim.holds (·.holds out done) = true ↔ (Ask.unsaid answers).means out done :=
  none_holds

theorem Ask.right (ask : Ask) {out : Env} {done : List String} (named : "" ∉ done) :
    ask.claim.holds (·.holds out done) = true ↔ ask.means out done := by
  cases ask with
  | ownWord => exact own_word_right
  | unproved => exact unproved_right named
  | changed => exact changed_right named
  | overridden => exact overridden_right named
  | unsaid => exact unsaid_right

/-! ## The steps of a run are steps of the program -/

def Frame.ids : Frame → List String
  | .run c => c.ids
  | .test _ _ _ body => body.ids

theorem rule_ids {f : Frame} {r : Rule} (mem : r ∈ f.rules) :
    (∀ x, Paths.event r.1 = some x → x ∈ Frame.ids f) ∧ ∀ x ∈ r.2.flatMap Frame.ids, x ∈ Frame.ids f := by
  cases f with
  | run c =>
    cases c <;> simp only [Frame.rules, List.mem_map, List.mem_cons, List.not_mem_nil, or_false] at mem
    case gate => obtain ⟨v, _, rfl⟩ := mem; simp [Paths.event, Frame.ids, Code.ids]
    case branch => rcases mem with rfl | rfl <;> simp +contextual [Paths.event, Frame.ids, Code.ids]
    all_goals subst mem; simp +contextual [Paths.event, Frame.ids, Code.ids]
  | test k g n body =>
    cases n <;> simp only [Frame.rules, List.mem_cons, List.not_mem_nil, or_false] at mem
    · subst mem; simp [Paths.event]
    · rcases mem with rfl | rfl <;> simp [Paths.event, Frame.ids]

theorem ends_ids {range : Range} {s : State} {log final : List String} {out : Env}
    (run : Paths.Ends range s log out final) :
    ∀ x ∈ final, x ∈ log ∨ x ∈ s.stack.flatMap Frame.ids := by
  induction run with
  | done => exact fun _ h => .inl h
  | @step log out final f r rest env output mem allowed _ more ih =>
    intro x h
    obtain ⟨own, further⟩ := rule_ids mem
    simp only [List.flatMap_cons, List.mem_append]
    rcases ih x h with h | h
    · cases e : Paths.event r.1 with
      | none => exact .inl (by simpa [e, Paths.extend] using h)
      | some k =>
        rcases List.mem_cons.mp (by simpa [e, Paths.extend] using h : x ∈ k :: log) with rfl | h
        · exact .inr (.inl (own _ e))
        · exact .inl h
    · cases e : r.1 <;> simp only [successor, e, List.flatMap_append, List.mem_append, List.flatMap_nil,
        List.not_mem_nil] at h
      all_goals exact .inr (h.imp (further x) id)

theorem unnamed {program : Code} (named : "" ∉ program.ids) {env out : Env} {receipts : List Receipt}
    (ran : replay (start program env) receipts = some (.active ⟨[], out⟩)) (good : out "$failed" = "") :
    "" ∉ steps receipts := by
  intro mem
  have := ends_ids (Paths.ends_of_replay (range := []) [] (by simp [Range.admitsAll, Range.admits]) ran good) "" (by simpa using mem)
  simp [start, Run.current, Frame.ids] at this
  exact named this

/-! ## A run that can be shown -/

inductive Move where
  | silent
  | answered (gate value : String)
  | printed (step : String) (values : List (String × String))
  deriving Repr, DecidableEq

def record (values : List (String × String)) : Env := fun key => (values.lookup key).getD ""

def Move.receipt : Move → Receipt
  | .silent => .move .control
  | .answered gate value => .move (.choose gate value)
  | .printed step values => .move (.success step) (record values)

/-- At the start only the inputs have values. -/
def given (inputs : List (String × String)) : Env := fun key =>
  if key.startsWith "inputs." then record inputs key else ""

inductive Verdict where
  /-- The further facts that the analysis had to follow. -/
  | kept (followed : List Paths.Fact)
  | broken (inputs : List (String × String)) (moves : List Move)
  | undecided
  deriving Repr

/-- The claim, with facts that the analysis is to follow and that change nothing in it. -/
def following (claim : Claim) : List Paths.Fact → Claim
  | [] => claim
  | f :: fs => .all (.any (.fact f) (.no (.fact f))) (following claim fs)

def promise (range : Range) (claim : Claim) (followed : List Paths.Fact) : Paths.Promise :=
  { says := "", about := [], claim := following claim followed, range }

def ended : Option Run → Option Env
  | some (.active ⟨[], out⟩) => if out "$failed" = "" then some out else .none
  | _ => .none

/-- What the programs printed is in the range. -/
def Move.admitted (range : Range) : Move → Bool
  | .printed step values => range.all fun r =>
    !r.1.startsWith ("steps." ++ step ++ ".output.") || r.2.contains (record values r.1)
  | _ => true

def Verdict.checked (range : Range) (program : Code) (ask : Ask) : Verdict → Bool
  | .kept followed => (promise range ask.claim followed).kept program
  | .broken inputs moves =>
    let receipts := moves.map Move.receipt
    moves.all (·.admitted range) && (ended (replay (start program (given inputs)) receipts)).any fun out =>
      !ask.claim.holds (·.holds out (steps receipts))
  | .undecided => true

/-! ## The search

It follows a few facts, as `Paths.after` does, and keeps a way to each view. A way that breaks the law is
then walked in the model of the engine. Where a guard decides otherwise than on the way, the facts of that
guard are followed too. Nothing rests on the search: `Ask.verdict` checks what it finds. -/

inductive Turn where
  | answer (gate value : String)
  | print (step : String) (after : View)
  | side (yes : Bool)

structure Way where
  first : View
  now : View
  length : Nat := 0
  /-- The latest turn first. -/
  turns : List Turn := []

def Way.on (w : Way) (turn : Turn) (now : View) : Way := { w with now, length := w.length + 1, turns := turn :: w.turns }

/-- One way to each view, the shorter one. -/
def meet (known new : List Way) : List Way :=
  new.foldl (fun found w =>
    if found.any fun old => old.now == w.now && old.length ≤ w.length then found
    else w :: found.filter (·.now != w.now)) known

def widen (next : Way → List Way) (known : List Way) : List Way := known.foldl (fun found w => meet found (next w)) []

/-- The ways out of a loop with `n` more passes. Unless `all` is set, only passes that bring something new
are followed. That misses the ways that use up every pass. -/
def passes (all : Bool) (may : Bool → Way → Bool) (body : List Way → List Way) :
    Nat → List Way → List Way → List Way → List Way
  | 0, now, _, out => meet out now
  | n + 1, now, seen, out =>
    let side := fun (yes : Bool) => (now.filter (may yes)).map fun w => w.on (.side yes) w.now
    let out := meet out (side false)
    let next := (body (side true)).filter fun w => all || !seen.any (·.now == w.now)
    if next.isEmpty then out else passes all may body n next (if all then [] else next ++ seen) out

def rounds : Code → List Nat
  | .seq a b | .branch _ _ a b => rounds a ++ rounds b
  | .loop _ _ n a => n :: rounds a
  | _ => []

/-- All passes are followed in the loops that have at most `whole` of them. -/
def ways (range : Range) (whole : Nat) (watched : List Paths.Fact) : Code → List Way → List Way
  | .skip, known => known
  | .halt _, _ => []
  | .seq a b, known => ways range whole watched b (ways range whole watched a known)
  | .gate k x xs, known => widen (fun w => (x :: xs).flatMap fun value =>
      (follow (chosen k value) (some k) watched w.now).map (w.on (.answer k value))) known
  | .shell k _, known => widen (fun w =>
      ((follow (refreshed k) (some k) watched w.now).filter (range.possible k watched)).map fun now =>
        w.on (.print k now) now) known
  | .branch k g a b, known =>
    let side := fun (yes : Bool) => widen (fun w => (follow (branched k yes) .none watched w.now).map (w.on (.side yes)))
      (known.filter fun w => (test watched g).judge w.now != some !yes)
    meet (ways range whole watched a (side true)) (ways range whole watched b (side false))
  | .loop _ g n a, known =>
    let first := ways range whole watched a known
    passes (n ≤ whole) (fun yes w => (test watched g).judge w.now != some !yes) (ways range whole watched a) n first first []

/-- The values under these keys. One that no followed fact names differs from every compared value. -/
def valued (watched : List Paths.Fact) (seen : View) (under : String) : List (String × String) :=
  let compared := (watched.zip seen).filterMap fun (f, holds) => match f with
    | .is key value => if key.startsWith under then some (key, value, holds) else .none
    | .since .. => .none
  (compared.map (·.1)).eraseDups.map fun key =>
    (key, ((compared.find? fun (k, _, holds) => k == key && holds).map (·.2.1)).getD "another value")

/-- What a step prints on the way. A key with a range that no fact settles gets a value of the range. -/
def printed (range : Range) (watched : List Paths.Fact) (seen : View) (step : String) : List (String × String) :=
  let under := "steps." ++ step ++ ".output."
  let open_ := fun (key value : String) => ((place watched (.is key value)).bind (seen[·]?)).getD true
  let ranged := (range.filter fun r => r.1.startsWith under).filterMap fun r => (r.2.find? (open_ r.1)).map (r.1, ·)
  ranged ++ (valued watched seen under).filter fun v => !ranged.any (·.1 == v.1)

/-- Follows the way in the model. The error is the guard that does not decide as on the way. -/
partial def walk (range : Range) (watched : List Paths.Fact) (s : State) (turns : List Turn) (moves : List Move) :
    Except Guard (List Move) :=
  let go := fun (m : Move) (rest : List Turn) => match consume (.active s) m.receipt with
    | some (.active t) => walk range watched t rest (m :: moves)
    | _ => .ok moves.reverse
  match s.stack, turns with
  | [], _ => .ok moves.reverse
  | .run (.gate ..) :: _, .answer k value :: rest => go (.answered k value) rest
  | .run (.shell ..) :: _, .print k after :: rest =>
    go (.printed k (printed range watched after k)) rest
  | .run (.branch _ g ..) :: _, .side yes :: rest | .test _ g (_ + 1) _ :: _, .side yes :: rest =>
    if g.eval s.env == yes then go .silent rest else .error g
  | _, turns => go .silent turns

def search (range : Range) (program : Code) (claim : Claim) : Nat → List Paths.Fact → Verdict
  | 0, _ => .undecided
  | n + 1, followed =>
    let p := promise range claim followed
    let watched := (p.watched program).eraseDups
    let broken := fun (whole : Nat) =>
      let starts := (follow begun .none watched (view watched (fun _ => "") [])).map fun v => { first := v, now := v : Way }
      ((ways range whole watched program starts).filter fun w =>
        !claim.holds fun f => ((place watched f).bind (w.now[·]?)).getD false).foldl
          (fun best w => match best with
            | some (old : Way) => if old.length ≤ w.length then best else some w
            | .none => some w) .none
    let found := match broken 0 with
      | some w => some w
      | .none => if p.kept program then .none else
          ((rounds program).mergeSort (· ≤ ·)).eraseDups.findSome? broken
    match found with
    | .none => .kept followed
    | some w =>
      let inputs := valued watched w.first "inputs."
      match walk range watched ⟨[.run program], given inputs⟩ w.turns.reverse [] with
      | .ok moves => .broken inputs moves
      | .error g =>
        let more := (Paths.tested.compared g).filter fun f => !watched.contains f
        if more.isEmpty then .undecided else search range program claim n (followed ++ more.eraseDups)

def Ask.verdict (ask : Ask) (range : Range) (program : Code) : Verdict :=
  let found := search range program ask.claim ((Paths.tested program).length + 1) []
  if !program.ids.contains "" && found.checked range program ask then found else .undecided

/-! ## The answers are right -/

theorem verdict_checked {ask : Ask} {range : Range} {program : Code} {v : Verdict} (is : ask.verdict range program = v)
    (decided : v ≠ .undecided) : "" ∉ program.ids ∧ v.checked range program ask = true := by
  unfold Ask.verdict at is
  simp only at is
  split at is
  · rename_i ok
    subst is
    simpa using ok
  · exact absurd is.symm decided

theorem following_holds {claim : Claim} {followed : List Paths.Fact} {look : Paths.Fact → Bool} :
    (following claim followed).holds look = claim.holds look := by
  induction followed with
  | nil => rfl
  | cons f fs ih => simp [following, Claim.holds, ih]

/-- A law that is listed as kept holds for every run that the workflow completes: for all answers at the
gates, all inputs and all output of the programs in the stated range. -/
theorem kept_right {ask : Ask} {range : Range} {program : Code} {followed : List Paths.Fact}
    (is : ask.verdict range program = .kept followed) {env out : Env} {receipts : List Receipt}
    (fresh : ∀ key, key.startsWith "inputs." = false → env key = "") (stated : range.admitsAll receipts)
    (ran : replay (start program env) receipts = some (.active ⟨[], out⟩)) (good : out "$failed" = "") :
    ask.means out (steps receipts) := by
  obtain ⟨named, ok⟩ := verdict_checked is (by simp)
  have holds := Paths.kept_concludes ok fresh stated ran good
  simp only [promise, following_holds] at holds
  exact (ask.right (unnamed named ran good)).mp holds

theorem given_fresh (inputs : List (String × String)) (key : String) (other : key.startsWith "inputs." = false) :
    given inputs key = "" := by simp [given, other]

theorem admitted_right {range : Range} {moves : List Move} (inside : moves.all (·.admitted range) = true) :
    range.admitsAll (moves.map Move.receipt) := by
  intro step output mem r ranged under
  obtain ⟨m, own, same⟩ := List.mem_map.mp mem
  cases m <;> simp only [Move.receipt, Receipt.move.injEq, Output.success.injEq, reduceCtorEq, false_and] at same
  obtain ⟨rfl, rfl⟩ := same
  have := List.all_eq_true.mp (List.all_eq_true.mp inside _ own) r ranged
  simpa [under] using this

/-- The run that is listed for a broken law starts with inputs alone, prints only what the range admits,
completes, and breaks the law. -/
theorem broken_right {ask : Ask} {range : Range} {program : Code} {inputs : List (String × String)} {moves : List Move}
    (is : ask.verdict range program = .broken inputs moves) :
    ∃ out, replay (start program (given inputs)) (moves.map Move.receipt) = some (.active ⟨[], out⟩)
      ∧ out "$failed" = "" ∧ range.admitsAll (moves.map Move.receipt) ∧ ¬ ask.means out (steps (moves.map Move.receipt)) := by
  obtain ⟨named, ok⟩ := verdict_checked is (by simp)
  simp only [Verdict.checked, Bool.and_eq_true, Option.any_eq_true] at ok
  obtain ⟨inside, out, over, wrong⟩ := ok
  unfold ended at over
  split at over
  · rename_i ran
    split at over
    · rename_i good
      cases over
      refine ⟨_, ran, good, admitted_right inside, fun right => ?_⟩
      simp [(ask.right (unnamed named ran good)).mpr right] at wrong
    · cases over
  · cases over

/-! ## The questions of a workflow -/

/-- The step that gives the verdict, the answers that accept, and the accepting answers that rest on the
word of a party that gains. -/
def Conduct.verdict (id : String) (c : Conduct) : String × List (String × String) × List (String × String) :=
  let keyed := fun (counts : Outcome → Bool) =>
    (c.outcomes.filter counts).map fun (o : Outcome) => (s!"steps.{id}.output.choice", o.choice)
  match c.judges.bind (·.read) with
  | some read =>
    let printed := read.accepts.map ((read.key, ·))
    (read.step, printed, if c.outcomes.any fun o => (o.decider c).gains then printed else [])
  | .none =>
    (id, keyed fun o => o.act == .approval || o.act == .overrule && !o.selfDecided c .overrule,
      keyed (·.selfDecided c .approval))

/-- What the reviewing programs print, as the gates that read them state it. -/
def ranges (w : Workflow) : Range :=
  (gates w).filterMap fun (_, c) => match c.judges.bind (·.read) with
    | some read => if read.rejects.isEmpty then .none else some (read.key, read.accepts ++ read.rejects)
    | .none => .none

/-- The questions to the completed runs of a workflow, each with the gate that has to answer for it. -/
def asks (w : Workflow) : List (String × Ask) :=
  let judging := (gates w).filterMap fun (id, c) => c.judges.map fun j => (id, j.of, c.verdict id)
  (gates w).flatMap (fun (id, c) =>
    let (_, accepting, own) := c.verdict id
    (if accepting.isEmpty then [] else [(id, Ask.ownWord own)])
      ++ (if c.judges.isSome then [] else match c.outcomes.filter (·.act == .setback) with
        | [] => []
        | failing => [(id, Ask.unsaid (failing.map fun o => (s!"steps.{id}.output.choice", o.choice)))]))
  ++ (judging.flatMap (·.2.1)).eraseDups.map (fun work =>
    let judges := judging.filter (·.2.1.contains work)
    (", ".intercalate (judges.map (·.1)), Ask.unproved work (judges.map (·.2.2.1))))
  ++ judging.flatMap fun (id, works, verdict, accepting, _) =>
    works.map (fun work => (id, Ask.changed work verdict)) ++ [(id, Ask.overridden works verdict accepting)]

structure RunRow where
  law : Law
  workflow : String
  gate : String
  /-- The work that is concerned, where the question names it. -/
  work : String
  state : String
  /-- The run that breaks the law. -/
  run : String := ""

def Move.text : Move → Option String
  | .silent => .none
  | .answered gate value => some s!"{gate}: {value}"
  | .printed step values => if values.isEmpty then .none else
    some s!"{step} prints {", ".intercalate (values.map fun (key, value) =>
      s!"{(key.splitOn ".output.").getLastD key} = {value}")}"

def Verdict.row (v : Verdict) (ask : Ask) (workflow gate : String) : RunRow :=
  let work := match ask with
    | .unproved work _ | .changed work _ => work
    | .overridden works .. => ", ".intercalate works
    | _ => ""
  match v with
  | .kept _ => { law := ask.law, workflow, gate, work, state := "kept" }
  | .undecided => { law := ask.law, workflow, gate, work, state := "undecided" }
  | .broken inputs moves =>
    { law := ask.law, workflow, gate, work, state := "broken"
      run := "; ".intercalate (inputs.map (fun (key, value) => s!"{key} = {value}") ++ moves.filterMap Move.text) }

/-- A gate approves or holds a review, and does not say of which work. Then L10 to L12 cannot be asked. -/
def Conduct.unstated (c : Conduct) : Bool :=
  c.judges.isNone && (c.review.isSome || c.outcomes.any (·.act == .approval))

/-- Every question to the completed runs of a workflow, with its answer. -/
def runRows (w : Workflow) : List RunRow :=
  (gates w).flatMap (fun (id, c) =>
    if c.unstated then [Law.claimantProves, .exactScope, .verdictBinds].map fun law =>
      { law, workflow := w.id, gate := id, work := "", state := "unstated" } else [])
  ++ (asks w).map fun (id, ask) => (ask.verdict (ranges w) w.code).row ask w.id id

def runListing (rows : List RunRow) : String :=
  "\n".intercalate ("law\tworkflow\tgate\twork\tstate\trun" :: (Law.all.flatMap fun law =>
    (rows.filter (·.law == law)).map fun r =>
      "\t".intercalate [s!"L{r.law.number}", r.workflow, r.gate, r.work, r.state, r.run])) ++ "\n"

end OpenMath.Laws
