import Execution

/-!
What holds at the end of every complete run of a workflow, whatever each agent answers and whatever each
program prints. `after` follows a program over the truth values of a few facts, with every loop taken until
nothing new appears. `conclusion` proves that no run of the model of the engine escapes it: a claim that the
analysis accepts holds at the end of each run that ends without a halt.

A choice of an earlier pass keeps its value when a later pass skips the gate. So a claim that work was
examined needs `since`: the examination took place after the last change, not only at some time.
-/

namespace OpenMath.Paths

open Execution

inductive Fact where
  /-- The value of a key is this text. -/
  | is (key value : String)
  /-- The step `a` took place, and the step `b` has not taken place after it. -/
  | since (a b : String)
  deriving DecidableEq, Repr

/-- `log` holds the steps that took place, the latest first. -/
def Fact.holds (env : Env) (log : List String) : Fact → Bool
  | .is key value => env key == value
  | .since a b => (log.takeWhile (· != b)).contains a

inductive Claim where
  | fact (f : Fact)
  | no (c : Claim)
  | all (c d : Claim)
  | any (c d : Claim)
  deriving Repr

namespace Claim

/-- The last answer at a gate. -/
def chose (step value : String) : Claim := .fact (.is ("steps." ++ step ++ ".output.choice") value)

/-- The last value that a program printed under a name. -/
def printed (step name value : String) : Claim :=
  .fact (.is ("steps." ++ step ++ ".output.data." ++ name) value)

/-- The condition of a branch held the last time that the run came to it. -/
def entered (branch : String) : Claim :=
  .fact (.is ("steps." ++ branch ++ ".output.condition_result") "true")

/-- The step `a` took place after the last time that `b` did. -/
def since (a b : String) : Claim := .fact (.since a b)

def every (first : Claim) (rest : List Claim) : Claim := rest.foldl .all first

end Claim

def Claim.facts : Claim → List Fact
  | .fact f => [f]
  | .no c => c.facts
  | .all c d | .any c d => c.facts ++ d.facts

def Claim.holds (look : Fact → Bool) : Claim → Bool
  | .fact f => look f
  | .no c => !c.holds look
  | .all c d => c.holds look && d.holds look
  | .any c d => c.holds look || d.holds look

/-- The truth values of the watched facts, in their order. -/
abbrev View := List Bool

def view (watched : List Fact) (env : Env) (log : List String) : View := watched.map (·.holds env log)

/-- The place of a fact among the watched ones. -/
def place : List Fact → Fact → Option Nat
  | [], _ => none
  | f :: fs, g => if f = g then some 0 else (place fs g).map (· + 1)

/-- A guard with its comparisons replaced by places, so that the names are compared once and not for each
view. -/
inductive Test where
  | at (place : Option Nat)
  | neg (t : Test)
  | both (t u : Test)
  | either (t u : Test)

def test (watched : List Fact) : Guard → Test
  | .eq key value => .at (place watched (.is key value))
  | .neg g => .neg (test watched g)
  | .both g h => .both (test watched g) (test watched h)
  | .either g h => .either (test watched g) (test watched h)

/-- The value of a guard as far as the watched facts decide it. -/
def Test.judge (seen : View) : Test → Option Bool
  | .at none => none
  | .at (some n) => seen[n]?
  | .neg t => (t.judge seen).map (!·)
  | .both t u => match t.judge seen, u.judge seen with
    | some false, _ | _, some false => some false
    | some true, some true => some true
    | _, _ => none
  | .either t u => match t.judge seen, u.judge seen with
    | some true, _ | _, some true => some true
    | some false, some false => some false
    | _, _ => none

/-- What an event does to a key. -/
inductive Change where
  | keep
  | set (value : String)
  | free

/-- The step that takes place adds itself to the log. -/
def extend : Option String → List String → List String
  | none, log => log
  | some step, log => step :: log

def noted (event : Option String) (a b : String) : Option Bool :=
  match event with
  | none => none
  | some step => if step == b then some false else if step == a then some true else none

/-- What can happen to the watched facts: each list gives the new value of each fact, or none where it
stays. A freed key has one value: `picked` holds the values already taken. -/
def patches (change : String → Change) (event : Option String) :
    List Fact → List (String × String) → List (List (Option Bool))
  | .since a b :: fs, picked => (patches change event fs picked).map (noted event a b :: ·)
  | .is key value :: fs, picked =>
    match change key with
    | .keep => (patches change event fs picked).map (none :: ·)
    | .set new => (patches change event fs picked).map (some (new == value) :: ·)
    | .free => match picked.lookup key with
      | some known => (patches change event fs picked).map (some (known == value) :: ·)
      | none => (patches change event fs ((key, value) :: picked)).map (some true :: ·)
        ++ (patches change event fs picked).map (some false :: ·)
  | [], _ => [[]]

def patched (seen : View) (patch : List (Option Bool)) : View := List.zipWith Option.getD patch seen

/-- Every view that can follow. -/
def follow (change : String → Change) (event : Option String) (watched : List Fact) (seen : View) :
    List View :=
  (patches change event watched []).map (patched seen)

def chosen (step value key : String) : Change :=
  if key == "steps." ++ step ++ ".output.choice" then .set value else .keep

def branched (step : String) (value : Bool) (key : String) : Change :=
  if key == "steps." ++ step ++ ".output.condition_result" then .set (toString value) else .keep

def refreshed (step key : String) : Change :=
  if key.startsWith ("steps." ++ step ++ ".output.") then .free else .keep

/-- At the start only the inputs have values. -/
def begun (key : String) : Change := if key.startsWith "inputs." then .free else .set ""

def join (known new : List View) : List View :=
  new.foldl (fun found x => if found.contains x then found else x :: found) known

def spread (next : View → List View) (known : List View) : List View :=
  known.foldl (fun found x => join found (next x)) []

/-- Passes through a loop until nothing new appears. -/
def settle (again : View → Bool) (body : List View → Option (List View)) :
    Nat → List View → Option (List View)
  | 0, _ => none
  | n + 1, known => do
    let new ← body (known.filter again)
    if new.all known.contains then some known else settle again body n (join known new)

/-- The values that a program prints under a key, where its text admits no other. -/
abbrev Range := List (String × List String)

/-- What the step printed is in the range. -/
def Range.admits (range : Range) (step : String) (output : Env) : Prop :=
  ∀ r ∈ range, r.1.startsWith ("steps." ++ step ++ ".output.") = true → output r.1 ∈ r.2

/-- One of the values is not excluded by the watched facts. -/
def Range.possible (range : Range) (step : String) (watched : List Fact) (seen : View) : Bool :=
  range.all fun r => !r.1.startsWith ("steps." ++ step ++ ".output.")
    || r.2.any fun value => ((place watched (.is r.1 value)).bind (seen[·]?)).getD true

def after (watched : List Fact) (range : Range := []) : Code → List View → Option (List View)
  | .skip, known => some known
  | .seq a b, known => (after watched range a known).bind (after watched range b)
  | .gate k x xs, known =>
    some (spread (fun v => (x :: xs).flatMap fun value =>
      follow (chosen k value) (some k) watched v) known)
  | .shell k _, known =>
    some (spread (fun v => (follow (refreshed k) (some k) watched v).filter (range.possible k watched)) known)
  | .halt k, _ => if k = "" then none else some []
  | .branch k g a b, known => do
    let side := fun (value : Bool) => spread (fun v => follow (branched k value) none watched v)
      (known.filter fun v => (test watched g).judge v != some !value)
    return join (← after watched range a (side true)) (← after watched range b (side false))
  | .loop _ g _ a, known =>
    (after watched range a known).bind
      (settle (fun v => (test watched g).judge v != some false) (after watched range a) 1000)

/-- Every comparison that a guard of the program makes. -/
def tested : Code → List Fact
  | .seq a b => tested a ++ tested b
  | .branch _ g a b => compared g ++ tested a ++ tested b
  | .loop _ g _ a => compared g ++ tested a
  | _ => []
where
  compared : Guard → List Fact
    | .eq key value => [.is key value]
    | .neg g => compared g
    | .both g h | .either g h => compared g ++ compared h

/-- What a workflow promises about every run that it completes. The analysis follows the values that the
guards compare in the steps `about`; it takes every other guard both ways. -/
structure Promise where
  says : String
  about : List String
  claim : Claim
  range : Range := []
  deriving Repr

def Promise.watched (p : Promise) (program : Code) : List Fact :=
  p.claim.facts ++ (tested program).filter fun f => match f with
    | .is key _ => p.about.any fun step => key.startsWith ("steps." ++ step ++ ".")
    | .since .. => false

def Promise.ends (p : Promise) (program : Code) : Option (List View) :=
  let watched := (p.watched program).eraseDups
  after watched p.range program (follow begun none watched (view watched (fun _ => "") []))

/-- The analysis accepts the promise: no way through the program ends without it. -/
def Promise.kept (p : Promise) (program : Code) : Bool :=
  let watched := (p.watched program).eraseDups
  (p.ends program).any (·.all fun v => p.claim.holds fun f => ((place watched f).bind (v[·]?)).getD false)

/-- The search without the further facts that the program tests is short and often decides already. -/
def Promise.held (p : Promise) (program : Code) : Bool := { p with about := [] }.kept program || p.kept program

/-- The facts at an end that breaks the promise, for the message to the author. -/
def Promise.counterexample (p : Promise) (program : Code) : String :=
  let watched := (p.watched program).eraseDups
  match p.ends program with
  | none => "The analysis found no end: a loop has too many states, or a halt has no name."
  | some ends => match ends.find? fun v => !(p.claim.holds fun f => ((place watched f).bind (v[·]?)).getD false) with
    | none => ""
    | some v => "A run can end with only these facts true: " ++ String.intercalate "; "
        ((watched.zip v).filterMap fun (f, true?) => if true? then some (match f with
          | .is key value => key ++ " = " ++ value
          | .since a b => a ++ " after the last " ++ b) else none)

/-! ## Each move of the engine is followed -/

theorem mem_join {known new : List View} {x : View} : x ∈ join known new ↔ x ∈ known ∨ x ∈ new := by
  unfold join
  induction new generalizing known with
  | nil => simp
  | cons y ys ih =>
    simp only [List.foldl_cons, ih, List.mem_cons]
    split
    · rename_i seen
      have : y ∈ known := by simpa using seen
      constructor
      · rintro (h | h) <;> simp [h]
      · rintro (h | rfl | h) <;> simp [*]
    · simp only [List.mem_cons]
      constructor
      · rintro ((h | h) | h) <;> simp [h]
      · rintro (h | h | h) <;> simp [h]

theorem mem_spread {next : View → List View} {known : List View} {x y : View}
    (mem : x ∈ known) (step : y ∈ next x) : y ∈ spread next known := by
  have general : ∀ (known found : List View), (y ∈ found ∨ ∃ x ∈ known, y ∈ next x) →
      y ∈ known.foldl (fun found x => join found (next x)) found := by
    intro known
    induction known with
    | nil => intro found h; simpa using h
    | cons z zs ih =>
      intro found h
      apply ih
      rcases h with h | ⟨x, mem, step⟩
      · exact .inl (mem_join.mpr (.inl h))
      · rcases List.mem_cons.mp mem with rfl | mem
        · exact .inl (mem_join.mpr (.inr step))
        · exact .inr ⟨x, mem, step⟩
  exact general known [] (.inr ⟨x, mem, step⟩)

theorem place_view {watched : List Fact} {env : Env} {log : List String} {f : Fact} {n : Nat}
    (found : place watched f = some n) : (view watched env log)[n]? = some (f.holds env log) := by
  induction watched generalizing n with
  | nil => simp [place] at found
  | cons g gs ih =>
    simp only [place] at found
    split at found
    · rename_i same
      cases found
      simp [view, same]
    · obtain ⟨m, further, rfl⟩ := Option.map_eq_some_iff.mp found
      simpa [view] using ih further

theorem place_mem {watched : List Fact} {f : Fact} (mem : f ∈ watched) : ∃ n, place watched f = some n := by
  induction watched with
  | nil => cases mem
  | cons g gs ih =>
    simp only [place]
    split
    · exact ⟨0, rfl⟩
    · rename_i other
      rcases List.mem_cons.mp mem with rfl | mem
      · exact absurd rfl other
      · obtain ⟨n, found⟩ := ih mem
        exact ⟨n + 1, by simp [found]⟩

theorem judge_view {watched : List Fact} {env : Env} {log : List String} {g : Guard} {b : Bool}
    (found : (test watched g).judge (view watched env log) = some b) : g.eval env = b := by
  induction g generalizing b with
  | eq key value =>
    simp only [test] at found
    cases at_place : place watched (.is key value) with
    | none => simp [at_place, Test.judge] at found
    | some n =>
      simp only [at_place, Test.judge, place_view at_place, Option.some.injEq] at found
      simpa [Fact.holds, Guard.eval] using found
  | neg g ih =>
    obtain ⟨c, seen, rfl⟩ := Option.map_eq_some_iff.mp found
    simp [Guard.eval, ih seen]
  | both g h ig ih =>
    simp only [test, Test.judge] at found
    split at found <;> simp_all [Guard.eval]
  | either g h ig ih =>
    simp only [test, Test.judge] at found
    split at found <;> simp_all [Guard.eval]

theorem holds_noted (event : Option String) (a b : String) (env old : Env) (log : List String) :
    (Fact.since a b).holds env (extend event log) = (noted event a b).getD ((Fact.since a b).holds old log) := by
  cases event with
  | none => rfl
  | some step =>
    simp only [Fact.holds, extend, noted, List.takeWhile_cons]
    by_cases last : step = b
    · simp [last]
    · by_cases first : step = a
      · simp [first, show a ≠ b from first ▸ last]
      · simp [last, first, Ne.symm first]

def Follows (change : String → Change) (old new : Env) : Prop :=
  ∀ key, match change key with
    | .keep => new key = old key
    | .set value => new key = value
    | .free => True

theorem mem_patches {change : String → Change} {event : Option String} {old new : Env} {log : List String}
    (moved : Follows change old new) (watched : List Fact) (picked : List (String × String))
    (true_picked : ∀ key value, picked.lookup key = some value → new key = value) :
    ∃ patch ∈ patches change event watched picked,
      patched (view watched old log) patch = view watched new (extend event log) := by
  induction watched generalizing picked with
  | nil => exact ⟨[], by simp [patches], rfl⟩
  | cons f fs ih =>
    have further : ∀ (head : Option Bool), head.getD (f.holds old log) = f.holds new (extend event log) →
        ∀ picked, (∀ key value, picked.lookup key = some value → new key = value) →
        ∃ patch ∈ (patches change event fs picked).map (head :: ·),
          patched (view (f :: fs) old log) patch = view (f :: fs) new (extend event log) := by
      intro head right picked true_picked
      obtain ⟨patch, mem, same⟩ := ih picked true_picked
      refine ⟨head :: patch, List.mem_map.mpr ⟨patch, mem, rfl⟩, ?_⟩
      simp only [patched, view, List.map_cons, List.zipWith_cons_cons, right] at same ⊢
      rw [same]
    cases f with
    | since a b => exact further _ (holds_noted event a b new old log).symm picked true_picked
    | is key value =>
      have at_key := moved key
      simp only [patches]
      cases how : change key with
      | keep =>
        simp only [how] at at_key ⊢
        exact further none (by simp [Fact.holds, at_key]) picked true_picked
      | set given =>
        simp only [how] at at_key ⊢
        exact further _ (by simp [Fact.holds, at_key]) picked true_picked
      | free =>
        simp only
        cases known : picked.lookup key with
        | some taken => exact further _ (by simp [Fact.holds, true_picked key taken known]) picked true_picked
        | none =>
          by_cases same : new key = value
          · obtain ⟨patch, mem, right⟩ := further (some true) (by simp [Fact.holds, same])
              ((key, value) :: picked) (by
                intro k v found
                rw [List.lookup_cons] at found
                split at found
                · rename_i equal
                  cases found
                  rw [beq_iff_eq.mp equal, same]
                · exact true_picked k v found)
            exact ⟨patch, List.mem_append_left _ mem, right⟩
          · obtain ⟨patch, mem, right⟩ := further (some false) (by simp [Fact.holds, same]) picked true_picked
            exact ⟨patch, List.mem_append_right _ mem, right⟩

theorem mem_follow {change : String → Change} {event : Option String} {old new : Env} {log : List String}
    (moved : Follows change old new) (watched : List Fact) :
    view watched new (extend event log) ∈ follow change event watched (view watched old log) := by
  obtain ⟨patch, mem, same⟩ := mem_patches (event := event) (log := log) moved watched [] (by simp)
  exact List.mem_map.mpr ⟨patch, mem, same⟩

/-- The step that an effect adds to the log. -/
def event : Effect → Option String
  | .choose k _ | .success k => some k
  | _ => none

/-- The rest of a run that ends without a halt, with the log at its end. -/
inductive Ends (range : Range := []) : State → List String → Env → List String → Prop where
  | done (good : env "$failed" = "") : Ends range ⟨[], env⟩ log env log
  | step {f : Frame} {r : Rule} {rest : List Frame} {env output : Env}
      (mem : r ∈ f.rules) (allowed : r.1.enabled env = true)
      (stated : ∀ k, r.1 = .success k → range.admits k output)
      (more : Ends range (successor r rest env output) (extend (event r.1) log) out final) :
      Ends range ⟨f :: rest, env⟩ log out final

def Leaves (range : Range) (watched : List Fact) (known : List View) (rest : List Frame) (out : Env) (final : List String) :
    Prop := ∃ env log, view watched env log ∈ known ∧ Ends range ⟨rest, env⟩ log out final

theorem set_follows (k v : String) (env : Env) :
    Follows (chosen k v) env fun key => if key == "steps." ++ k ++ ".output.choice" then v else env key := by
  intro key
  by_cases same : key = "steps." ++ k ++ ".output.choice" <;> simp [chosen, same]

theorem branch_follows (k : String) (b : Bool) (env : Env) :
    Follows (branched k b) env
      fun key => if key == "steps." ++ k ++ ".output.condition_result" then toString b else env key := by
  intro key
  by_cases same : key = "steps." ++ k ++ ".output.condition_result" <;> simp [branched, same]

theorem print_follows (k : String) (env output : Env) :
    Follows (refreshed k) env
      fun key => if key.startsWith ("steps." ++ k ++ ".output.") then output key else env key := by
  intro key
  cases same : key.startsWith ("steps." ++ k ++ ".output.") <;> simp [refreshed, same]

theorem settle_sound {again : View → Bool} {body : List View → Option (List View)} {n : Nat}
    {start known : List View} (ok : settle again body n start = some known) :
    (∀ x ∈ start, x ∈ known) ∧ ∃ new, body (known.filter again) = some new ∧ ∀ x ∈ new, x ∈ known := by
  induction n generalizing start with
  | zero => simp [settle] at ok
  | succ n ih =>
    simp only [settle, Option.bind_eq_bind, Option.bind_eq_some_iff] at ok
    obtain ⟨new, found, ok⟩ := ok
    split at ok
    · rename_i closed
      cases ok
      exact ⟨fun _ h => h, new, found, by simpa using closed⟩
    · obtain ⟨from_start, rest⟩ := ih ok
      exact ⟨fun x h => from_start x (mem_join.mpr (.inl h)), rest⟩

theorem view_kept {watched : List Fact} {known : List View} {env : Env} {log : List String} {g : Guard}
    {b : Bool} (mem : view watched env log ∈ known) (value : g.eval env = b) :
    view watched env log ∈ known.filter fun v => (test watched g).judge v != some !b := by
  refine List.mem_filter.mpr ⟨mem, ?_⟩
  simp only [bne_iff_ne, ne_eq]
  intro found
  have := judge_view found
  simp [value] at this

theorem possible_print {range : Range} {k : String} {watched : List Fact} {env output : Env} {log : List String}
    (stated : range.admits k output) :
    range.possible k watched (view watched
      (fun key => if key.startsWith ("steps." ++ k ++ ".output.") then output key else env key) log) = true := by
  simp only [Range.possible, List.all_eq_true, Bool.or_eq_true, Bool.not_eq_true', List.any_eq_true]
  intro r mem
  cases printed : r.1.startsWith ("steps." ++ k ++ ".output.") with
  | false => exact .inl rfl
  | true =>
    refine .inr ⟨_, stated r mem printed, ?_⟩
    cases found : place watched (.is r.1 (output r.1)) with
    | none => rfl
    | some n => simp only [Option.bind_some, place_view found, Option.getD_some, Fact.holds, printed, ite_true, beq_self_eq_true]

theorem left {range : Range} {watched : List Fact} {c : Code} {known ends : List View}
    (ok : after watched range c known = some ends)
    {env out : Env} {log final : List String} {rest : List Frame} (mem : view watched env log ∈ known)
    (run : Ends range ⟨.run c :: rest, env⟩ log out final) : Leaves range watched ends rest out final := by
  induction c generalizing known ends env log rest with
  | skip =>
    cases ok
    cases run with
    | step rule _ _ more =>
      simp only [Frame.rules, List.mem_singleton] at rule
      subst rule
      exact ⟨env, log, mem, more⟩
  | seq a b ia ib =>
    obtain ⟨mid, first, second⟩ := Option.bind_eq_some_iff.mp ok
    cases run with
    | step rule _ _ more =>
      simp only [Frame.rules, List.mem_singleton] at rule
      subst rule
      obtain ⟨env₁, log₁, mem₁, run₁⟩ := ia first mem more
      exact ib second mem₁ run₁
  | gate k x xs =>
    cases ok
    cases run with
    | step rule _ _ more =>
      simp only [Frame.rules, List.mem_map] at rule
      obtain ⟨v, choice, rfl⟩ := rule
      refine ⟨_, _, mem_spread mem (List.mem_flatMap.mpr ⟨v, choice, ?_⟩), more⟩
      exact mem_follow (set_follows k v env) watched
  | halt k =>
    simp only [after] at ok
    split at ok
    · cases ok
    · rename_i named
      cases run with
      | step rule _ _ more =>
        simp only [Frame.rules, List.mem_singleton] at rule
        subst rule
        cases more with
        | done good => exact absurd good (by simpa using named)
  | shell k strict =>
    cases ok
    cases run with
    | step rule allowed stated more =>
      rename_i output
      simp only [Frame.rules, List.mem_singleton] at rule
      subst rule
      exact ⟨_, _, mem_spread mem (List.mem_filter.mpr ⟨mem_follow (print_follows k env output) watched,
        possible_print (log := extend (some k) log) (stated k rfl)⟩), more⟩
  | branch k g a b ia ib =>
    simp only [after, Option.bind_eq_bind, Option.bind_eq_some_iff] at ok
    obtain ⟨yes, first, no, second, ok⟩ := ok
    cases ok
    cases run with
    | step rule allowed _ more =>
      simp only [Frame.rules, List.mem_cons, List.not_mem_nil, or_false] at rule
      rcases rule with rfl | rfl
      · obtain ⟨env₁, log₁, mem₁, run₁⟩ := ia first
          (mem_spread (view_kept mem (beq_iff_eq.mp allowed))
            (mem_follow (event := none) (branch_follows k true env) watched)) more
        exact ⟨env₁, log₁, mem_join.mpr (.inl mem₁), run₁⟩
      · obtain ⟨env₁, log₁, mem₁, run₁⟩ := ib second
          (mem_spread (view_kept mem (beq_iff_eq.mp allowed))
            (mem_follow (event := none) (branch_follows k false env) watched)) more
        exact ⟨env₁, log₁, mem_join.mpr (.inr mem₁), run₁⟩
  | loop k g n a ia =>
    obtain ⟨first, once, ok⟩ := Option.bind_eq_some_iff.mp ok
    obtain ⟨from_first, new, again, closed⟩ := settle_sound ok
    have tests : ∀ (n : Nat) (env : Env) (log : List String), view watched env log ∈ ends →
        Ends range ⟨.test k g n a :: rest, env⟩ log out final → Leaves range watched ends rest out final := by
      intro n
      induction n with
      | zero =>
        intro env log mem run
        cases run with
        | step rule _ _ more =>
          simp only [Frame.rules, List.mem_singleton] at rule
          subst rule
          exact ⟨env, log, mem, more⟩
      | succ n ih =>
        intro env log mem run
        cases run with
        | step rule allowed _ more =>
          simp only [Frame.rules, List.mem_cons, List.not_mem_nil, or_false] at rule
          rcases rule with rfl | rfl
          · obtain ⟨env₁, log₁, mem₁, run₁⟩ := ia again
              (view_kept (b := true) mem (beq_iff_eq.mp allowed)) more
            exact ih env₁ log₁ (closed _ mem₁) run₁
          · exact ⟨env, log, mem, more⟩
    cases run with
    | step rule _ _ more =>
      simp only [Frame.rules, List.mem_singleton] at rule
      subst rule
      obtain ⟨env₁, log₁, mem₁, run₁⟩ := ia once mem more
      exact tests n env₁ log₁ (from_first _ mem₁) run₁

/-- The steps that took place in a run, the latest first. -/
def steps (receipts : List Receipt) : List String :=
  (receipts.filterMap fun r => match r with
    | .move (.choose k _) _ | .move (.success k) _ => some k
    | _ => none).reverse

/-- Every program printed a value in the range. -/
def Range.admitsAll (range : Range) (receipts : List Receipt) : Prop :=
  ∀ k output, .move (.success k) output ∈ receipts → range.admits k output

theorem ends_of_replay {range : Range} {receipts : List Receipt} {s : Run} {out : Env} (log : List String)
    (stated : range.admitsAll receipts)
    (ran : replay s receipts = some (.active ⟨[], out⟩)) (good : out "$failed" = "") :
    Ends range s.current log out (steps receipts ++ log) := by
  induction receipts generalizing s log with
  | nil =>
    cases ran
    exact .done good
  | cons r rs ih =>
    cases taken : consume s r with
    | none => simp [replay, taken] at ran
    | some t =>
      have rest := fun log => ih (s := t) log (fun k output mem => stated k output (List.mem_cons_of_mem _ mem)) (by simpa [replay, taken] using ran)
      cases r with
      | move o result =>
        cases s with
        | held => simp [consume] at taken
        | active state =>
          obtain ⟨u, found, rfl⟩ := Option.map_eq_some_iff.mp taken
          obtain ⟨_ | ⟨f, tail⟩, env⟩ := state
          · simp [advance] at found
          · simp only [advance] at found
            obtain ⟨rule, picked, rfl⟩ := Option.map_eq_some_iff.mp found
            have allowed := (Bool.and_eq_true_iff.mp (List.find?_some (p := accepts env o) picked)).1
            have same : expected rule.1 = o := picked_tag picked
            refine .step (output := result) (List.mem_of_find?_eq_some picked) allowed ?_ ?_
            · intro k printed
              refine stated k result ?_
              rw [printed] at same
              simp [← same, expected]
            have further := rest (extend (event rule.1) log)
            have logged : steps (.move o result :: rs) ++ log
                = steps rs ++ extend (event rule.1) log := by
              subst same
              cases rule.1 <;> simp [steps, event, extend, expected]
            rw [logged]
            exact further
      | suspend p =>
        cases s with
        | held => simp [consume] at taken
        | active state =>
          obtain ⟨_ | ⟨f, tail⟩, env⟩ := state
          · simp [consume] at taken
          · simp only [consume] at taken
            split at taken
            · cases taken
              exact rest log
            · cases taken
      | release =>
        cases s with
        | active state =>
          obtain ⟨_ | ⟨f, tail⟩, env⟩ := state <;> simp [consume] at taken
        | held state =>
          cases taken
          exact rest log
      | done =>
        cases s with
        | held => simp [consume] at taken
        | active state =>
          obtain ⟨_ | ⟨f, tail⟩, env⟩ := state
          · cases taken
            exact rest log
          · simp [consume] at taken

/-- A promise that the analysis accepts holds at the end of every run that ends without a halt: for all
answers at the gates, all inputs and all output of the programs in the stated range. -/
theorem kept_concludes {program : Code} {p : Promise} (accepted : p.kept program = true) {env out : Env}
    {receipts : List Receipt} (fresh : ∀ key, key.startsWith "inputs." = false → env key = "")
    (stated : p.range.admitsAll receipts)
    (ran : replay (start program env) receipts = some (.active ⟨[], out⟩)) (good : out "$failed" = "") :
    p.claim.holds (·.holds out (steps receipts)) = true := by
  have ⟨ends, found, accepted⟩ : ∃ ends, p.ends program = some ends ∧ ends.all (fun v =>
      p.claim.holds fun f => ((place (p.watched program).eraseDups f).bind (v[·]?)).getD false) = true := by
    unfold Promise.kept at accepted
    cases found : p.ends program with
    | none => simp [found] at accepted
    | some ends => exact ⟨ends, rfl, by simpa [found] using accepted⟩
  have first := mem_follow (event := none) (log := []) (old := fun _ => "") (new := env) (change := begun)
    (by
      intro key
      cases input : key.startsWith "inputs." <;> simp [begun, input]
      exact fresh key input) (p.watched program).eraseDups
  obtain ⟨env₁, log₁, mem, run⟩ := left found first (ends_of_replay [] stated ran good)
  cases run with
  | done =>
    have all := List.all_eq_true.mp accepted _ mem
    have same : ∀ c : Claim, (∀ f ∈ c.facts, f ∈ p.claim.facts) →
        c.holds (fun f => ((place (p.watched program).eraseDups f).bind
          ((view (p.watched program).eraseDups out (steps receipts))[·]?)).getD false)
          = c.holds (·.holds out (steps receipts)) := by
      intro c
      induction c with
      | fact f =>
        intro inside
        have watched : f ∈ (p.watched program).eraseDups :=
          List.mem_eraseDups.mpr (List.mem_append_left _ (inside f (by simp [Claim.facts])))
        obtain ⟨n, found⟩ := place_mem watched
        simp [Claim.holds, found, place_view found]
      | no c ih => intro inside; simp only [Claim.holds, ih inside]
      | all c d ic id | any c d ic id =>
        intro inside
        simp only [Claim.holds, ic fun f h => inside f (List.mem_append_left _ h),
          id fun f h => inside f (List.mem_append_right _ h)]
    simpa [same p.claim fun _ h => h] using all

/-- A claim that the generator accepted holds at the end of each run that ends without a halt. -/
theorem conclusion {program : Code} {p : Promise} (accepted : p.held program = true) {env out : Env}
    {receipts : List Receipt} (fresh : ∀ key, key.startsWith "inputs." = false → env key = "")
    (stated : p.range.admitsAll receipts)
    (ran : replay (start program env) receipts = some (.active ⟨[], out⟩)) (good : out "$failed" = "") :
    p.claim.holds (·.holds out (steps receipts)) = true := by
  rcases Bool.or_eq_true _ _ ▸ accepted with short | long
  · exact kept_concludes short fresh stated ran good
  · exact kept_concludes long fresh stated ran good

end OpenMath.Paths
