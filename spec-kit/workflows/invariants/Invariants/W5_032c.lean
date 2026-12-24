import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private def Keyed (items : List (String × Json)) : Prop :=
  ∀ pair ∈ items, pair.1 = text (get pair.2 "key")

private theorem upsert_keyed {items : List (String × Json)} {key : String} {value : Json}
    (keyed : Keyed items) (found : key = text (get value "key")) :
    Keyed (upsert items key value) := by
  intro pair member
  unfold upsert at member
  split at member
  · simp only [List.mem_map] at member
    obtain ⟨old, inside, rfl⟩ := member
    split
    · exact found
    · exact keyed old inside
  · simp only [List.mem_append, List.mem_singleton] at member
    rcases member with old | rfl
    · exact keyed pair old
    · exact found

private theorem place_keyed (order : OpenMath.Decide.Ordering) (need : Json)
    (keyed : Keyed order.needs) : Keyed (place order need).needs := by
  unfold place
  exact upsert_keyed (key := text (get need "key")) (value := need) keyed rfl

private theorem place_mem (order : OpenMath.Decide.Ordering) (need : Json) (name : String) :
    name ∈ (place order need).needs.map Prod.fst ↔
      name ∈ order.needs.map Prod.fst ∨ name = text (get need "key") := by
  unfold place
  exact Facts.key_upsert order.needs (text (get need "key")) need name

private theorem laneFold_keyed (lanes : List Json) (detail : String)
    (order : OpenMath.Decide.Ordering) (keyed : Keyed order.needs) :
    Keyed (lanes.foldl (fun order lane => place order (waiting lane "order" detail)) order).needs := by
  induction lanes generalizing order with
  | nil => exact keyed
  | cons lane rest ih =>
    simp only [List.foldl_cons]
    exact ih _ (place_keyed order (waiting lane "order" detail) keyed)

private theorem laneFold_keep (lanes : List Json) (detail : String)
    (order : OpenMath.Decide.Ordering) (name : String)
    (inside : name ∈ order.needs.map Prod.fst) :
    name ∈ (lanes.foldl (fun order lane => place order (waiting lane "order" detail)) order).needs.map Prod.fst := by
  induction lanes generalizing order with
  | nil => exact inside
  | cons lane rest ih =>
    simp only [List.foldl_cons]
    apply ih
    exact (place_mem order (waiting lane "order" detail) name).mpr (.inl inside)

private theorem laneFold_added (lanes : List Json) (detail : String)
    (order : OpenMath.Decide.Ordering) {lane : Json} (member : lane ∈ lanes) :
    text (get lane "key") ∈
      (lanes.foldl (fun order lane => place order (waiting lane "order" detail)) order).needs.map Prod.fst := by
  induction lanes generalizing order with
  | nil => cases member
  | cons head rest ih =>
    simp only [List.foldl_cons]
    rcases List.mem_cons.mp member with same | tail
    · subst lane
      apply laneFold_keep rest detail (place order (waiting head "order" detail))
      rw [place_mem]
      right
      rw [Facts.key_waiting]
    · exact ih (place order (waiting head "order" detail)) tail

private def assignStep (observed : Json) (expected : List (String × String))
    (state : List (String × Json) × List String) (need : Json) :
    List (String × Json) × List String :=
  let (decision, acted) := settle observed expected state.2 need
  (upsert state.1 (text (get need "key")) decision,
    if acted then state.2 ++ [text (get need "repository")] else state.2)

private theorem assignStep_keeps (observed : Json) (expected : List (String × String))
    (state : List (String × Json) × List String) (need : Json) (name : String)
    (inside : name ∈ state.1.map Prod.fst) :
    name ∈ (assignStep observed expected state need).1.map Prod.fst := by
  unfold assignStep
  change name ∈ (upsert state.1 (text (get need "key"))
    (settle observed expected state.2 need).1).map Prod.fst
  exact (Facts.key_upsert state.1 (text (get need "key"))
    (settle observed expected state.2 need).1 name).mpr (.inl inside)

private theorem assignStep_adds (observed : Json) (expected : List (String × String))
    (state : List (String × Json) × List String) (need : Json) :
    text (get need "key") ∈ (assignStep observed expected state need).1.map Prod.fst := by
  unfold assignStep
  change text (get need "key") ∈ (upsert state.1 (text (get need "key"))
    (settle observed expected state.2 need).1).map Prod.fst
  exact (Facts.key_upsert state.1 (text (get need "key"))
    (settle observed expected state.2 need).1 (text (get need "key"))).mpr (.inr rfl)

private theorem assign_mem (needs : List Json) (observed : Json)
    (expected : List (String × String)) {need : Json} (member : need ∈ needs) :
    text (get need "key") ∈ (assign needs observed expected).map Prod.fst := by
  have keep : ∀ (rest : List Json) (state : List (String × Json) × List String) (name : String),
      name ∈ state.1.map Prod.fst →
      name ∈ (rest.foldl (assignStep observed expected) state).1.map Prod.fst := by
    intro rest
    induction rest with
    | nil => intro state name inside; exact inside
    | cons head tail ih =>
      intro state name inside
      rw [List.foldl_cons]
      apply ih
      exact assignStep_keeps observed expected state head name inside
  have added : ∀ (rest : List Json) (state : List (String × Json) × List String),
      need ∈ rest → text (get need "key") ∈
        (rest.foldl (assignStep observed expected) state).1.map Prod.fst := by
    intro rest
    induction rest with
    | nil => intro state absent; cases absent
    | cons head tail ih =>
      intro state inside
      rw [List.foldl_cons]
      rcases List.mem_cons.mp inside with same | tailin
      · subst need
        exact keep tail (assignStep observed expected state head)
          (text (get head "key")) (assignStep_adds observed expected state head)
      · exact ih (assignStep observed expected state head) tailin
  have result := added needs ([], []) member
  change text (get need "key") ∈ ((needs.foldl (assignStep observed expected) ([], [])).1.map Prod.fst)
  exact result



private theorem record_place_keyed (order : OpenMath.Decide.Ordering) (need : Json)
    (expected : List (String × String)) (keyed : Keyed order.needs) :
    Keyed ({ place order need with expected := expected }.needs) := by
  exact place_keyed order need keyed

private def orderTail (observed : Json) (name : String) (order : OpenMath.Decide.Ordering)
    (operation : Option Json) (lanes : List Json) (repository answers attempts : Json)
    (cycle : String) (pending : Json) (queues : List Json) : OpenMath.Decide.Ordering :=
  match operation with
  | none => order
  | some found =>
    let (order, operation) := if has found "claim" then
        let action := producer found lanes repository answers attempts cycle
        ({ place order (waiting found "prerequisite" (shown (get action "key"))) with
            dependencies := orderRepository.upsertText order.dependencies (text (get found "key"))
              (text (get action "key")) },
          action)
      else (order, found)
    let prior := get (get observed "recurring") (text (get operation "key"))
    let operation := if truthy prior && !truthy pending && queues.isEmpty
        && (get operation "kind" == .str "recover" || get operation "kind" == .str "work")
        && (entries prior).all (fun (field, value) => value == get operation field) then
        reconciliation (Json.mkObj (subject operation))
          ("Repeated failure at this same occurrence. Have the engineering owner repair the failing mechanism, then check the original operation. "
            ++ text (get operation "work"))
      else operation
    { place order operation with
        expected := orderRepository.upsertText order.expected name (text (get operation "key")) }

private theorem orderTail_keyed (observed : Json) (name : String)
    (order : OpenMath.Decide.Ordering) (operation : Option Json) (lanes : List Json)
    (repository answers attempts : Json) (cycle : String) (pending : Json) (queues : List Json)
    (keyed : Keyed order.needs) :
    Keyed (orderTail observed name order operation lanes repository answers attempts cycle
      pending queues).needs := by
  unfold orderTail
  cases operation with
  | none => exact keyed
  | some found =>
    by_cases claim : has found "claim" = true
    · simp only [claim, ite_true]
      apply record_place_keyed
      exact place_keyed order (waiting found "prerequisite"
        (shown (get (producer found lanes repository answers attempts cycle) "key"))) keyed
    · simp only [claim]
      apply record_place_keyed
      exact keyed

private theorem record_place_keep (order : OpenMath.Decide.Ordering) (need : Json)
    (expected : List (String × String)) (name : String)
    (inside : name ∈ order.needs.map Prod.fst) :
    name ∈ ({ place order need with expected := expected }.needs.map Prod.fst) := by
  exact (place_mem order need name).mpr (.inl inside)

private theorem orderTail_keep (observed : Json) (name : String)
    (order : OpenMath.Decide.Ordering) (operation : Option Json) (lanes : List Json)
    (repository answers attempts : Json) (cycle : String) (pending : Json) (queues : List Json)
    {key : String} (inside : key ∈ order.needs.map Prod.fst) :
    key ∈ (orderTail observed name order operation lanes repository answers attempts cycle
      pending queues).needs.map Prod.fst := by
  unfold orderTail
  cases operation with
  | none => exact inside
  | some found =>
    by_cases claim : has found "claim" = true
    · simp only [claim, ite_true]
      apply record_place_keep
      apply (place_mem order (waiting found "prerequisite"
        (shown (get (producer found lanes repository answers attempts cycle) "key"))) key).mpr
      exact .inl inside
    · simp only [claim]
      apply record_place_keep
      exact inside

private theorem orderRepository_spec (observed answers attempts : Json) (run : System.FilePath)
    (maintained chosen : Bool) (order : OpenMath.Decide.Ordering) (name : String) (repository : Json)
    (keyed : Keyed order.needs) :
    let out := orderRepository observed answers attempts run maintained chosen order name repository
    Keyed out.needs ∧
      (∀ {key}, key ∈ order.needs.map Prod.fst → key ∈ out.needs.map Prod.fst) ∧
      (∀ {lane}, lane ∈ rows (get observed "lanes") → get lane "repository" = .str name →
        text (get lane "key") ∈ out.needs.map Prod.fst) := by
  unfold orderRepository
  split
  · refine ⟨?_, ?_, ?_⟩
    · apply place_keyed
      exact laneFold_keyed _ _ _ keyed
    · intro key inside
      rw [place_mem]
      left
      exact laneFold_keep _ _ _ key inside
    · intro lane inRows repoEq
      rw [place_mem]
      left
      apply laneFold_added _ _ _
      rw [List.mem_filter]
      exact ⟨inRows, Wire.same_text.mpr repoEq⟩
  · refine ⟨?_, ?_, ?_⟩
    · exact orderTail_keyed _ _ _ _ _ _ _ _ _ _ _ (laneFold_keyed _ _ _ keyed)
    · intro key inside
      exact orderTail_keep _ _ _ _ _ _ _ _ _ _ _
        (laneFold_keep _ _ _ key inside)
    · intro lane inRows repoEq
      apply orderTail_keep _ _ _ _ _ _ _ _ _ _ _
      apply laneFold_added _ _ _
      rw [List.mem_filter]
      exact ⟨inRows, Wire.same_text.mpr repoEq⟩


private def repoStep (observed answers attempts : Json) (run : System.FilePath)
    (maintenance : Option Json) (order : OpenMath.Decide.Ordering)
    (entry : String × Json) : OpenMath.Decide.Ordering :=
  let chosen := maintenance.any fun need => get need "repository" == Json.str entry.1
  orderRepository observed answers attempts run maintenance.isSome chosen order entry.1 entry.2

private theorem repoStep_keyed (observed answers attempts : Json) (run : System.FilePath)
    (maintenance : Option Json) (order : OpenMath.Decide.Ordering) (entry : String × Json)
    (keyed : Keyed order.needs) :
    Keyed (repoStep observed answers attempts run maintenance order entry).needs := by
  unfold repoStep
  exact (orderRepository_spec observed answers attempts run maintenance.isSome
    (maintenance.any fun need => get need "repository" == Json.str entry.1)
    order entry.1 entry.2 keyed).1

private theorem repoStep_keep (observed answers attempts : Json) (run : System.FilePath)
    (maintenance : Option Json) (order : OpenMath.Decide.Ordering) (entry : String × Json)
    (keyed : Keyed order.needs) {key : String} (inside : key ∈ order.needs.map Prod.fst) :
    key ∈ (repoStep observed answers attempts run maintenance order entry).needs.map Prod.fst := by
  unfold repoStep
  exact (orderRepository_spec observed answers attempts run maintenance.isSome
    (maintenance.any fun need => get need "repository" == Json.str entry.1)
    order entry.1 entry.2 keyed).2.1 inside

private theorem repoStep_lane (observed answers attempts : Json) (run : System.FilePath)
    (maintenance : Option Json) (order : OpenMath.Decide.Ordering) (entry : String × Json)
    (keyed : Keyed order.needs) {lane : Json}
    (hLane : lane ∈ rows (get observed "lanes"))
    (hRepo : get lane "repository" = .str entry.1) :
    text (get lane "key") ∈
      (repoStep observed answers attempts run maintenance order entry).needs.map Prod.fst := by
  unfold repoStep
  exact (orderRepository_spec observed answers attempts run maintenance.isSome
    (maintenance.any fun need => get need "repository" == Json.str entry.1)
    order entry.1 entry.2 keyed).2.2 hLane hRepo

private theorem repoFold_spec (input : List (String × Json)) (observed answers attempts : Json)
    (run : System.FilePath) (maintenance : Option Json) (order : OpenMath.Decide.Ordering)
    (keyed : Keyed order.needs) :
    let out := input.foldl (repoStep observed answers attempts run maintenance) order
    Keyed out.needs ∧
      (∀ {key}, key ∈ order.needs.map Prod.fst → key ∈ out.needs.map Prod.fst) ∧
      (∀ {name repository lane}, (name, repository) ∈ input →
        lane ∈ rows (get observed "lanes") → get lane "repository" = .str name →
          text (get lane "key") ∈ out.needs.map Prod.fst) := by
  induction input generalizing order with
  | nil =>
    refine ⟨keyed, ?_, ?_⟩
    · intro key inside
      exact inside
    · intro name repository lane member
      cases member
  | cons head rest ih =>
    rcases head with ⟨hname, hrepo⟩
    rw [List.foldl_cons]
    have keyed1 : Keyed (repoStep observed answers attempts run maintenance order (hname, hrepo)).needs :=
      repoStep_keyed observed answers attempts run maintenance order (hname, hrepo) keyed
    have hrest := ih (order := repoStep observed answers attempts run maintenance order (hname, hrepo)) keyed1
    refine ⟨hrest.1, ?_, ?_⟩
    · intro key inside
      exact hrest.2.1 (repoStep_keep observed answers attempts run maintenance order (hname, hrepo) keyed inside)
    · intro name repository lane member hLane hRepo
      rcases List.mem_cons.mp member with same | tail
      · simp only [Prod.mk.injEq] at same
        rcases same with ⟨rfl, rfl⟩
        apply hrest.2.1
        exact repoStep_lane observed answers attempts run maintenance order (name, repository)
          keyed hLane hRepo
      · exact hrest.2.2 tail hLane hRepo


private def maintenanceOrder (maintenance : Option Json) (order : OpenMath.Decide.Ordering) :
    OpenMath.Decide.Ordering :=
  match maintenance with
  | none => order
  | some need =>
    let name := text (get need "repository")
    { place order need with
        expected := if order.expected.any (·.1 == name) then order.expected
          else order.expected ++ [(name, "maintenance")] }

private theorem maintenanceOrder_keyed (maintenance : Option Json) (order : OpenMath.Decide.Ordering)
    (keyed : Keyed order.needs) : Keyed (maintenanceOrder maintenance order).needs := by
  unfold maintenanceOrder
  cases maintenance with
  | none => exact keyed
  | some need => exact record_place_keyed order need _ keyed

private theorem maintenanceOrder_keep (maintenance : Option Json) (order : OpenMath.Decide.Ordering)
    {key : String} (inside : key ∈ order.needs.map Prod.fst) :
    key ∈ (maintenanceOrder maintenance order).needs.map Prod.fst := by
  unfold maintenanceOrder
  cases maintenance with
  | none => exact inside
  | some need => exact record_place_keep order need _ key inside

private theorem assign_of_keyed (needs : List (String × Json)) (observed : Json)
    (expected : List (String × String)) (keyed : Keyed needs) {key : String}
    (inside : key ∈ needs.map Prod.fst) :
    key ∈ (assign (needs.map Prod.snd) observed expected).map Prod.fst := by
  simp only [List.mem_map] at inside
  obtain ⟨pair, pairIn, pairKey⟩ := inside
  have keyNeed : pair.2 ∈ needs.map Prod.snd := List.mem_map.mpr ⟨pair, pairIn, rfl⟩
  have assigned := assign_mem (needs.map Prod.snd) observed expected keyNeed
  have eq : text (get pair.2 "key") = key := by
    calc text (get pair.2 "key") = pair.1 := (keyed pair pairIn).symm
      _ = key := pairKey
  simpa [eq] using assigned

private theorem supervised_mem (stopped : List Json) (decisions : List (String × Json))
    {key : String} (inside : key ∈ decisions.map Prod.fst) :
    key ∈ (supervised stopped decisions).map Prod.fst := by
  unfold supervised
  split
  · exact inside
  · rw [List.map_append, List.mem_append]
    by_cases same : key = Cycle.supervision
    · right
      simp [same]
    · left
      simp only [List.mem_map]
      obtain ⟨pair, pairIn, pairKey⟩ := List.mem_map.mp inside
      refine ⟨pair, ?_, pairKey⟩
      rw [List.mem_filter]
      refine ⟨pairIn, ?_⟩
      simp [pairKey, same]

private def depStep (decisions : List (String × Json)) : String × String → List (String × Json)
  | (consumer, key) =>
    let action := (decisions.lookup key).getD .null
    let detail := if truthy (get (get action "wait") "evidence") then shown (get (get action "wait") "evidence")
      else "requires its own confirmed result"
    decisions.map fun (name, decision) =>
      if name == consumer then
        (name, decision.setObjVal! "wait" ((get decision "wait").setObjVal! "evidence"
          (.str s!"producer {key}: {shown (get action "kind")}, {detail}")))
      else (name, decision)

private theorem depStep_mem (decisions : List (String × Json)) (pair : String × String)
    {wanted : String} (inside : wanted ∈ decisions.map Prod.fst) :
    wanted ∈ (depStep decisions pair).map Prod.fst := by
  obtain ⟨consumer, key⟩ := pair
  unfold depStep
  dsimp only
  rw [List.map_map]
  obtain ⟨item, itemIn, itemKey⟩ := List.mem_map.mp inside
  apply List.mem_map.mpr
  refine ⟨item, itemIn, ?_⟩
  rcases item with ⟨name, decision⟩
  dsimp only [Function.comp_apply, Prod.fst] at itemKey ⊢
  split <;> simpa using itemKey

private theorem depFold_mem (dependencies : List (String × String))
    (decisions : List (String × Json)) {wanted : String}
    (inside : wanted ∈ decisions.map Prod.fst) :
    wanted ∈ (dependencies.foldl depStep decisions).map Prod.fst := by
  induction dependencies generalizing decisions with
  | nil => exact inside
  | cons pair rest ih =>
    rw [List.foldl_cons]
    exact ih (depStep decisions pair) (depStep_mem decisions pair inside)

private theorem lookup_of_mem {key : String} {items : List (String × Json)}
    (inside : key ∈ items.map Prod.fst) :
    (items.lookup key).isSome = true := by
  induction items with
  | nil => cases inside
  | cons pair rest ih =>
    rcases pair with ⟨head, value⟩
    simp only [List.map_cons, List.mem_cons] at inside
    rcases inside with same | tail
    · subst same
      simp [List.lookup]
    · simp only [List.lookup]
      by_cases eq : (key == head) = true
      · simp only [eq]
        rfl
      · simp only [eq]
        exact ih tail


theorem W5_032c : Goals.W5_032c := by
  intro observed answers attempts run name repository lane hEntry hLane hRepo
  have inside : text (get lane "key") ∈
      (orderedDecisions observed answers attempts run).map Prod.fst := by
    unfold orderedDecisions
    let maintenance := maintenanceNeed observed answers
    let order0 := (entries (get observed "repositories")).foldl
      (repoStep observed answers attempts run maintenance) {}
    let order1 := match maintenance with
      | none => order0
      | some need =>
        let name := text (get need "repository")
        { place order0 need with
            expected := if order0.expected.any (·.1 == name) then order0.expected
              else order0.expected ++ [(name, "maintenance")] }
    let assigned := assign (order1.needs.map Prod.snd) observed order1.expected
    let decisions := supervised ((rows (get observed "monitor")).filter (!Cycle.reserved assigned ·)) assigned
    change text (get lane "key") ∈
      (order1.dependencies.foldl (fun decisions (consumer, key) =>
        let action := (decisions.lookup key).getD .null
        let detail := if truthy (get (get action "wait") "evidence") then shown (get (get action "wait") "evidence")
          else "requires its own confirmed result"
        decisions.map fun (name, decision) =>
          if name == consumer then
            (name, decision.setObjVal! "wait" ((get decision "wait").setObjVal! "evidence"
              (.str s!"producer {key}: {shown (get action "kind")}, {detail}")))
          else (name, decision)) decisions).map Prod.fst
    have hfold := repoFold_spec (entries (get observed "repositories")) observed answers attempts
      run maintenance {} (by intro pair member; cases member)
    have keyed0 : Keyed order0.needs := hfold.1
    have lane0 : text (get lane "key") ∈ order0.needs.map Prod.fst := by
      exact hfold.2.2 hEntry hLane hRepo
    have keyed1 : Keyed order1.needs := maintenanceOrder_keyed maintenance order0 keyed0
    have lane1 : text (get lane "key") ∈ order1.needs.map Prod.fst :=
      maintenanceOrder_keep maintenance order0 lane0
    have laneAssigned : text (get lane "key") ∈ assigned.map Prod.fst :=
      assign_of_keyed order1.needs observed order1.expected keyed1 lane1
    have laneDecisions : text (get lane "key") ∈ decisions.map Prod.fst :=
      supervised_mem ((rows (get observed "monitor")).filter (!Cycle.reserved assigned ·))
        assigned laneAssigned
    exact depFold_mem order1.dependencies decisions laneDecisions
  exact lookup_of_mem inside

end OpenMath.Invariants
