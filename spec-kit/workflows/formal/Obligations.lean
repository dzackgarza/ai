import Control
import Author

namespace OpenMath

def Code.requires (target : String) : Code → Bool
  | .skip => false
  | .halt _ => true
  | .gate k .. | .shell k _ => k == target
  | .seq a b => a.requires target || b.requires target
  | .branch _ _ a b => a.requires target && b.requires target
  | .loop _ _ _ a => a.requires target

def Frame.requires (target : String) : Frame → Bool
  | .run c => c.requires target
  | .test .. => false

def Frame.discharges (target : String) : Frame → Bool
  | .run (.halt _) => true
  | .run (.gate k ..) | .run (.shell k _) => k == target
  | _ => false

def Pending (target : String) (s : State) : Prop :=
  s.stack.any (Frame.requires target) = true

def ReachesBoundary (target : String) (s : State) : Prop :=
  ∃ f rest, s.stack = f :: rest ∧ f.discharges target = true

theorem obligation (target : String) {s t : State} (h : Step s t)
    (required : Pending target s) :
    ReachesBoundary target s ∨ Pending target t := by
  cases h with
  | take f rest env output r mem allowed =>
    have check :
        f.discharges target = true ∨ Pending target (successor r rest env output) := by
      cases f with
      | run c =>
        cases c with
        | gate k x xs =>
          simp only [Frame.rules, List.mem_map] at mem
          obtain ⟨v, _, rfl⟩ := mem
          simp [Pending, Frame.requires, Code.requires, Frame.discharges, successor, Effect.apply] at *
          grind
        | halt k =>
          simp [Frame.rules] at mem
          subst r
          simp [Frame.discharges]
        | branch k g a b =>
          simp [Frame.rules] at mem
          rcases mem with rfl | rfl <;>
            simp [Pending, Frame.requires, Code.requires, Frame.discharges, successor, Effect.apply] at * <;> grind
        | _ =>
          simp [Frame.rules] at mem
          subst r
          simp [Pending, Frame.requires, Code.requires, Frame.discharges, successor, Effect.apply] at *
          all_goals grind
      | test k g n a =>
        cases n
        · simp [Frame.rules] at mem
          subst r
          simpa [Pending, Frame.requires, Frame.discharges, successor, Effect.apply] using required
        · simp [Frame.rules] at mem
          rcases mem with rfl | rfl <;>
            simp [Pending, Frame.requires, Frame.discharges, successor, Effect.apply] at * <;> grind
    exact check.imp_left (fun h => ⟨f, rest, rfl, h⟩)

def Passed (target : String) (s : State) : Prop :=
  ∃ k rest, (s.stack = .run (.shell target k) :: rest) ∨
    ∃ x xs, s.stack = .run (.gate target x xs) :: rest

def Abort (s : State) : Prop :=
  ∃ k rest, s.stack = .run (.halt k) :: rest

theorem boundary_cases {k : String} {s : State} (h : ReachesBoundary k s) :
    Passed k s ∨ Abort s := by
  obtain ⟨f, rest, equal, hf⟩ := h
  cases f with
  | test => contradiction
  | run c =>
    cases c with
    | halt l => exact .inr ⟨l, rest, equal⟩
    | gate l x xs =>
      simp [Frame.discharges] at hf
      exact .inl ⟨false, rest, .inr ⟨x, xs, hf ▸ equal⟩⟩
    | shell l b =>
      simp [Frame.discharges] at hf
      exact .inl ⟨b, rest, .inl (hf ▸ equal)⟩
    | _ => contradiction

theorem cannot_skip (target : String) (r : Nat → Run)
    (valid : ∀ i, Next (r i) (r (i+1))) (required : Pending target (r 0).current)
    (n : Nat) (done : (r n).current.stack = [])
    (success : ∀ i < n, ¬ Abort (r i).current) :
    ∃ i < n, Passed target (r i).current ∧ Step (r i).current (r (i+1)).current := by
  apply Classical.byContradiction
  intro never
  have inv : ∀ i ≤ n, Pending target (r i).current := by
    intro i
    induction i with
    | zero => exact fun _ => required
    | succ i ih =>
      intro le
      have prev := ih (by omega)
      have prop : (r i).current = (r (i+1)).current ∨ Step (r i).current (r (i+1)).current := by
        have split (s t) (h : Next s t) : s.current = t.current ∨ Step s.current t.current := by
          cases h with
          | advance h => exact .inr h
          | _ => exact .inl rfl
        exact split _ _ (valid i)
      rcases prop with same | step
      · exact same ▸ prev
      rcases obligation target step prev with seen | remaining
      · have taken := (boundary_cases seen).resolve_right (success i le)
        exact False.elim (never ⟨i, le, taken, step⟩)
      exact remaining
  have last := inv n (Nat.le_refl n)
  simp [Pending, done] at last

def Code.whenTrue (target : String) : Code → Option Code
  | .branch k _ a b => if k = target then some a else a.whenTrue target <|> b.whenTrue target
  | .seq a b => a.whenTrue target <|> b.whenTrue target
  | .loop _ _ _ a => a.whenTrue target
  | _ => none

def Workflow.mandates (w : Workflow) : Bool :=
  w.required.all fun (route, ids) =>
    let scope := if route.isEmpty then some w.code else w.code.whenTrue route
    scope.any fun body => ids.all fun k => body.ids.contains k && body.requires k

theorem Workflow.required_on_entry {w : Workflow} (ok : w.mandates)
    (route : String) (ids : List String) (request : (route, ids) ∈ w.required)
    (body : Code) (found : (if route.isEmpty then some w.code else w.code.whenTrue route) = some body)
    (k : String) (needed : k ∈ ids) (env : Env) (rest : List Frame) :
    Pending k ⟨.run body :: rest, env⟩ := by
  have inScope := List.all_eq_true.mp ok (route, ids) request
  simp only [found, Option.any] at inScope
  have req := List.all_eq_true.mp inScope k needed
  simp [Pending, Frame.requires, (Bool.and_eq_true_iff.mp req).2]

end OpenMath
