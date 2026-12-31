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
  verdict unfinishedWork reply.toList false false request.toList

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

def narrated (reply request : String) : Verdict :=
  verdict processNarration reply.toList false false request.toList

/-- Session 20050, message 1215, its first paragraph and one later line. A report of landed changes
    under the answer tag. The hook stayed silent. -/
def reply_20050_1215 : String :=
  "No, one reviewer question was not enough, and I had not researched it. I have now read the public planning and review skills and rebuilt both sides: the author must state the product before any screen, and every reviewer must judge the whole before its parts. It is live on the laptop and rack as `ai` `8ee815df`, but no real run or review has used it yet, so nothing is shown about behaviour.\n\n- **Checks:** Lean build, the workflow definitions check and the push check passed.\n\n[answer]"

/-- The same reply with a word in the place of the name of the commit. -/
def reply_20050_1215_unnamed : String :=
  "No, one reviewer question was not enough, and I had not researched it. I have now read the public planning and review skills and rebuilt both sides: the author must state the product before any screen, and every reviewer must judge the whole before its parts. It is live on the laptop and rack as `ai` `main`, but no real run or review has used it yet, so nothing is shown about behaviour.\n\n- **Checks:** Lean build, the workflow definitions check and the push check passed.\n\n[answer]"

/-- The name of a commit in a reply starts the handler, with the answer tag too: the owner seldom needs it,
    and a reply that carries one mostly reports the agent's own work. A request for a commit makes the
    name a part of the answer, and a quoted line says what another said. -/
theorem commit_name_starts_the_handler :
    narrated reply_20050_1215 "x" = .fire ∧
      narrated "> Where is it?\nIt is in 8ee815df.\n\n[answer]" "Where is it?" = .fire ∧
      narrated "> Where is it?\nIt is on main.\n\n[answer]" "Where is it?" = .silent ∧
      narrated "> Which commit holds the change?\nIt is 8ee815df.\n\n[answer]" "Which commit holds the change?" = .silent ∧
      narrated "The log says this.\n> merged 8ee815df" "x" = .silent := by decide +kernel

/-- The tag makes a reply an answer only when the reply restates a question of the owner's last request.
    Session 20050, message 1215 began with No after a message that asked nothing, and the tag kept the
    ordinary phrases from it. The same words under a restated question of the request are an answer. A
    question that the request does not hold, and a statement of the request with a question mark put
    to it, restate nothing. -/
theorem tag_needs_the_question :
    narrated "No. The list is sorted and pushed.\n\n[answer]" "All of it must be Lean. No Python." = .fire ∧
      narrated "> Is the old path still used?\nNo. The list is sorted and pushed.\n\n[answer]"
        "I'm confused. Is the old path still used? I thought it was gone." = .silent ∧
      narrated "> Is the new path used?\nNo. The list is sorted and pushed.\n\n[answer]"
        "I'm confused. Is the old path still used? I thought it was gone." = .fire ∧
      narrated "> No Python?\nNo. The list is sorted and pushed.\n\n[answer]" "All of it must be Lean. No Python." = .fire ∧
      narrated reply_20050_1215_unnamed "x" = .fire := by decide +kernel

/-- A heading or a bold opening that names a report starts the handler, in an answer too. The same words
    inside a sentence do not. -/
theorem report_labels_start_the_handler :
    narrated "> Is it done?\nYes.\n\n## What changed\n\nThe list is sorted.\n\n[answer]" "Is it done?" = .fire ∧
      narrated "> Is it done?\nYes.\n\n- **Still open:** the second list.\n\n[answer]" "Is it done?" = .fire ∧
      narrated "> Is it done?\nYes. The list is sorted and nothing else changed.\n\n[answer]" "Is it done?" = .silent := by
  decide +kernel

/-- A word of letters alone, a number, a version and a short word name no commit. -/
theorem commit_names :
    ["8ee815df", "4154b9ff0c1d2e3f4a5b6c7d8e9f0a1b2c3d4e5f"].all (fun w => namesCommit w.toList) = true ∧
      ["deadbeef", "20261231", "v4.38.0", "ab12cd", "Decade19", "1c3daa48x"].all (fun w => !namesCommit w.toList) = true := by
  decide +kernel

/-- The prompts name the task alone. -/
theorem prompts_name_the_task_alone :
    [unfinishedWork, processNarration].all
      (fun r => taskOnly r.prompt.toList && taskOnly r.repeatPrompt.toList) = true := by decide +kernel

end Stop.Turns
