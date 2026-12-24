import Decide

/-!
Proved facts that several proofs in `Invariants/` need. A record is a `Json` value made by
`Json.mkObj`; reading a field of it gives the value that the list of fields holds.
-/

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Facts

/-- A field that is listed once in `Json.mkObj` is read back as it was written. -/
theorem get_mkObj {fields : List (String × Json)} {key : String} {value : Json}
    (distinct : (fields.map Prod.fst).Nodup) (member : (key, value) ∈ fields) :
    get (Json.mkObj fields) key = value := by
  have apart : fields.Pairwise fun a b => ¬ compare a.1 b.1 = .eq := by
    rw [List.nodup_iff_pairwise_ne, List.pairwise_map] at distinct
    exact distinct.imp fun h e => h (Std.LawfulEqCmp.eq_of_compare e)
  have found : (Std.TreeMap.Raw.ofList fields compare).get? key = some value :=
    Std.TreeMap.Raw.getElem?_ofList_of_mem Std.ReflCmp.compare_self apart member
  simp only [Wire.get, Json.mkObj, Json.getObjVal?, found]
  rfl

/-- A field that is not listed is read as `null`. -/
theorem get_mkObj_absent {fields : List (String × Json)} {key : String}
    (absent : key ∉ fields.map Prod.fst) : get (Json.mkObj fields) key = .null := by
  have found : (Std.TreeMap.Raw.ofList fields compare).get? key = none :=
    Std.TreeMap.Raw.getElem?_ofList_of_contains_eq_false (by simpa using absent)
  simp only [Wire.get, Json.mkObj, Json.getObjVal?, found]
  rfl

theorem subject_distinct (need : Json) : ((subject need).map Prod.fst).Nodup := by
  have part : ((subject need).map Prod.fst).Sublist identifiers := by
    unfold subject
    generalize identifiers = names
    induction names with
    | nil => simp
    | cons name rest step =>
      cases found : (need.getObjVal? name).toOption with
      | none => simpa [List.filterMap_cons, found] using step.cons name
      | some value => simpa [List.filterMap_cons, found] using step.cons_cons name
  exact part.nodup (by decide)

/-- A wait names the key of its need. -/
theorem key_waiting (need : Json) (kind detail : String) :
    get (waiting need kind detail) "key" = get need "key" := by
  unfold waiting
  have names : ∀ name ∈ (subject need).map Prod.fst, name ∈ identifiers := by
    intro name member
    obtain ⟨pair, inside, rfl⟩ := List.mem_map.mp member
    exact subject_identifiers inside
  have distinct : ((subject need ++ [("kind", Json.str "wait"),
      ("wait", Json.mkObj [("kind", kind), ("evidence", detail)])]).map Prod.fst).Nodup := by
    rw [List.map_append, List.nodup_append]
    refine ⟨subject_distinct need, by simp, ?_⟩
    intro name member other last same
    have listed := names name member
    simp at last
    rcases last with rfl | rfl <;> subst same <;> simp [identifiers] at listed
  cases found : need.getObjVal? "key" with
  | ok value =>
    rw [get_mkObj distinct (value := value)]
    · simp [Wire.get, found, Except.toOption]
    · refine List.mem_append_left _ (List.mem_filterMap.mpr ⟨"key", by simp [identifiers], ?_⟩)
      simp [found, Except.toOption]
  | error message =>
    rw [get_mkObj_absent]
    · simp [Wire.get, found, Except.toOption]
    · simp [subject, found, Except.toOption]

/-- `upsert` keeps every key and has the key that it is given. -/
theorem key_upsert (items : List (String × Json)) (key : String) (value : Json) (name : String) :
    name ∈ (upsert items key value).map Prod.fst ↔ name ∈ items.map Prod.fst ∨ name = key := by
  unfold upsert
  by_cases present : items.any (·.1 == key)
  · have inside : key ∈ items.map Prod.fst := by simpa using present
    have same : (items.map fun pair => if pair.1 == key then (key, value) else pair).map Prod.fst =
        items.map Prod.fst := by
      rw [List.map_map]
      apply List.map_congr_left
      intro pair _
      by_cases equal : pair.1 = key <;> simp [equal]
    simp only [present, ite_true, same]
    exact ⟨.inl, fun h => h.elim id fun e => e ▸ inside⟩
  · simp [present]

end OpenMath.Facts
