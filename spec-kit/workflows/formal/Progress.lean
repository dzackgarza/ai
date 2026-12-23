import Machine

namespace OpenMath

abbrev Env := String → String

inductive Frame where
  | run (cmd : Code)
  | test (id : String) (g : Guard) (more : Nat) (body : Code)
  deriving Repr

inductive Effect where
  | silent
  | choose (id value : String)
  | fail (id : String)
  | success (id : String)
  | branch (id : String) (g : Guard) (value : Bool)
  | repeatIf (g : Guard) (value : Bool)
  deriving Repr

abbrev Rule := Effect × List Frame

def Frame.rules : Frame → List Rule
  | .run .skip => [(.silent, [])]
  | .run (.seq a b) => [(.silent, [.run a, .run b])]
  | .run (.gate k x xs) => (x :: xs).map fun v => (.choose k v, [])
  | .run (.halt k) => [(.fail k, [])]
  | .run (.shell k _) => [(.success k, [])]
  | .run (.branch k g a b) =>
      [(.branch k g true, [.run a]), (.branch k g false, [.run b])]
  | .run (.loop k g n a) => [(.silent, [.run a, .test k g n a])]
  | .test _ _ 0 _ => [(.silent, [])]
  | .test k g (n+1) a =>
      [(.repeatIf g true, [.run a, .test k g n a]), (.repeatIf g false, [])]

def Effect.enabled (env : Env) : Effect → Bool
  | .branch _ g b | .repeatIf g b => g.eval env == b
  | _ => true

def Effect.apply (env output : Env) : Effect → Env
  | .choose k v => fun key => if key == "steps." ++ k ++ ".output.choice" then v else env key
  | .branch k _ b => fun key => if key == "steps." ++ k ++ ".output.condition_result" then toString b else env key
  | .success k => fun key => if key.startsWith ("steps." ++ k ++ ".output.") then output key else env key
  | _ => env

def Code.cost : Code → Nat
  | .skip | .halt .. | .gate .. | .shell .. => 1
  | .seq a b => a.cost + b.cost + 1
  | .branch _ _ a b => max a.cost b.cost + 1
  | .loop _ _ n a => a.cost + n * (a.cost + 1) + 2

def Frame.cost : Frame → Nat
  | .run a => a.cost
  | .test _ _ n a => n * (a.cost + 1) + 1

def weight : List Frame → Nat
  | [] => 0
  | a :: l => a.cost + weight l

theorem enabled_rule (f : Frame) (env : Env) :
    ∃ r ∈ f.rules, r.1.enabled env = true := by
  cases f with
  | run c =>
    cases c with
    | branch k g a b => cases h : g.eval env <;> simp [Frame.rules, Effect.enabled, h]
    | gate k x xs => exact ⟨(.choose k x, []), by simp [Frame.rules], rfl⟩
    | _ => simp [Frame.rules, Effect.enabled]
  | test k g n a =>
    cases n <;> cases h : g.eval env <;> simp [Frame.rules, Effect.enabled, h]

theorem rule_decreases (f : Frame) (r : Rule) (hr : r ∈ f.rules) :
    weight r.2 < f.cost := by
  cases f with
  | run c =>
    cases c with
    | gate k x xs =>
      simp only [Frame.rules, List.mem_map] at hr
      obtain ⟨v, _, rfl⟩ := hr
      simp [weight, Frame.cost, Code.cost]
    | branch k g a b =>
      simp [Frame.rules] at hr
      rcases hr with rfl | rfl <;> simp [weight, Frame.cost, Code.cost] <;> omega
    | _ =>
      simp [Frame.rules] at hr
      subst r
      simp [weight, Frame.cost, Code.cost] <;> omega
  | test k g n a =>
    cases n
    · simp [Frame.rules] at hr
      subst r
      simp [weight, Frame.cost]
    · simp [Frame.rules] at hr
      rcases hr with (rfl | rfl) <;> simp [weight, Frame.cost, Nat.succ_mul] <;> omega

structure State where
  stack : List Frame
  env : Env

def successor (r : Rule) (rest : List Frame) (env output : Env) : State :=
  match r.1 with
  | .fail id => ⟨[], fun key => if key = "$failed" then id else env key⟩
  | _ => ⟨r.2 ++ rest, r.1.apply env output⟩

inductive Step : State → State → Prop where
  | take (top rest env output r) (member : r ∈ Frame.rules top) (allowed : r.1.enabled env = true) :
    Step ⟨top :: rest, env⟩ (successor r rest env output)

theorem no_deadlock (s : State) (unfinished : s.stack ≠ []) : ∃ t, Step s t := by
  obtain ⟨_|⟨f,tail⟩, env⟩ := s
  · exact False.elim (unfinished rfl)
  · obtain ⟨r, hr, he⟩ := enabled_rule f env
    exact ⟨_, .take f tail env env r hr he⟩

theorem decrease {s t : State} (h : Step s t) : weight t.stack < weight s.stack := by
  have add (xs ys : List Frame) : weight (xs ++ ys) = weight xs + weight ys := by
    induction xs <;> simp_all [weight, Nat.add_assoc]
  cases h with
  | take f rest env output r mem _ =>
    have hlt := rule_decreases f r mem
    simp only [successor, weight]
    split <;> simp only [weight, add] <;> omega

theorem termination : WellFounded (fun t s => Step s t) :=
  Subrelation.wf (fun h => decrease h) (measure (fun s : State => weight s.stack)).wf

theorem nonstuttering (s : State) (unfinished : s.stack ≠ []) :
    ∃ t, Step s t ∧ t ≠ s := by
  obtain ⟨t, h⟩ := no_deadlock s unfinished
  exact ⟨t, h, by rintro rfl; exact Nat.lt_irrefl _ (decrease h)⟩

inductive Path : State → State → Prop where
  | refl : Path s s
  | head : Step s t → Path t u → Path s u

theorem complete_path (s : State) :
    ∃ t, Path s t ∧ t.stack = [] := by
  induction s using termination.induction with
  | h s ih =>
    by_cases done : s.stack = []
    · exact ⟨s, .refl, done⟩
    · obtain ⟨u, h⟩ := no_deadlock s done
      obtain ⟨t, r, tdone⟩ := ih u h
      exact ⟨t, .head h r, tdone⟩

end OpenMath
