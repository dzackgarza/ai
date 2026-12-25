import Facts
import Goals

open Lean OpenMath.Wire OpenMath.Receiving

namespace OpenMath.Invariants

theorem W4_034 : Goals.W4_034 := by
  intro limit stage decision next items subject ok
  simp only [received, step, refusal_append] at ok
  have held := ok.1.1.1.2
  have few := accepted held (check := (_, _)) (List.mem_cons_of_mem _ (List.mem_cons_of_mem _ (List.mem_cons_of_mem _
    (List.mem_cons_of_mem _ List.mem_cons_self))))
  have kinds := accepted held (check := (_, _)) (List.mem_cons_of_mem _ (List.mem_cons_of_mem _ List.mem_cons_self))
  constructor
  · simp only [Bool.and_eq_true, decide_eq_true_eq] at few
    exact few.1
  · intro item member rebuilt material inside
    have own := List.all_eq_true.1 kinds item member
    have blind : reconstructs item = true := same_text.2 rebuilt
    simp only [blind, ite_true] at own
    have listed := List.all_eq_true.1 own (get material "kind") (List.mem_map_of_mem inside)
    obtain ⟨kind, among, same⟩ := List.contains_iff_exists_mem_beq.1 listed
    simp only [blindKinds, List.mem_cons, List.not_mem_nil, or_false] at among
    rcases among with rfl | rfl | rfl | rfl | rfl | rfl <;> exact ⟨_, by simp, same_text.1 same⟩

end OpenMath.Invariants
