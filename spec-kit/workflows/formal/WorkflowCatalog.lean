import Definitions.CoordinateWorkstream
import Definitions.Decompose
import Definitions.DiskRepair
import Definitions.DriveAgent
import Definitions.HourlyGithubImplementation
import Definitions.MathematicalMonograph
import Definitions.OpenmathOrchestrator
import Definitions.OwnerSdd
import Definitions.ResearchPlan
import Definitions.ResearchTask
import Definitions.Review
import Definitions.SourceTransfer
import Definitions.StatementConstruction
import Definitions.SystemicInvestigation
import Definitions.WorkflowDesign
import Definitions.Writing

namespace OpenMath.Generate

def catalog : List (String × Workflow) := [
  ("CoordinateWorkstream", Definitions.CoordinateWorkstream.workflow),
  ("Decompose", Definitions.Decompose.workflow),
  ("DiskRepair", Definitions.DiskRepair.workflow),
  ("DriveAgent", Definitions.DriveAgent.workflow),
  ("HourlyGithubImplementation", Definitions.HourlyGithubImplementation.workflow),
  ("MathematicalMonograph", Definitions.MathematicalMonograph.workflow),
  ("OpenmathOrchestrator", Definitions.OpenmathOrchestrator.workflow),
  ("OwnerSdd", Definitions.OwnerSdd.workflow),
  ("ResearchPlan", Definitions.ResearchPlan.workflow),
  ("ResearchTask", Definitions.ResearchTask.workflow),
  ("Review", Definitions.Review.workflow),
  ("SourceTransfer", Definitions.SourceTransfer.workflow),
  ("StatementConstruction", Definitions.StatementConstruction.workflow),
  ("SystemicInvestigation", Definitions.SystemicInvestigation.workflow),
  ("WorkflowDesign", Definitions.WorkflowDesign.workflow),
  ("Writing", Definitions.Writing.workflow)]

theorem successors_admitted :
    catalog.all (fun entry => (entry.2.inputs.map Input.key).contains "supersedes") = true := by decide

end OpenMath.Generate
