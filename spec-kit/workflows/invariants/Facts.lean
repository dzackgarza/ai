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

/-- A merge of an object with further fields is an object; a field reads as the last value that the new fields give it,
and as before where they give none. -/
theorem merged (new : List (String × Json)) (held : Std.TreeMap.Raw String Json compare) (whole : held.WF) :
    ∃ after : Std.TreeMap.Raw String Json compare, after.WF ∧ merge (.obj held) new = .obj after ∧
      ∀ key, Wire.get (.obj after) key = (new.reverse.lookup key).getD (Wire.get (.obj held) key) := by
  induction new generalizing held with
  | nil => exact ⟨held, whole, rfl, fun _ => rfl⟩
  | cons field rest step =>
    obtain ⟨name, value⟩ := field
    obtain ⟨after, kept, same, read⟩ := step _ (whole.insert (a := name) (b := value))
    refine ⟨after, kept, same, fun key => (read key).trans ?_⟩
    simp only [List.reverse_cons, List.lookup_append]
    cases rest.reverse.lookup key with
    | some value => rfl
    | none =>
      simp only [Option.getD_none, Option.none_or, List.lookup_cons, List.lookup_nil, Wire.get, Json.getObjVal?,
        Std.TreeMap.Raw.get?_eq_getElem?, Std.TreeMap.Raw.getElem?_insert whole]
      by_cases equal : name = key
      · subst equal; simp only [beq_self_eq_true, Std.ReflCmp.compare_self]; rfl
      · rw [ite_eq_right_of_eq_false _ _ (by simp [equal]), show (key == name) = false by simpa using fun h => equal h.symm]; rfl

theorem get_merge : ∀ (fields new : List (String × Json)) (key : String),
    Wire.get (merge (Json.mkObj fields) new) key =
      ((new.reverse.lookup key).getD (Wire.get (Json.mkObj fields) key)) := by
  intro fields new key
  obtain ⟨after, _, same, read⟩ := merged new _ (Std.TreeMap.Raw.WF.ofList (l := fields) (cmp := compare))
  exact (congrArg (Wire.get · key) same).trans (read key)

/-- `upsert` keeps the order of the keys that are there and puts a new key at the end. -/
theorem keys_upsert (items : List (String × Json)) (key : String) (value : Json) :
    (upsert items key value).map Prod.fst =
      if key ∈ items.map Prod.fst then items.map Prod.fst else items.map Prod.fst ++ [key] := by
  unfold upsert
  split
  · rename_i present
    rw [ite_eq_left_of_eq_true _ _ (by simpa using present), List.map_map]
    apply List.map_congr_left
    intro pair _
    by_cases equal : pair.1 = key <;> simp [equal]
  · rename_i present
    rw [ite_eq_right_of_eq_false _ _ (by simpa using present)]
    simp

theorem upsert_nodup {items : List (String × Json)} {key : String} {value : Json}
    (distinct : (items.map Prod.fst).Nodup) : ((upsert items key value).map Prod.fst).Nodup := by
  rw [keys_upsert]
  split
  · exact distinct
  · rename_i absent
    rw [List.nodup_append]
    refine ⟨distinct, by simp, ?_⟩
    intro name member other last same
    simp at last
    subst last
    subst same
    exact absent member

/-- After `upsert` the key has the new value and every other key has its old one. -/
theorem lookup_upsert (items : List (String × Json)) (key : String) (value : Json) (name : String) :
    (upsert items key value).lookup name = if name = key then some value else items.lookup name := by
  unfold upsert
  split
  · rename_i present
    have inside : ∃ pair ∈ items, pair.1 = key := by simpa using present
    clear present
    induction items with
    | nil => simp at inside
    | cons pair rest step =>
      obtain ⟨first, held⟩ := pair
      by_cases same : first = key
      · subst same
        by_cases this : name = first
        · subst this; simp
        · simp only [List.map_cons, ite_true, List.lookup_cons, beq_iff_eq, this, ite_false]
          clear inside step
          rw [show (name == first) = false by simpa using this]
          simp only []
          induction rest with
          | nil => rfl
          | cons pair rest step =>
            obtain ⟨second, kept⟩ := pair
            by_cases again : second = first
            · subst again; simpa [List.lookup_cons, show (name == second) = false by simpa using this] using step
            · simp only [List.map_cons, again, ite_false, List.lookup_cons, step]
      · have later : ∃ pair ∈ rest, pair.1 = key := by
          obtain ⟨pair, member, equal⟩ := inside
          rcases List.mem_cons.1 member with rfl | member
          · exact absurd equal same
          · exact ⟨pair, member, equal⟩
        simp only [List.map_cons, beq_iff_eq, same, ite_false, List.lookup_cons]
        by_cases this : name = first
        · subst this; simp [same]
        · simpa [show (name == first) = false by simpa using this] using step later
  · rename_i present
    have absent : ∀ pair ∈ items, pair.1 ≠ key := fun pair member equal =>
      present (List.any_eq_true.2 ⟨pair, member, by simpa using equal⟩)
    clear present
    induction items with
    | nil => by_cases this : name = key <;> simp [List.lookup_cons, this]; simp [show (name == key) = false by simpa using this]
    | cons pair rest step =>
      obtain ⟨first, held⟩ := pair
      have step := step fun pair member => absent pair (List.mem_cons_of_mem _ member)
      have other : first ≠ key := absent _ List.mem_cons_self
      simp only [List.cons_append, List.lookup_cons, step]
      by_cases this : name = first
      · subst this; simp [other]
      · simp [show (name == first) = false by simpa using this]

end OpenMath.Facts
