import Facts
import Goals
import PublishProof

namespace OpenMath.Invariants

open Publish Goals

theorem W1_196 : Goals.W1_196 := by
  intro s
  rcases s with ⟨held, replacing, correction, others, question, answered, remote⟩
  cases held <;> cases replacing <;> cases question <;> cases correction <;> cases others <;> cases answered <;>
    cases remote <;> simp [next, incoming]

end OpenMath.Invariants
