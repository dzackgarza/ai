import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private theorem inside (a b reason c d e : String) :
    ∃ before after, a ++ (b ++ reason ++ c) ++ d ++ e = before ++ reason ++ after :=
  ⟨a ++ b, c ++ d ++ e, by simp only [String.append_assoc]⟩

theorem R_015 : Goals.R_015 := by
  intro fields reason
  dsimp only [reconciliation]
  obtain ⟨before, after, same⟩ := inside (toString "Reconcile " ++ toString (shown (Wire.get (Json.mkObj fields) "repository")) ++
    toString " at " ++ toString (shown (Wire.get (Json.mkObj fields) "key")) ++
    toString " with the planning or infrastructure owner. ") "Check the fresh native record, governing issue, task list, assignment and receipt. Diagnostic: "
    reason ". " "Repair the binding, authority or ordering defect in place. Preserve the original task and its full acceptance "
    "criteria. Verify the original operation. Do not skip, mark complete, dispatch, unblock or take over research."
  refine ⟨Facts.get_merge .., ⟨before, after, (Facts.get_merge ..).trans (congrArg Json.str same)⟩, fun key a b => (Facts.get_merge ..).trans ?_⟩
  have a : (key == "kind") = false := by simpa using a
  have b : (key == "work") = false := by simpa using b
  simp only [List.reverse_cons, List.reverse_nil, List.nil_append, List.cons_append, List.lookup_cons, List.lookup_nil, a, b, Option.getD_none]

end OpenMath.Invariants
