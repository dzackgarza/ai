import Contract

open Lean

namespace OpenMath.Research.Schema

open Wire

def keywords (node : Json) (allowed : List String) : Except String Unit := do
  for (key, _) in (← node.getObj?).toList do
    unless allowed.contains key || (key == "$schema" &&
        get node key == "https://json-schema.org/draft/2020-12/schema") do
      throw s!"Unsupported research schema keyword {key}"

def collection (minimum : Nat) (unique : Bool) (values : List Json) : Option String :=
  if values.length < minimum then some s!"At least {minimum} entries are required"
  else if unique && values.eraseDups.length != values.length then some "Duplicate entries"
  else none

theorem collection_bound {minimum : Nat} {unique : Bool} {values : List Json}
    (ok : collection minimum unique values = none) :
    minimum ≤ values.length ∧ (unique = true → values.eraseDups.length = values.length) := by
  unfold collection at ok
  split at ok
  · contradiction
  split at ok
  · contradiction
  simp_all

def stringRule (scopeId : String → Bool) (node : Json) : Except String Contract.Schema := do
  keywords node ["type", "minLength", "pattern"]
  let minimum ← ((node.getObjVal? "minLength").toOption.getD 0).getNat?
  let fits ← match (node.getObjVal? "pattern").toOption with
    | none => pure (fun _ : String => true)
    | some (.str "^[a-f0-9]{64}$") => pure (fun s : String => s.length == 64 && s.all Contract.lowerHex)
    | some (.str "^[A-Za-z0-9][A-Za-z0-9_.-]{0,159}$") => pure scopeId
    | some other => throw s!"Unsupported research schema pattern {other.compress}"
  return .text "string" fun s => minimum ≤ s.length && fits s

/-- The installed schemas use a closed vocabulary. Decode the entire declaration,
including absent optional fields, before validating any submitted record. -/
partial def compile (scopeId : String → Bool) (node : Json) : Except String Contract.Schema := do
  if let .ok value := node.getObjVal? "const" then
    keywords node ["const"]
    return .literal [value]
  if let .ok values := node.getObjVal? "enum" then
    keywords node ["enum"]
    return .literal (← values.getArr?).toList
  let kind ← node.getObjVal? "type"
  if kind == toJson ["string", "null"] then
    keywords node ["type"]
    return .optional Contract.string
  match ← kind.getStr? with
  | "boolean" =>
    keywords node ["type"]
    return .flag
  | "string" => stringRule scopeId node
  | "integer" =>
    keywords node ["type", "minimum", "maximum"]
    let lower ← (get node "minimum").getInt?
    let upper ← (get node "maximum").getInt?
    return .refine (.integer lower) fun value =>
      if value.getInt?.toOption.any (· ≤ upper) then none else some s!"Expected at most {upper}"
  | "array" =>
    keywords node ["type", "minItems", "uniqueItems", "items"]
    let minimum ← ((node.getObjVal? "minItems").toOption.getD 0).getNat?
    let unique ← ((node.getObjVal? "uniqueItems").toOption.getD false).getBool?
    let item ← compile scopeId (get node "items")
    return .refine (.list item) fun value => collection minimum unique (rows value)
  | "object" =>
    let extra := (node.getObjVal? "additionalProperties").toOption.getD true
    if let .obj _ := extra then
      keywords node ["type", "additionalProperties"]
      return .map (← compile scopeId extra)
    keywords node ["type", "properties", "required", "additionalProperties"]
    let closed := !(← extra.getBool?)
    let properties ← ((node.getObjVal? "properties").toOption.getD (Json.mkObj [])).getObj?
    let required ← ((node.getObjVal? "required").toOption.getD (.arr #[])).getArr?
    for name in required do
      unless properties.contains (← name.getStr?) do throw s!"Missing declaration for {name.compress}"
    let fields ← properties.toList.mapM fun (name, declaration) => do
      let rule ← compile scopeId declaration
      return if required.contains (.str name) then Contract.need name rule else Contract.preset name rule .null
    return .record "record" closed fields
  | other => throw s!"Unsupported research schema type {other}"

def validate (scopeId : String → Bool) (schema value : Json) : Except String Unit := do
  discard <| Contract.check (← compile scopeId schema) value

end OpenMath.Research.Schema
