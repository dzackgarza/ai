import SpeckitBase
import Successor

/-!
W6-002: a run that ended at one of these halts goes to a successor at once. A second attempt repeats the halt.
-/

open OpenMath

private def after (halt : String) : Successor.Path :=
  Successor.path { status := "failed", exhaustion := Speckit.exhaustionSteps.contains halt, resumes := 0, handed := 0, blocked := none }

#guard ["coordination-not-complete", "session-still-running-failure", "hourly-delivery-not-complete",
  "statement-not-accepted", "mathematical-delivery-not-complete", "investigation-not-complete-failure"].all
    fun halt => after halt == .supersede
#guard after "git-push-execute" == .resume
