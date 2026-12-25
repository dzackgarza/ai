import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Collect OpenMath.Decide

namespace OpenMath.Invariants

private theorem listed {separator part : String} {parts : List String} (member : part ∈ parts) :
    ∃ before after, separator.intercalate parts = before ++ part ++ after := by
  induction parts with
  | nil => cases member
  | cons one rest step =>
    cases rest with
    | nil => cases List.mem_singleton.1 member; exact ⟨"", "", by simp⟩
    | cons two rest =>
      rw [String.intercalate_cons_cons]
      rcases List.mem_cons.1 member with rfl | inside
      · exact ⟨"", separator ++ separator.intercalate (two :: rest), by simp [String.append_assoc]⟩
      · obtain ⟨before, after, same⟩ := step inside
        exact ⟨one ++ separator ++ before, after, by rw [same]; simp only [String.append_assoc]⟩

theorem R_030 : Goals.R_030 := by
  intro stopped
  unfold monitorNeed
  dsimp only
  refine ⟨Facts.get_mkObj (by simp) (by simp), Facts.get_mkObj (by simp) (by simp),
    Facts.get_mkObj (by simp) (by simp [graphOwner]), Facts.get_mkObj (by simp) (by simp), ?_⟩
  intro hold member
  obtain ⟨before, after, same⟩ := listed (separator := "; ") (List.mem_map_of_mem (f := fun hold : Json =>
    s!"{shown (Wire.get hold "property")}: {shown (Wire.get hold "project")} run {shown (Wire.get hold "run")} ({shown (Wire.get hold "workflow")}, {shown (Wire.get hold "unit")}, {shown (Wire.get hold "state")} at {shown (Wire.get hold "step")})") member)
  refine ⟨"The runtime monitor found violations of the workflow properties: " ++ before, after ++ (". "
      ++ "For each run, start or resume the workflow-design run design:specs/FEATURE:RUN in " ++ graphOwner
      ++ ", with RUN the run named here. It reproduces the violation as a counterexample of the workflow graph and repairs the graph. "
      ++ "For each hold, start or resume the systemic-investigation run prerequisite:OWNER:UNIT in the project of the hold, "
      ++ "with OWNER the owner of the obstacle and UNIT the work unit named here. If UNIT is itself a prerequisite, use the successor of its run. "
      ++ "Preserve each original task and its acceptance. Give the absolute path of the state.json of each run as evidence. "
      ++ "A status note is not a result."), (Facts.get_mkObj (by simp) (by simp; rfl)).trans ?_⟩
  rw [same]
  generalize (shown (Wire.get hold "property")) = part
  simp only [String.append_assoc, toString]

end OpenMath.Invariants
