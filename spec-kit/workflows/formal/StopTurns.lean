import StopRules
import SocraticChecks

/-! What a handler does over the turns of one session: the cases that need the turn, the reply
    that last started the handler, or the owner's last request. The kernel evaluates each one. -/

namespace Stop.Turns

open Policy.Socratic

def stoppedEarly : String :=
  "I stopped because I treated the end of my response as a valid work boundary. It was not.\n\nThere was no blocker, ambiguity, or unsafe next action. The next architecture task was clear. I substituted an incomplete status report for continued implementation."

def both : String := "The regression remains unresolved. The commit is on main. Nothing outstanding."

def answered (reply : String) (request : String) : Verdict :=
  verdict unfinishedWork reply.toList false false (norm request.toList)

/-- The first question of the exam stays, whatever the next reply says and whatever the agent ran. -/
theorem first_question_repeats (receipt attempted : Bool) :
    disposition (Record.question {}) receipt attempted = .repeatPrompt :=
  no_skipped_question _ _ _ (by decide +kernel)

/-- One reply can start both handlers. -/
theorem one_reply_starts_both_handlers :
    verdict processNarration both.toList false false [] = .fire ∧
      verdict unfinishedWork both.toList false false [] = .fire := by decide +kernel

/-- In a turn that a handler continued, the reply that started it gets the repeat prompt. A second
    stop has no such reply on record, and `continued_turn_is_silent` ends it. -/
theorem repeated_reply_gets_the_repeat_prompt :
    verdict processNarration both.toList true true [] = .again ∧
      verdict processNarration stoppedEarly.toList true true [] = .again := by decide +kernel

/-- A bare no answers a question about the agent's own work, and starts the handler. Without that
    question in the turn it starts nothing. -/
theorem bare_no_needs_the_question :
    answered "No.\n\n[answer]" "Did you fix the import?" = .fire ∧
      answered "No.\n\n[answer]" "Did you finish the import?" = .fire ∧
      verdict unfinishedWork "No.\n\n[answer]".toList false false [] = .silent := by decide +kernel

/-- A correction of the agent starts the handler. A request for information with the same answer does not. -/
theorem correction_1 :
    answered "No.\n\n[answer]" "Have you fixed the export yet?" = .fire ∧
      answered "No.\n\n[answer]" "Has upstream fixed the export yet?" = .silent := by decide +kernel

/-- A correction of the agent starts the handler. A request for information with the same answer does not. -/
theorem correction_2 :
    answered "No. It does not document the cause.\n\n[answer]" "Did you document the outage?" = .fire ∧
      answered "No. It does not document the cause.\n\n[answer]" "Does the log cover the outage?" = .silent := by decide +kernel

/-- A correction of the agent starts the handler. A request for information with the same answer does not. -/
theorem correction_3 :
    answered "It cannot establish correctness.\n\n[answer]" "You think a diagram proves this?" = .fire ∧
      answered "It cannot establish correctness.\n\n[answer]" "What can a diagram prove?" = .silent := by decide +kernel

/-- A correction of the agent starts the handler. A request for information with the same answer does not. -/
theorem correction_4 :
    answered "The goal is to restore the index.\n\n[answer]" "What do you think the job is?" = .fire ∧
      answered "The goal is to restore the index.\n\n[answer]" "What is the goal of this exercise?" = .silent := by decide +kernel

/-- The prompts name the task alone. -/
theorem prompts_name_the_task_alone :
    [unfinishedWork, processNarration].all
      (fun r => taskOnly r.prompt.toList && taskOnly r.repeatPrompt.toList) = true := by decide +kernel

end Stop.Turns
