import Definitions.WorkflowDesign

/-!
W6-012: a design run whose last pass was not accepted ends as not complete. Its branch for that case holds a halt and no
question to an agent.
-/

open OpenMath

private def incomplete : List Instruction → List Instruction
  | [] => []
  | .branch "incomplete-delivery" _ yes _ :: _ => yes
  | _ :: rest => incomplete rest

private def halts : List Instruction → Bool
  | [.halt ..] => true
  | _ => false

#guard halts (incomplete Definitions.WorkflowDesign.workflow.steps)
