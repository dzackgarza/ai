import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

theorem R_025 : Goals.R_025 := by
  intro need repository answers attempts lanes cycle none plain idle
  have empty : lanes.filter (fun lane => Wire.get lane "work_unit" == Wire.get (Wire.get need "claim") "identity") = [] :=
    List.filter_eq_nil_iff.2 (by simpa using none)
  have rest : (truthy (Wire.get ((lanes.find? fun lane => Wire.get lane "key" == Wire.get need "key").getD .null) "holder") &&
      Wire.get ((lanes.find? fun lane => Wire.get lane "key" == Wire.get need "key").getD .null) "presence" != .str "idle") = false := by
    cases found : lanes.find? fun lane => Wire.get lane "key" == Wire.get need "key" with
    | none => rfl
    | some lane =>
      cases real : truthy (Wire.get lane "holder") with
      | false => simp [real]
      | true => simp [idle lane (List.mem_of_find?_eq_some found) real, bne, same_text]
  unfold producer
  simp only [rest, empty, plain, List.length_nil, Bool.false_eq_true, ite_false, Bool.false_or, Nat.not_lt_zero, decide_false, gt_iff_lt]
  exact ⟨(Facts.get_merge ..).trans rfl, (Facts.get_merge ..).trans rfl⟩

end OpenMath.Invariants
