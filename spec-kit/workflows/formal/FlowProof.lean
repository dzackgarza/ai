import Control
import Author

namespace OpenMath.Flow

abbrev Scope := String → Bool
abbrev Reads := List (String × String)

def empty : Scope := fun _ => false

def add (a b : Scope) : Scope := fun k => a k || b k

def choice (id : String) : Scope := fun k => k == "steps." ++ id ++ ".output.choice"
def condition (id : String) : Scope := fun k => k == "steps." ++ id ++ ".output.condition_result"
def result (id : String) : Scope := fun k => k.startsWith ("steps." ++ id ++ ".output.")

def outputs : Code → Scope
  | .skip | .halt _ => empty
  | .gate k .. => choice k
  | .shell k _ => result k
  | .seq a b => add (outputs a) (outputs b)
  | .branch k _ a b => add (condition k) (add (outputs a) (outputs b))
  | .loop _ _ _ a => outputs a

def requested (reads : Reads) (id : String) :=
  reads.filterMap fun (k,v) => if k == id then some v else none

def permitted (scope : Scope) (keys : List String) : Bool :=
  keys.all (fun k => k.startsWith "inputs." || scope k)

def scopeOK (reads : Reads) (s : Scope) : Code → Bool
  | .skip => true
  | .gate k .. | .shell k _ | .halt k => permitted s (requested reads k)
  | .seq a b => scopeOK reads s a && scopeOK reads (add s (outputs a)) b
  | .branch k g a b =>
    permitted s (requested reads k ++ g.keys) &&
      scopeOK reads (add s (condition k)) a && scopeOK reads (add s (condition k)) b
  | .loop k g _ a =>
    permitted (add s (outputs a)) (requested reads k ++ g.keys) &&
      scopeOK reads (add s (outputs a)) a

def frameOutputs : Frame → Scope
  | .run c => outputs c
  | .test .. => empty

def frameScoped (reads : Reads) (s : Scope) : Frame → Prop
  | .run c => scopeOK reads s c
  | .test k g _ a =>
    permitted s (requested reads k ++ g.keys) ∧ scopeOK reads s a ∧ (∀ key, outputs a key → s key)

def stackScoped (reads : Reads) (s : Scope) : List Frame → Prop
  | [] => True
  | f :: rest => frameScoped reads s f ∧ stackScoped reads (add s (frameOutputs f)) rest

theorem permitted_mono {u v : Scope} (h : ∀ k, u k → v k) {keys : List String}
    (p : permitted u keys) : permitted v keys := by
  simp only [permitted, List.all_eq_true, Bool.or_eq_true] at *
  exact fun k hk => (p k hk).imp_right (h k)

theorem lift_scope {u v : Scope} (h : ∀ k, u k → v k) (a : Scope) :
    ∀ k, add u a k → add v a k := by
  simp only [add, Bool.or_eq_true]
  exact fun k hk => hk.imp_left (h k)

theorem scoped_mono {reads : Reads} {u v : Scope} (h : ∀ k, u k → v k)
    {c : Code} (ok : scopeOK reads u c) : scopeOK reads v c := by
  induction c generalizing u v with
  | skip => rfl
  | gate | halt | shell => exact permitted_mono h ok
  | seq a b ia ib =>
    simp only [scopeOK, Bool.and_eq_true] at *
    exact ⟨ia h ok.1, ib (lift_scope h _) ok.2⟩
  | branch k g a b ia ib =>
    simp only [scopeOK, Bool.and_eq_true] at *
    exact ⟨⟨permitted_mono h ok.1.1, ia (lift_scope h _) ok.1.2⟩, ib (lift_scope h _) ok.2⟩
  | loop k g n a ia =>
    simp only [scopeOK, Bool.and_eq_true] at *
    exact ⟨permitted_mono (lift_scope h _) ok.1, ia (lift_scope h _) ok.2⟩

def opened : Frame → Effect → Scope
  | .run (.seq ..), _ => empty
  | .run (.branch k _ yes no), .branch _ _ v =>
    add (condition k) (outputs (if v then no else yes))
  | f, _ => frameOutputs f

theorem add_empty (s : Scope) : add s empty = s := by
  funext k
  simp [add, empty]

theorem add_assoc (s a b : Scope) : add (add s a) b = add s (add a b) := by
  funext k
  simp [add, Bool.or_assoc]

theorem add_swap (s a b : Scope) : add s (add b a) = add s (add a b) := by
  funext k
  simp only [add, Bool.or_comm (b k) (a k)]

theorem add_absorb (s a : Scope) (h : ∀ k, a k → s k) : add s a = s := by
  funext k
  cases ha : a k
  · simp [add,ha]
  · simp [add,ha,h k ha]

theorem left_included (s a : Scope) : ∀ k, s k → add s a k := by
  simp [add]
  grind

theorem includes (s a : Scope) : ∀ k, a k → add s a k := by
  simp [add]
  grind

theorem rule_preserves {reads : Reads} {s : Scope} {f : Frame} {tail : List Frame} {r : Rule}
    (h : r ∈ f.rules) (ok : stackScoped reads s (f :: tail)) :
    stackScoped reads (add s (opened f r.1)) (r.2 ++ tail) := by
  cases f with
  | run c =>
    cases c with
    | gate k v vs =>
      simp only [Frame.rules, List.mem_map] at h
      obtain ⟨v, _, rfl⟩ := h
      exact ok.2
    | branch k g a b =>
      simp only [stackScoped, frameScoped, scopeOK, Bool.and_eq_true, frameOutputs, outputs] at ok
      simp [Frame.rules] at h
      rcases h with rfl | rfl <;>
        simp only [opened, ↓reduceIte, Bool.false_eq_true, List.cons_append, List.nil_append,
          stackScoped, frameScoped, frameOutputs]
      · constructor
        · rw [← add_assoc]
          exact scoped_mono (left_included _ _) ok.1.1.2
        · rw [add_assoc, add_assoc, add_swap (condition k) (outputs a) (outputs b)] <;> exact ok.2
      · constructor
        · rw [← add_assoc]
          exact scoped_mono (left_included _ _) ok.1.2
        · rw [add_assoc, add_assoc]
          exact ok.2
    | seq a b =>
      simp [Frame.rules] at h
      subst r
      simpa [stackScoped, frameScoped, frameOutputs, opened, scopeOK, outputs, add_empty,
        add_assoc, and_assoc] using ok
    | loop k g n a =>
      simp [Frame.rules] at h
      subst r
      simp only [stackScoped, frameScoped, scopeOK, Bool.and_eq_true, frameOutputs, outputs] at ok
      simp only [opened, frameOutputs, outputs, List.cons_append, List.nil_append, stackScoped,
        frameScoped, add_empty, add_absorb _ _ (includes s (outputs a))]
      exact ⟨ok.1.2, ⟨ok.1.1, ok.1.2, includes _ _⟩, ok.2⟩
    | _ =>
      simp [Frame.rules] at h
      subst r
      exact ok.2
  | test k g n a =>
    simp only [stackScoped, frameScoped, frameOutputs, add_empty] at ok
    cases n
    · simp [Frame.rules] at h
      subst r
      simpa [opened, frameOutputs, add_empty] using ok.2
    · simp [Frame.rules] at h
      rcases h with rfl | rfl
      · simp only [opened, frameOutputs, List.cons_append, List.nil_append, stackScoped,
          frameScoped, add_empty, add_absorb _ _ ok.1.2.2]
        exact ⟨ok.1.2.1, ok.1, ok.2⟩
      · simpa [opened, frameOutputs, add_empty] using ok.2

def checked (code : Code) (reads : Reads := []) : Bool :=
  decide code.ids.Nodup && reads.all (fun (k,_) => code.ids.contains k) && scopeOK reads empty code

theorem distinct_sites {code : Code} {reads : Reads} (checkedCode : checked code reads)
    {i j : Nat} (hi : i < code.ids.length) (hj : j < code.ids.length)
    (same : code.ids[i] = code.ids[j]) : i = j := by
  have noDuplicates : code.ids.Nodup :=
    of_decide_eq_true (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp checkedCode).1).1
  have disjoint := List.pairwise_iff_getElem.mp noDuplicates
  rcases Nat.lt_trichotomy i j with lt|eq|gt
  · exact False.elim (disjoint i j hi hj lt same)
  · exact eq
  · exact False.elim (disjoint j i hj hi gt same.symm)

end OpenMath.Flow

namespace OpenMath

def checkReads (code : Code) (reads : Flow.Reads) : Except String Unit := do
  unless Flow.checked code reads do
    throw "duplicate, unknown or forward step reference outside a containing loop"

def checkFlow (graphs : List (String × Code)) : Except String Unit := do
  for (name, code) in graphs do
    (checkReads code []).mapError fun e => s!"{name}: {e}"

end OpenMath

namespace OpenMath

def Instruction.templates : Instruction → List String
  | .gate _ g => [g.brief.message]
  | .shell _ s => s.run :: s.env.map Prod.snd
  | .halt _ diag _ _ _ env => diag :: env.map Prod.snd
  | _ => []

def Instruction.references (node : Instruction) : List String :=
  node.templates.flatMap fun text =>
    ((text.splitOn "{{").drop 1).map fun chunk =>
      match chunk.splitOn "}}" with
      | key :: _ :: _ => key.trimAscii.toString
      | _ => ""

def Workflow.reads (w : Workflow) : Flow.Reads :=
  w.nodes.flatMap fun n =>
    (n.references.filter (·.startsWith "steps.")).map fun key => (n.id, key)

def checkWorkflowFlow (w : Workflow) : Except String Unit := do
  let names := w.inputs.map Input.key
  let sources := w.nodes.map fun n => (n.id,n)
  unless names.Nodup do throw s!"{w.id}: duplicate workflow input"
  for n in w.nodes do
    let guards := match n with
      | .branch _ g .. | .loop _ g .. => g.tree.keys
      | _ => []
    for key in n.references ++ guards do
      let bad := s!"{w.id}/{n.id}: invalid reference {key}"
      match key.splitOn "." with
      | ["inputs", name] => unless name ∈ names do throw bad
      | ["context", "run_id"] => pure ()
      | "steps" :: src :: "output" :: path =>
        match sources.lookup src, path with
        | some (.gate ..), ["choice"] => pure ()
        | some (.branch ..), ["condition_result"] => pure ()
        | some (.shell _ s), "data" :: k :: more =>
          unless s.json && (k :: more).all (!·.isEmpty) do throw bad
        | _, _ => throw bad
      | _ => throw bad
  (checkReads w.code w.reads).mapError fun e => s!"{w.id}: {e}"

end OpenMath

namespace OpenMath.Flow

def currentReads (reads : Reads) : Frame → List String
  | .run (.branch k g ..) | .test k g .. => requested reads k ++ g.keys
  | .run (.gate k ..) | .run (.shell k _) | .run (.halt k) => requested reads k
  | _ => []

def writes : Frame → Scope
  | .run (.gate k ..) => choice k
  | .run (.branch k ..) => condition k
  | .run (.shell k _) => result k
  | .run (.halt _) => fun key => key == "$failed"
  | _ => empty

inductive Frontier (code : Code) : State → Scope → Prop where
  | begin (env) : Frontier code ⟨[.run code],env⟩ empty
  | move {f rest env s} (before : Frontier code ⟨f :: rest,env⟩ s)
      (r : Rule) (out : Env) (h : r ∈ f.rules) (enabled : r.1.enabled env)
      : Frontier code (successor r rest env out) (add s (opened f r.1))

theorem checked_frontier {code : Code} {reads : Reads} (ok : checked code reads)
    {state : State} {s : Scope} (reachable : Frontier code state s) :
    stackScoped reads s state.stack := by
  induction reachable with
  | begin => exact ⟨(Bool.and_eq_true_iff.mp ok).2, trivial⟩
  | move before r out h _ ih =>
    have valid := rule_preserves h ih
    simp only [successor]
    split
    · exact trivial
    · exact valid

theorem current_change (u v : Run) (step : Next u v ∨ u = v) :
    u.current = v.current ∨ Step u.current v.current := by
  rcases step with next|rfl
  · cases next with
    | advance h => exact .inr h
    | _ => exact .inl rfl
  · exact .inl rfl

theorem trace_frontier {code : Code} {r : Nat → Run} {env : Env}
    (initial : (r 0).current = ⟨[.run code],env⟩) (valid : TLA.StutteringNext r)
    (n : Nat) : ∃ s, Frontier code (r n).current s := by
  induction n with
  | zero => exact ⟨empty, by rw [initial]; exact .begin env⟩
  | succ n ih =>
    obtain ⟨s, reach⟩ := ih
    have step := current_change _ _ (valid n)
    rcases step with same | adv
    · exact ⟨s,same ▸ reach⟩
    have extend (a b : State) (front : Frontier code a s) (act : Step a b) :
        ∃ u, Frontier code b u := by
      cases act with
      | take f rest e out rule h ok => exact ⟨_,.move front rule out h ok⟩
    exact extend _ _ reach adv

theorem checked_reads {code : Code} {reads : Reads} (ok : checked code reads)
    {r : Nat → Run} {env : Env} (initial : (r 0).current = ⟨[.run code],env⟩)
    (valid : TLA.StutteringNext r) {n : Nat} {f : Frame} {tail : List Frame}
    (head : (r n).current.stack = f :: tail) :
    ∃ s, Frontier code (r n).current s ∧ ∀ key ∈ currentReads reads f,
      key.startsWith "inputs." ∨ s key := by
  obtain ⟨s,front⟩ := trace_frontier initial valid n
  have safe := checked_frontier ok front
  rw [head] at safe
  refine ⟨s,front,?_⟩
  have scopedHead := safe.1
  have allowed : permitted s (currentReads reads f) := by
    cases f with
    | test => exact scopedHead.1
    | run c =>
      cases c with
      | branch =>
        simp only [frameScoped, scopeOK, Bool.and_eq_true] at scopedHead
        exact scopedHead.1.1
      | skip | seq | loop => exact List.all_nil
      | _ => exact scopedHead
  exact fun key mem => Bool.or_eq_true_iff.mp (List.all_eq_true.mp allowed key mem)

theorem change_requires_writer {s t : State} (step : Step s t)
    {key : String} (changed : s.env key ≠ t.env key) :
    ∃ f rest, s.stack = f :: rest ∧ writes f key := by
  cases step with
  | take f rest env out r mem _ =>
    refine ⟨f,rest,rfl,?_⟩
    cases f with
    | run c =>
      cases c with
      | gate k v vs =>
        simp only [Frame.rules, List.mem_map] at mem
        obtain ⟨x, _, rfl⟩ := mem
        simp [successor, Effect.apply, writes, choice] at changed ⊢
        grind
      | branch k g a b =>
        simp [Frame.rules] at mem
        rcases mem with rfl|rfl <;>
          simp [successor, Effect.apply, writes, condition] at changed ⊢ <;> grind
      | _ =>
        simp [Frame.rules] at mem
        subst r
        simp [successor, Effect.apply, writes, result] at changed ⊢
        all_goals grind
    | test k g n a =>
      cases n
      · simp [Frame.rules] at mem
        subst r
        simp [successor, Effect.apply] at changed
      · simp [Frame.rules] at mem
        rcases mem with rfl|rfl <;> simp [successor, Effect.apply] at changed

theorem last_writer {r : Nat → Run} (valid : TLA.StutteringNext r)
    {key : String} {n : Nat} (changed : (r n).current.env key ≠ (r 0).current.env key) :
    ∃ i < n, Step (r i).current (r (i+1)).current ∧
      (∃ f rest, (r i).current.stack = f :: rest ∧ writes f key) ∧
      ∀ j, i < j → j ≤ n → (r j).current.env key = (r n).current.env key := by
  induction n with
  | zero => exact False.elim (changed rfl)
  | succ n ih =>
    by_cases same : (r n).current.env key = (r (n+1)).current.env key
    · obtain ⟨i,lt,step,wrote,stable⟩ := ih (same.symm ▸ changed)
      refine ⟨i,by omega,step,wrote,?_⟩
      intro j lo hi
      by_cases eq : j = n+1
      · rw [eq]
      · exact (stable j lo (by omega)).trans same
    · have step := (current_change _ _ (valid n)).resolve_left fun eq => same (eq ▸ rfl)
      refine ⟨n,Nat.lt_succ_self n,step,change_requires_writer step same,?_⟩
      intro j lo hi
      rw [show j = n+1 by omega]

theorem read_provenance {r : Nat → Run} (valid : TLA.StutteringNext r)
    {key : String} (unset : (r 0).current.env key = "") (n : Nat) :
    (r n).current.env key = "" ∨
      ∃ i < n, Step (r i).current (r (i+1)).current ∧
        (∃ f rest, (r i).current.stack = f :: rest ∧ writes f key) ∧
        ∀ j, i < j → j ≤ n → (r j).current.env key = (r n).current.env key := by
  by_cases h : (r n).current.env key = (r 0).current.env key
  · exact .inl (h.trans unset)
  · exact .inr (last_writer valid h)

end OpenMath.Flow
