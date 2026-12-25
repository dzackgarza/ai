namespace OpenMath.Table

def workflows : List String := ["coordinate-workstream", "decompose", "disk-repair", "drive-agent", "hourly-github-implementation", "mathematical-monograph", "openmath-orchestrator", "owner-sdd", "research-plan", "research-task", "review", "source-transfer", "statement-construction", "systemic-investigation", "workflow-design", "writing"]

def parameters : String := "{}"

def prose : List String := ["mathematical-monograph", "source-transfer", "writing"]

def guarded : List (String × List String) := [
  ("mathematical-monograph", ["check-monograph", "deliver", "develop-subject", "independent-review"]),
  ("owner-sdd", ["audit-contribution", "converge", "deliver", "execute"]),
  ("research-task", ["await-delivery-review", "await-mathematical-delivery-review", "await-result-review", "complete-mathematical-task", "complete-task", "deliver-mathematical-obligations", "deliver-task", "diagnose-attempt", "execute-task", "falsify", "publish-mathematical-proof", "scout", "solve-mathematical-task"]),
  ("source-transfer", ["compare-source", "deliver", "independent-review", "transfer"]),
  ("workflow-design", ["bind", "evaluate", "implement"]),
  ("writing", ["compare", "deliver", "independent-review", "write"])]

def clerkReviews : List (String × List String) := [
  ("decompose", ["review-decomposition"]),
  ("drive-agent", ["settle"]),
  ("mathematical-monograph", ["independent-review"]),
  ("owner-sdd", ["analyze", "audit-contribution", "review-plan", "review-product-design", "review-specification"]),
  ("research-plan", ["await-design-review", "await-plan-review", "await-spec-review", "await-statement-review"]),
  ("research-task", ["await-delivery-review", "await-mathematical-delivery-review", "await-result-review"]),
  ("source-transfer", ["independent-review"]),
  ("systemic-investigation", ["await-causal-review"]),
  ("workflow-design", ["evaluate"]),
  ("writing", ["independent-review"])]

def sessionReviews : List (String × List String) := [
]

def exhaustion : List String := ["act-not-done-failure", "analysis-not-converged-not-done-failure", "attribute-not-done-failure", "await-plan-not-done-failure", "bind-not-done-failure", "brief-not-done-failure", "checklist-not-done-failure", "cleanup-not-done-failure", "commission-owner-not-done-failure", "complete-mathematical-task-not-done-failure", "complete-task-not-done-failure", "construct-not-done-failure", "coordination-not-complete", "correct-not-done-failure", "decomposition-not-complete-failure", "deliver-mathematical-obligations-not-done-failure", "delivery-not-complete-failure", "design-not-complete-failure", "design-not-done-failure", "develop-subject-not-done-failure", "diagnose-not-done-failure", "diagnosis-delivery-not-done-failure", "floor-not-met-failure", "formalize-statement-not-done-failure", "frame-not-done-failure", "frame-research-not-done-failure", "ground-not-done-failure", "hourly-delivery-not-complete", "incomplete-delivery-failure", "intake-not-complete-failure", "intake-not-done-failure", "interaction-design-not-done-failure", "investigation-not-complete-failure", "isolation-not-complete-failure", "launch-not-done-failure", "mathematical-delivery-not-complete", "mathematical-monograph-not-complete-failure", "observe-not-done-failure", "plan-not-done-failure", "plan-repair-not-done-failure", "planning-not-delivered-failure", "prepare-tasks-not-done-failure", "prepare-workflow-not-done-failure", "product-ideation-not-done-failure", "proposition-not-settled-failure", "publish-mathematical-proof-not-done-failure", "publish-statement-not-done-failure", "read-skills-not-done-failure", "read-source-not-done-failure", "recover-capacity-not-done-failure", "recover-not-done-failure", "repair-artifacts-not-done-failure", "reproduce-not-complete-failure", "reproduce-not-done-failure", "review-not-done-failure", "revise-spec-not-done-failure", "scout-not-done-failure", "session-still-running-failure", "settle-not-done-failure", "source-transfer-not-complete-failure", "specify-not-done-failure", "statement-not-accepted", "task-not-complete-failure", "task-planning-flaw-failure", "tasks-not-done-failure", "transfer-not-done-failure", "units-not-complete-failure", "write-not-done-failure", "write-tasks-not-done-failure", "writing-not-complete-failure"]

end OpenMath.Table
