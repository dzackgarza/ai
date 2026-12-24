import UnitLife

namespace OpenMath.UnitLife

def gates : List Gate := [.execute, .commit, .past]

def plans : List Plan := [.listed, .revised, .blocked, .replaced, .split]

def landings : List Landing := [.absent, .own, .spoiled, .foreign]

def bindings : List (Option Held) := none :: plans.flatMap fun plan => landings.map fun landing => some ⟨plan, landing⟩

def states : List State :=
  gates.flatMap fun gate => bindings.flatMap fun held => [Prepared.nothing, .faulty, .ready].flatMap fun prepared =>
    [Rest.ready, .waiting, .done, .stray].flatMap fun rest => [false, true].flatMap fun unreported =>
      [false, true].flatMap fun released => [false, true].map fun landed =>
        ⟨gate, held, prepared, rest, unreported, released, landed⟩

theorem every_state (s : State) : s ∈ states := by
  rcases s with ⟨gate, held, prepared, rest, unreported, released, landed⟩
  have gated : gate ∈ gates := by cases gate <;> decide
  have holding : held ∈ bindings := by
    rcases held with _ | ⟨plan, landing⟩
    · decide
    · cases plan <;> cases landing <;> decide
  simp only [states, List.mem_flatMap, List.mem_map]
  exact ⟨gate, gated, held, holding, prepared, by cases prepared <;> decide, rest, by cases rest <;> decide,
    unreported, by cases unreported <;> decide, released, by cases released <;> decide, landed, by cases landed <;> decide, rfl⟩

theorem everywhere {holds : State → Bool} (checked : states.all holds = true) (s : State) : holds s = true :=
  List.all_eq_true.mp checked s (every_state s)

theorem next_step (s : State) : permitted (advice s) s = true :=
  everywhere (holds := fun s => permitted (advice s) s) (by decide +kernel) s

theorem refusal_advises {act : Act} {s : State} {refusal : Refusal} (refused : decide act s = .error refusal) :
    refusal.next = advice s := by
  have same : ∀ {found : Refusal}, refuse s = .error found → found.next = advice s := by
    intro found equal
    injection equal with equal
    rw [← equal]
  cases act <;> simp only [decide, bind, stage, land, release] at refused <;> repeat' split at refused
  all_goals first
    | exact same refused
    | exact absurd refused (by simp [staying, passing])

theorem refusal_names_permitted {act : Act} {s : State} {refusal : Refusal}
    (refused : decide act s = .error refusal) : permitted refusal.next s = true := by
  rw [refusal_advises refused]
  exact next_step s

def advised (s : State) : State :=
  match decide (advice s) s with
  | .ok step => step.next
  | .error _ => s

def follow : Nat → State → State
  | 0, s => s
  | steps + 1, s => if s.gate == .past then s else follow steps (advised s)

theorem advice_passes (s : State) : (follow 5 s).gate = .past := by
  have passed := everywhere (holds := fun s => (follow 5 s).gate == .past) (by decide +kernel) s
  simpa using passed

def outcome (decision : Decision) : Option State :=
  match decision with
  | .ok step => some step.next
  | .error _ => none

def landsAgain (count : Nat) (s : State) : Bool :=
  match land s with
  | .ok step => outcome (land (written (step.writes.take count) s)) == some step.next
  | .error _ => true

def releasesAgain (count : Nat) (s : State) : Bool :=
  match release s with
  | .ok step => outcome (land (written (step.writes.take (count + 1)) s)) == some { step.next with gate := .past }
  | .error _ => true

def short (s : State) : Bool :=
  (match land s with | .ok step => step.writes.length ≤ 5 | .error _ => true)
    && (match release s with | .ok step => step.writes.length ≤ 5 | .error _ => true)

theorem all_short (s : State) : short s = true := everywhere (holds := short) (by decide +kernel) s

theorem lands_within (s : State) : ((List.range 6).all fun count => landsAgain count s) = true :=
  everywhere (holds := fun s => (List.range 6).all fun count => landsAgain count s) (by decide +kernel) s

theorem releases_within (s : State) : ((List.range 6).all fun count => releasesAgain count s) = true :=
  everywhere (holds := fun s => (List.range 6).all fun count => releasesAgain count s) (by decide +kernel) s

theorem lands_again (count : Nat) (s : State) : landsAgain count s = true := by
  have within := List.all_eq_true.mp (lands_within s)
  by_cases small : count < 6
  · exact within count (List.mem_range.mpr small)
  · have last := within 5 (by decide)
    have few := all_short s
    unfold landsAgain at last ⊢
    unfold short at few
    split
    · rename_i step landing
      simp only [landing, Bool.and_eq_true, decide_eq_true_eq] at last few
      rw [List.take_of_length_le (by omega)] at last ⊢
      exact last
    · rfl

theorem releases_again (count : Nat) (s : State) : releasesAgain count s = true := by
  have within := List.all_eq_true.mp (releases_within s)
  by_cases small : count < 6
  · exact within count (List.mem_range.mpr small)
  · have last := within 5 (by decide)
    have few := all_short s
    unfold releasesAgain at last ⊢
    unfold short at few
    split
    · rename_i step releasing
      simp only [releasing, Bool.and_eq_true, decide_eq_true_eq] at last few
      rw [List.take_of_length_le (by omega)] at last ⊢
      exact last
    · rfl

theorem interrupted_land (s : State) (step : Step) (landing : land s = .ok step) (count : Nat) :
    outcome (land (written (step.writes.take count) s)) = some step.next := by
  have again := lands_again count s
  simpa [landsAgain, landing] using again

theorem interrupted_release (s : State) (step : Step) (releasing : release s = .ok step) (count : Nat) :
    outcome (land (written (step.writes.take (count + 1)) s)) = some { step.next with gate := .past } := by
  have again := releases_again count s
  simpa [releasesAgain, releasing] using again

theorem release_needs_change (s : State) (landing : Landing) (held : s.held = some ⟨.listed, landing⟩)
    (kept : landing ≠ .foreign) : release s = refuse s := by
  unfold release
  split
  · rfl
  · cases landing <;> simp_all

def commitsPlanned (s : State) : Bool :=
  match land s with
  | .ok step => step.effect != .commit || (s.prepared == .ready
      && (s.held == some ⟨.listed, .absent⟩ || s.held == some ⟨.revised, .absent⟩))
  | .error _ => true

theorem commits_planned (s : State) : commitsPlanned s = true := everywhere (by decide +kernel) s

theorem commit_needs_plan (s : State) (step : Step) (landing : land s = .ok step) (made : step.effect = .commit) :
    s.prepared = .ready ∧ (s.held = some ⟨.listed, .absent⟩ ∨ s.held = some ⟨.revised, .absent⟩) := by
  have planned := commits_planned s
  simpa [commitsPlanned, landing, made] using planned

def listedWorkKept (s : State) : Bool :=
  s.held != some ⟨.listed, .absent⟩ || s.released || (advice s != .restore && advice s != .release)

theorem listed_work_kept (s : State) : listedWorkKept s = true := everywhere (by decide +kernel) s

def bindKeeps (s : State) : Bool :=
  match bind s, s.held with
  | .ok _, some held => held.plan == .split && held.landing == .absent
  | _, _ => true

theorem bind_keeps (s : State) : bindKeeps s = true := everywhere (by decide +kernel) s

theorem bind_keeps_unit (s : State) (step : Step) (held : Held) (binding : bind s = .ok step)
    (found : s.held = some held) : held = ⟨.split, .absent⟩ := by
  have kept := bind_keeps s
  rcases held with ⟨plan, landing⟩
  simpa [bindKeeps, binding, found] using kept

def releaseReached (s : State) : Bool :=
  if s.gate == .past || s.released then true
  else
    match s.held with
    | some ⟨.replaced, .absent⟩ =>
      permitted .release s || (match decide .restore s with | .ok step => permitted .release step.next | .error _ => false)
    | _ => true

theorem changed_plan_released (s : State) : releaseReached s = true := everywhere (by decide +kernel) s

end OpenMath.UnitLife
