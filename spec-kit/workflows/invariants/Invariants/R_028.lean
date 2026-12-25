import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private def fits (name : String) (lane : Json) : Prop :=
  Wire.get lane "repository" = .str name ∧ ∀ held, lane = .obj held → held.WF

private theorem merges {name : String} {lane : Json} (fit : fits name lane) (new : List (String × Json))
    (other : new.reverse.lookup "repository" = none) : fits name (merge lane new) := by
  obtain ⟨named, whole⟩ := fit
  cases lane with
  | obj held =>
    obtain ⟨after, sound, same, read⟩ := Facts.merged new held (whole _ rfl)
    rw [same]
    exact ⟨(read _).trans (by rw [other]; exact named), fun _ e => by cases e; exact sound⟩
  | _ => cases named

private theorem makes {name : String} {fields : List (String × Json)} (distinct : (fields.map Prod.fst).Nodup)
    (member : ("repository", .str name) ∈ fields) : fits name (Json.mkObj fields) :=
  ⟨Facts.get_mkObj distinct member, fun _ e => by cases e; exact .ofList⟩

private theorem reconciles {name : String} {need : Json} (fit : fits name need) (reason : String) :
    fits name (reconciliation need reason) := merges fit _ rfl

private theorem subjects {name : String} {need : Json} (fit : Wire.get need "repository" = .str name) :
    ("repository", Json.str name) ∈ subject need := by
  refine List.mem_filterMap.mpr ⟨"repository", by simp [identifiers], ?_⟩
  cases found : need.getObjVal? "repository" with
  | ok value => simp [Wire.get, found, Except.toOption] at fit; simp [Except.toOption, fit]
  | error _ => simp [Wire.get, found, Except.toOption] at fit

private theorem waits {name : String} {need : Json} (fit : Wire.get need "repository" = .str name) (kind detail : String) :
    fits name (waiting need kind detail) := by
  refine makes ?_ (List.mem_append_left _ (subjects fit))
  rw [List.map_append, List.nodup_append]
  refine ⟨Facts.subject_distinct need, by simp, ?_⟩
  intro field member other last same
  obtain ⟨pair, inside, rfl⟩ := List.mem_map.mp member
  have listed := subject_identifiers inside
  simp at last
  rcases last with rfl | rfl <;> rw [same] at listed <;> simp [identifiers] at listed

private theorem lanes_keep {name : String} {lane : Json} (fit : fits name lane) (answers repository : Json) (cycle : String)
    (free : Bool) : fits name (laneNeed lane answers repository cycle free) := by
  unfold laneNeed; dsimp only
  have kept : fits name (Json.mkObj [("key", .str (text (Wire.get lane "key"))),
      ("repository", Wire.get lane "repository"), ("checkout", Wire.get lane "checkout"), ("run_id", Wire.get lane "run_id"),
      ("state", Wire.get lane "state"), ("updated", Wire.get lane "updated"), ("work_unit", Wire.get lane "work_unit"),
      ("holder", Wire.get lane "holder"), ("step", Wire.get lane "step")]) := makes (by simp) (by simp [fit.1])
  generalize Json.mkObj [("key", _), ("repository", _), ("checkout", _), ("run_id", _), ("state", _), ("updated", _),
    ("work_unit", _), ("holder", _), ("step", _)] = need at kept ⊢
  repeat' split
  all_goals first
    | exact merges kept _ rfl
    | exact reconciles kept _
    | exact merges (merges kept _ rfl) _ rfl

private theorem repository_keeps {name : String} {repository answers : Json} {run : System.FilePath} {order : Nat}
    {need : Json} (found : repositoryNeed name repository answers run order = some need) : fits name need := by
  unfold repositoryNeed at found; dsimp only at found
  revert found
  generalize same : Json.mkObj [("key", _), ("work_unit", _), ("holder", _), ("repository", _), ("checkout", _), ("run_id", _),
    ("state", _), ("order", _)] = base
  have kept : fits name base := same ▸ makes (by simp) (by simp)
  intro found
  repeat' split at found
  all_goals first
    | (cases found; done)
    | (cases found; first | exact merges kept _ rfl | exact reconciles kept _)

private theorem produces {name : String} {need : Json} {lanes : List Json} (fit : fits name need)
    (all : ∀ lane ∈ lanes, fits name lane) (repository answers attempts : Json) (cycle : String) :
    fits name (producer need lanes repository answers attempts cycle) := by
  unfold producer; dsimp only
  generalize same : Json.mkObj [("key", _), ("repository", _), ("checkout", _), ("state", _), ("work_unit", _),
    ("holder", _)] = base
  have kept : fits name base := same ▸ makes (by simp) (by simp [fit.1, shown])
  repeat' split
  all_goals first
    | exact merges kept _ rfl
    | exact reconciles kept _
    | (rename_i helpers _ _ _
       exact lanes_keep (all _ (List.mem_filter.1 (by rw [helpers]; exact List.mem_cons_self ..)).1) _ _ _ _)

private theorem loops {α β : Type} (P : β → Prop) (body : α → β → Except String (ForInStep β)) {items : List α} {start last : β}
    (first : P start) (step : ∀ item ∈ items, ∀ held, P held → ∀ next, body item held = .ok next → P next.value)
    (done : forIn items start body = .ok last) : P last := by
  induction items generalizing start with
  | nil => simp only [List.forIn_nil, pure, Except.pure] at done; cases done; exact first
  | cons item rest again =>
    simp only [List.forIn_cons, bind, Except.bind] at done
    cases made : body item start with
    | error _ => simp [made] at done
    | ok next =>
      have kept := step item (by simp) start first next made
      simp only [made] at done
      cases next with
      | done value => simp only [pure, Except.pure] at done; cases done; exact kept
      | yield value => exact again kept (fun i m => step i (by simp [m])) done

private theorem follows {name : String} {children : List (String × Json)} (all : ∀ pair ∈ children, fits name pair.2) {head : Json}
    {fuel : Nat} {current : Json} {count : Nat} {found : Json × Nat} (fit : fits name current)
    (done : follow children head fuel current count = .ok found) : fits name found.1 := by
  induction fuel generalizing current count with
  | zero => unfold follow at done; split at done <;> cases done; exact fit
  | succ fuel again =>
    unfold follow at done
    split at done
    · cases done
    · split at done
      · cases done; exact fit
      · rename_i child held
        have kept : fits name child := by
          obtain ⟨before, after, same, _⟩ := List.lookup_eq_some_iff.1 held
          exact all (text (Wire.get current "run_id"), child) (by rw [same]; simp)
        refine again ?_ done
        split
        · exact merges kept [("author", Wire.get current "holder")] rfl
        · exact kept

private theorem admits {name : String} {repository lane : Json} {lanes : List Json} (all : ∀ lane ∈ lanes, fits name lane)
    (done : admitted repository lanes = .ok lane) : lane = .null ∨ fits name lane := by
  have single {test : Json → Bool} {one : Json} (alone : lanes.filter test = [one]) : fits name one :=
    all _ (List.mem_filter.1 (alone ▸ List.mem_singleton_self one)).1
  unfold admitted at done; dsimp only at done
  repeat' split at done
  all_goals first
    | (cases done; done)
    | (cases done; exact .inl rfl)
    | (cases done; rename_i alone; exact .inr (single alone))
    | skip
  right
  unfold delegated at done
  simp only [bind, Except.bind, pure, Except.pure, throw, throwThe, MonadExceptOf.throw] at done
  split at done
  · cases done
  split at done
  · cases done
  rename_i children walked
  have listed : ∀ pair ∈ lanes.foldl (fun found lane =>
      if (rows (Wire.get (either (Wire.get repository "head") empty) "run_ids")).contains (Wire.get lane "run_id") = true then upsert found (text (Wire.get lane "run_id")) lane
      else found) [], fits name pair.2 := by
    refine List.foldlRecOn lanes _ (motive := fun held : List (String × Json) => ∀ pair ∈ held, fits name pair.2) (by simp) ?_
    intro held kept lane member pair inside
    split at inside
    · unfold upsert at inside
      split at inside
      · obtain ⟨old, there, rfl⟩ := List.mem_map.1 inside
        split
        · exact all lane member
        · exact kept old there
      · rcases List.mem_append.1 inside with there | there
        · exact kept pair there
        · cases List.mem_singleton.1 there; exact all lane member
    · exact kept pair inside
  have fit : ∀ pair ∈ children, fits name pair.2 := by
    refine loops (fun held : List (String × Json) => ∀ pair ∈ held, fits name pair.2) _ (by simp) ?_ walked
    intro item member held kept next made
    split at made
    · cases made
    · cases made
      intro pair inside
      rcases List.mem_append.1 inside with there | there
      · exact kept pair there
      · cases List.mem_singleton.1 there; exact listed item member
  split at done
  · rename_i root held
    split at done
    · cases done
    · rename_i found walked
      split at done
      · cases done
      · cases done
        refine follows fit ?_ walked
        obtain ⟨before, after, same, _⟩ := List.lookup_eq_some_iff.1 held
        exact fit ("", root) (by simp [same])
  · cases done

private def adds (name : String) (order after : Decide.Ordering) : Prop :=
  ∃ placed : List Json, (∀ need ∈ placed, Wire.get need "repository" = .str name) ∧
    after.needs = (placed.foldl place order).needs

private theorem one {name : String} {order after next : Decide.Ordering} {need : Json} (held : adds name order after)
    (fit : fits name need) (same : next.needs = (place after need).needs) : adds name order next := by
  obtain ⟨placed, named, before⟩ := held
  refine ⟨placed ++ [need], ?_, ?_⟩
  · intro other member
    rcases List.mem_append.1 member with there | there
    · exact named other there
    · cases List.mem_singleton.1 there; exact fit.1
  · rw [same, List.foldl_append]; simp only [List.foldl_cons, List.foldl_nil, place, before]

private theorem next {name : String} {order after : Decide.Ordering} {need : Json} (held : adds name order after)
    (fit : fits name need) : adds name order (place after need) := one held fit rfl

private theorem queues {name : String} {lanes : List Json} (all : ∀ lane ∈ lanes, fits name lane) (order : Decide.Ordering)
    (detail : String) : adds name order (lanes.foldl (fun order lane => place order (waiting lane "order" detail)) order) :=
  ⟨lanes.map fun lane => waiting lane "order" detail,
    by simpa using fun lane member => (waits (all lane member).1 "order" detail).1, by simp [List.foldl_map]⟩

private theorem leaves {name : String} {repository base decision : Json} {lanes : List Json} (fit : fits name base)
    (done : unassigned repository base lanes = some decision) : fits name decision := by
  unfold unassigned at done
  split at done
  · cases done; exact waits fit.1 _ _
  · split at done <;> cases done
    exact reconciles fit _

theorem R_028 : Goals.R_028 := by
  intro observed answers attempts run maintained chosen order name repository whole
  have all : ∀ lane ∈ (rows (Wire.get observed "lanes")).filter fun lane => Wire.get lane "repository" == .str name, fits name lane := by
    intro lane member
    obtain ⟨member, named⟩ := List.mem_filter.1 member
    exact ⟨same_text.1 named, whole lane member⟩
  change adds name order _
  unfold orderRepository; dsimp only
  generalize (rows (Wire.get observed "lanes")).filter _ = lanes at all ⊢
  generalize based : Json.mkObj [("key", _), ("repository", _), ("checkout", _), ("state", _)] = base
  have grounded : fits name base := based ▸ makes (by simp) (by simp)
  have primed : ∀ lane, admitted repository lanes = .ok lane → truthy lane = true → fits name lane := by
    intro lane found real
    rcases admits all found with rfl | fit
    · cases real
    · exact fit
  generalize admitted repository lanes = admission at primed ⊢
  generalize firstly : (match admission with | .ok lane => lane | .error _ => Json.null) = primary
  have chief : truthy primary = true → fits name primary := by
    subst firstly
    cases admission with
    | ok lane => exact primed lane rfl
    | error _ => intro real; cases real
  subst firstly
  generalize linked : List.foldl _ order lanes = queue
  have held : adds name order queue := linked ▸ queues all order _
  split
  · refine next held (waits ?_ _ _)
    cases admission <;> dsimp only at chief ⊢ <;> split
    all_goals first
      | exact grounded.1
      | (rename_i real; exact (chief real).1)
  split
  · exact held
  rename_i found same
  have fit : fits name found := by
    clear held
    split at same
    · cases same; exact reconciles (merges grounded _ rfl) _
    cases admission with
    | error reason => cases same; exact reconciles grounded _
    | ok lane =>
      dsimp only at same chief
      split at same
      · rename_i real; cases same; exact lanes_keep (chief real) _ _ _ _
      split at same
      · rename_i given; cases same; exact repository_keeps given
      split at same
      · cases same; exact reconciles grounded _
      split at same
      · rename_i repair alone
        split at same
        · cases same; exact lanes_keep (all _ (List.mem_filter.1 (by rw [alone]; exact List.mem_singleton_self _)).1) _ _ _ _
        · exact leaves grounded same
      · exact leaves grounded same
  clear same linked chief primed whole
  have settled : ∀ {need : Json} {test : Bool} {text : String}, fits name need →
      fits name (if test = true then reconciliation (Json.mkObj (subject need)) text else need) := by
    intro need test text fit
    split
    · exact reconciles (makes (Facts.subject_distinct need) (subjects fit.1)) _
    · exact fit
  by_cases claimed : Collect.has found "claim" = true
  · simp only [claimed, ite_true]
    have made := produces fit all repository answers attempts (run.fileName.getD "")
    generalize producer found lanes repository answers attempts _ = action at made ⊢
    have first := one (next := { place queue (waiting found "prerequisite" (shown (Wire.get action "key"))) with
      dependencies := orderRepository.upsertText queue.dependencies (text (Wire.get found "key"))
        (text (Wire.get action "key")) }) held (waits fit.1 _ _) rfl
    exact one first (settled made) rfl
  · simp only [claimed, ite_false, Bool.false_eq_true]
    exact one held (settled fit) rfl

end OpenMath.Invariants
