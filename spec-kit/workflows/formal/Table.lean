namespace OpenMath.Table

def workflows : List String := ["coordinate-workstream", "decompose", "disk-repair", "drive-agent", "hourly-github-implementation", "mathematical-monograph", "openmath-orchestrator", "owner-sdd", "research-plan", "research-task", "review", "source-transfer", "statement-construction", "systemic-investigation", "workflow-design", "writing"]

def parameters : String := "{}"

def prose : List String := ["mathematical-monograph", "source-transfer", "writing"]

def guarded : List (String × List String) := [
  ("mathematical-monograph", ["check-monograph", "deliver", "develop-subject", "independent-review"]),
  ("owner-sdd", ["audit-contribution", "converge", "deliver", "execute"]),
  ("research-task", ["await-delivery-review", "await-mathematical-delivery-review", "await-result-review", "complete-mathematical-task", "complete-task", "deliver-mathematical-obligations", "deliver-task", "diagnose-attempt", "execute-task", "falsify", "publish-mathematical-proof", "scout", "solve-mathematical-task"]),
  ("source-transfer", ["compare-source", "deliver", "independent-review", "transfer"]),
  ("workflow-design", ["bind", "evaluate", "implement", "reconsider"]),
  ("writing", ["compare", "deliver", "independent-review", "write"])]

def exhaustion : List String := ["decomposition-not-complete-failure", "delivery-not-complete-failure", "design-not-complete-failure", "floor-not-met-failure", "mathematical-monograph-not-complete-failure", "planning-not-delivered-failure", "proposition-not-settled-failure", "source-transfer-not-complete-failure", "task-not-complete-failure", "task-planning-flaw-failure", "writing-not-complete-failure"]

end OpenMath.Table
