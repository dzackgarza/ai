import Decide
import Shell
import Author
import Cycle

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

section
open Shell

private theorem closes (word : List Char) (begun : Bool) (inside rest : List Char) :
    split .single word begun ((inside.flatMap fun c => if c == '\'' then "'\"'\"'".toList else [c]) ++ '\'' :: rest) =
      split .bare (word ++ inside) true rest := by
  induction inside generalizing word begun with
  | nil => simp [split]
  | cons c inside step =>
    by_cases mark : c = '\''
    · subst mark
      have := step (word ++ ['\'']) true
      simp only [List.append_assoc, List.singleton_append] at this
      rw [← this]
      simp [split]
    · have := step (word ++ [c]) true
      simp only [List.append_assoc, List.singleton_append] at this
      rw [← this]
      simp [split, mark]

private theorem keeps (word : List Char) (begun : Bool) (inside rest : List Char) (safe : ∀ c ∈ inside, Decide.plain c = true)
    (some : inside ≠ []) : split .bare word begun (inside ++ rest) = split .bare (word ++ inside) true rest := by
  induction inside generalizing word begun with
  | nil => exact absurd rfl some
  | cons c inside step =>
    have one := safe c List.mem_cons_self
    have space : c ≠ ' ' := by rintro rfl; simp [Decide.plain, Char.isAlphanum, Char.isAlpha, Char.isUpper, Char.isLower, Char.isDigit] at one
    have mark : c ≠ '\'' := by rintro rfl; simp [Decide.plain, Char.isAlphanum, Char.isAlpha, Char.isUpper, Char.isLower, Char.isDigit] at one
    have double : c ≠ '"' := by rintro rfl; simp [Decide.plain, Char.isAlphanum, Char.isAlpha, Char.isUpper, Char.isLower, Char.isDigit] at one
    have one : ordinary c = true := one
    have now : split .bare word begun (c :: inside ++ rest) = split .bare (word ++ [c]) true (inside ++ rest) := by
      rw [List.cons_append, split, ite_eq_right space, ite_eq_right mark, ite_eq_right double, ite_eq_left one]
    rw [now]
    cases inside with
    | nil => simp
    | cons d inside => rw [step _ _ (fun e h => safe e (List.mem_cons_of_mem _ h)) (by simp)]; simp

/-- `quote` makes one argument of any text. -/
theorem argument (value : String) : reads (Decide.quote value) value := by
  intro word begun rest
  unfold Decide.quote
  split
  · rename_i safe
    simp only [Bool.and_eq_true, Bool.not_eq_true'] at safe
    exact keeps _ _ _ _ (by simpa using safe.2) (by simpa using safe.1)
  · have same : (String.join (value.toList.map fun c => if c == '\'' then "'\"'\"'" else String.singleton c)).toList =
        value.toList.flatMap fun c => if c == '\'' then "'\"'\"'".toList else [c] := by
      rw [String.toList_join, List.flatMap_map]
      congr 1
      funext c
      split <;> simp
    simp only [String.toList_append, same, List.append_assoc]
    have : split .bare word begun ("'".toList ++ ((value.toList.flatMap fun c => if c == '\'' then "'\"'\"'".toList else [c]) ++ ("'".toList ++ rest))) =
        split .single word true ((value.toList.flatMap fun c => if c == '\'' then "'\"'\"'".toList else [c]) ++ '\'' :: rest) := by
      simp [split]
    rw [this, closes]

private theorem joined (values : List String) (one : values ≠ []) :
    split .bare [] false ((" ".intercalate (values.map Decide.quote)).toList) = some (values.map String.toList) := by
  induction values with
  | nil => exact absurd rfl one
  | cons value values step =>
    cases values with
    | nil =>
      have := argument value [] false []
      simpa [split] using this
    | cons next values =>
      rw [List.map_cons, List.map_cons, String.intercalate_cons_cons, ← List.map_cons]
      rw [String.toList_append, String.toList_append, List.append_assoc, argument]
      have := step (by simp)
      simp only [List.nil_append]
      have space : " ".toList = [' '] := by simp
      rw [space, List.singleton_append]
      rw [split, ite_eq_left rfl, this]
      simp

/-- `join` makes a line that `sh` divides into exactly the given words. -/
theorem arguments (values : List String) : Shell.words (Decide.join values) = some values := by
  unfold Shell.words Decide.join
  by_cases none : values = []
  · subst none; rfl
  · rw [joined values none]; simp [Function.comp_def]

end

private theorem listed {α : Type} [ToJson α] [FromJson α] (one : ∀ x : α, (fromJson? (toJson x) : Except String α) = .ok x)
    (values : List α) : (fromJson? (toJson values) : Except String (List α)) = .ok values := by
  have each (values : List α) : List.mapM (m := Except String) fromJson? (values.map toJson) = .ok values := by
    induction values with
    | nil => rfl
    | cons value values step => simp [one, step]; rfl
  show Except.map Array.toList (Array.mapM fromJson? (Array.map toJson values.toArray)) = .ok values
  rw [Array.mapM_eq_mapM_toList]
  simp only [Array.toList_map, each]
  rfl

/-- The last step of a run reads back the guarantees that its definition carries, so a record that it accepts shows each one. -/
theorem concluded {guarantees : List Paths.Promise} {promises : List Concluded.Said} {state : Json} {log : List Json}
    (read : Concluded.parsed (Concluded.carried guarantees) = .ok promises)
    (accepted : Concluded.judged promises state log = .ok ()) {promise : Paths.Promise} (member : promise ∈ guarantees) :
    promise.claim.holds (Concluded.shows state log) = true := by
  have all : Concluded.parsed (Concluded.carried guarantees) = .ok (guarantees.map fun p => ⟨p.says, p.claim⟩) := by
    unfold Concluded.parsed Concluded.carried
    simp only [Wire.rows]
    clear read member
    induction guarantees with
    | nil => rfl
    | cons first rest step =>
      rw [List.map_cons, List.mapM_cons, step]
      have words : (fromJson? (toJson (Concluded.written first.claim)) : Except String (List (List String))) =
          .ok (Concluded.written first.claim) := listed (fun line => listed (fun _ : String => rfl) line) _
      simp only [words, Concluded.read_written, bind, Except.bind]
      rfl
  rw [all] at read
  cases read
  exact Concluded.kept accepted (List.mem_map_of_mem member)

/-- A computation that succeeds went through each of its parts. -/
theorem bound {α β : Type} {x : Except String α} {f : α → Except String β} {v : β} (h : x >>= f = .ok v) :
    ∃ a, x = .ok a ∧ f a = .ok v := by
  cases x with
  | error e => cases h
  | ok a => exact ⟨a, rfl, h⟩

/-- A list that was read entry by entry holds exactly the results of its entries. -/
theorem mapped {α β : Type} {f : α → Except String β} : ∀ {items : List α} {out : List β}, items.mapM f = .ok out →
    out.length = items.length ∧ ∀ value, value ∈ out ↔ ∃ item ∈ items, f item = .ok value
  | [], out, h => by simp [pure, Except.pure] at h; subst h; simp
  | item :: rest, out, h => by
    rw [List.mapM_cons] at h
    obtain ⟨one, first, h⟩ := bound h
    obtain ⟨others, more, h⟩ := bound h
    cases h
    obtain ⟨long, found⟩ := mapped more
    refine ⟨by simp [long], fun value => ?_⟩
    simp only [List.mem_cons, found, exists_eq_or_imp, first, Except.ok.injEq, eq_comm (a := value)]

/-- When a whole list was read, each entry of it was. -/
theorem evaluated {α β : Type} {f : α → Except String β} : ∀ {items : List α} {out : List β}, items.mapM f = .ok out →
    ∀ {item}, item ∈ items → ∃ value, f item = .ok value
  | first :: rest, out, h, item, member => by
    rw [List.mapM_cons] at h
    obtain ⟨one, done, h⟩ := bound h
    obtain ⟨others, more, h⟩ := bound h
    rcases List.mem_cons.1 member with rfl | later
    · exact ⟨one, done⟩
    · exact evaluated more later

/-- What each round of a loop keeps holds after the loop. -/
theorem looped {α σ : Type} (P : σ → Prop) {f : α → σ → Except String (ForInStep σ)}
    (step : ∀ x s t, f x s = .ok t → P s → P t.value) : ∀ {items : List α} {s t : σ}, forIn items s f = .ok t → P s → P t
  | [], s, t, h, held => by simp [pure, Except.pure] at h; exact h ▸ held
  | x :: rest, s, t, h, held => by
    rw [List.forIn_cons] at h
    obtain ⟨one, first, h⟩ := bound h
    have next := step x s one first held
    cases one with
    | done s' => cases h; exact next
    | yield s' => exact looped P step h next

/-- A field of a merged record comes from the record before or from the list that was merged into it. -/
theorem present {fields : List (String × Json)} {key : String} {value : Json}
    : ∀ {held : Std.TreeMap.Raw String Json compare}, held.WF →
      (held.insertMany fields).get? key = some value → held.get? key = some value ∨ (key, value) ∈ fields := by
  induction fields with
  | nil => intro held whole found; left; simpa using found
  | cons pair rest step =>
    intro held whole found
    rw [Std.TreeMap.Raw.insertMany_cons] at found
    rcases step whole.insert found with before | later
    · simp only [Std.TreeMap.Raw.get?_eq_getElem?, Std.TreeMap.Raw.getElem?_insert whole] at before
      split at before
      · next same =>
        cases before
        right; rw [← Std.LawfulEqCmp.eq_of_compare same]; exact List.mem_cons_self
      · exact .inl before
    · exact .inr (List.mem_cons_of_mem _ later)

/-- A requirement of the account of a cycle that did not stop it holds. -/
theorem required {p : Bool} {why : String} {a : Unit} (h : Cycle.require p why = .ok a) : p = true := by
  unfold Cycle.require at h
  split at h
  · assumption
  · cases h

/-- An accepted account of a cycle is the record that `collect` made. -/
theorem collected {input record : Json} (accepted : Cycle.account input = .ok record) :
    ∃ subjects returns, Cycle.collect input = .ok (subjects, returns, record) := by
  unfold Cycle.account at accepted
  obtain ⟨⟨subjects, returns, all⟩, found, accepted⟩ := bound accepted
  dsimp only at accepted
  split at accepted
  · cases accepted; exact ⟨_, _, found⟩
  · cases accepted

end OpenMath.Facts
