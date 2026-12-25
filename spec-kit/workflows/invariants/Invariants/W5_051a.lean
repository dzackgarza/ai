import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Decide

namespace OpenMath.Invariants

private theorem paused (fields : List (String × Json)) (detail : String) :
    get (merge (Json.mkObj fields) [("kind", "wait"),
        ("wait", Json.mkObj [("kind", "owner_pause"), ("evidence", detail)])]) "kind" = .str "wait" ∧
      get (get (merge (Json.mkObj fields) [("kind", "wait"),
        ("wait", Json.mkObj [("kind", "owner_pause"), ("evidence", detail)])]) "wait") "kind" = .str "owner_pause" := by
  have inner : get (Json.mkObj [("kind", Json.str "owner_pause"), ("evidence", Json.str detail)]) "kind"
      = .str "owner_pause" := Facts.get_mkObj (by simp) (by simp)
  have outer (value : Json) :
      get (merge (Json.mkObj fields) [("kind", "wait"), ("wait", value)]) "kind" = .str "wait" ∧
        get (merge (Json.mkObj fields) [("kind", "wait"), ("wait", value)]) "wait" = value := by
    have whole : (Std.TreeMap.Raw.ofList fields compare).WF := .ofList
    simp only [merge, List.foldl, Json.mkObj, Json.setObjVal!, Wire.get, Json.getObjVal?,
      Std.TreeMap.Raw.get?_eq_getElem?, Std.TreeMap.Raw.getElem?_insert whole.insert,
      Std.TreeMap.Raw.getElem?_insert whole]
    constructor <;> simp <;> rfl
  refine ⟨(outer _).1, ?_⟩
  rw [(outer _).2]
  exact inner

theorem W5_051a : Goals.W5_051a := by
  intro lane answers repository cycle free state presence pause review
  unfold laneNeed
  dsimp only
  rw [state, presence, review]
  have joined : toString (text (get lane "key")) ++ toString ":" ++ toString "pause"
      = toString (text (get lane "key")) ++ toString ":pause" := by
    rw [String.append_assoc]; rfl
  have pause : truthy (get (get answers
      (toString (text (get lane "key")) ++ toString ":" ++ toString "pause")) "value") = true := by
    rw [joined]; exact pause
  have itself : (Json.str "blocked" == Json.str "blocked") = true := same_text.2 rfl
  have others : ∀ name ∈ ["unsettled", "retired_workflow", "exhausted", "failed", "review_running", "stuck"],
      (Json.str "blocked" == Json.str name) = false := by
    simp [← Bool.not_eq_true, same_text]
  simp only [List.mem_cons, List.not_mem_nil, or_false, forall_eq_or_imp, forall_eq] at others
  obtain ⟨no₁, no₂, no₃, no₄, no₅, no₆⟩ := others
  by_cases maintained : (get lane "workflow" == .str Collect.maintenanceWorkflow) = true
  · simp only [maintained, List.contains_cons, List.contains_nil]
    simp [itself, no₁, no₂, no₃, no₄, pause, presence, bne]
    exact paused _ _
  · simp [maintained, itself, no₅, no₆, pause]
    exact paused _ _

end OpenMath.Invariants
