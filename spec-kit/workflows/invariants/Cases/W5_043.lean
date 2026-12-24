import Orchestrator

/-!
W5-043: only the provider's answer for a busy chat counts as skipped. A refusal of the check before the command has its
own status, and each other status leaves open whether the message went out.
-/

open OpenMath

#guard Orchestrator.unsent.lookup "3" == some "skipped"
#guard Orchestrator.unsent.lookup "75" == some "refused"
#guard ["1", "4", "5", "124", "125", ""].all fun status => (Orchestrator.unsent.lookup status).isNone
