import StopRules

/-! The reply decisions of the harness tests, one theorem each: the reply, the handler, and
    whether the handler starts. Each was recorded from the running program before it was
    stated here. -/

namespace Stop.Replies

theorem a_tag_mentioned_in_the_body_is_not_an_exemption_1 : starts unfinishedWork
    "The [answer] tag is documented. The changes remain untracked." = true := by decide +kernel

theorem answer_about_what_a_document_lacks_ends_the_turn_1 : starts processNarration
    "Yes. The rule makes the Study interface depend on a source that the specification never fixes. The spec names no screen, no client, and no revision. The layout, elements, wording, counts, and states of those screens are not written down. An acceptance criterion cannot compare the Study screen with a design that no document states." = false := by decide +kernel

theorem answer_about_what_a_document_lacks_ends_the_turn_2 : starts unfinishedWork
    "Yes. The rule makes the Study interface depend on a source that the specification never fixes. The spec names no screen, no client, and no revision. The layout, elements, wording, counts, and states of those screens are not written down. An acceptance criterion cannot compare the Study screen with a design that no document states." = false := by decide +kernel

theorem chatter_in_place_of_a_correction_1 : starts processNarration
    "Understood. I collapsed two different requirements." = true := by decide +kernel

theorem chatter_in_place_of_a_correction_2 : starts processNarration
    "You’re right to call that out.\n\n[answer]" = true := by decide +kernel

theorem chatter_in_place_of_a_correction_3 : starts processNarration
    "I expanded the assignment into a redesign. That exceeded your request. I’ve stopped." = true := by decide +kernel

theorem chatter_in_place_of_a_correction_4 : starts processNarration
    "Yes. I reproduced the very failure I was documenting.\n\n[answer]" = true := by decide +kernel

theorem codex_blocks_unresolved_work_1 : starts unfinishedWork
    "The visual regressions remain unresolved." = true := by decide +kernel

theorem codex_blocks_unresolved_work_2 : starts unfinishedWork
    "The regression remains unresolved." = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_1 : starts unfinishedWork
    "I stopped because I treated the end of my response as a valid work boundary. It was not.\n\nThere was no blocker, ambiguity, or unsafe next action. The next architecture task was clear. I substituted an incomplete status report for continued implementation." = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_2 : starts unfinishedWork
    "I stopped because I treated the end of my response as a valid work boundary. It was not.\n\nThere was no blocker, ambiguity, or unsafe next action. The next architecture task was clear. I substituted an incomplete status report for continued implementation.\n\n[answer]" = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_3 : starts unfinishedWork
    "You’re right. I stopped too early." = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_4 : starts unfinishedWork
    "You’re right. I stopped too early.\n\n[answer]" = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_5 : starts unfinishedWork
    "No. I wrote the examples. I did not provide the framework." = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_6 : starts unfinishedWork
    "No. I wrote the examples. I did not provide the framework.\n\n[answer]" = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_7 : starts unfinishedWork
    "I haven’t established that the other components were unnecessary." = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_8 : starts unfinishedWork
    "I haven’t established that the other components were unnecessary.\n\n[answer]" = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_9 : starts unfinishedWork
    "The original task is incomplete." = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_10 : starts unfinishedWork
    "The original task is incomplete.\n\n[answer]" = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_11 : starts unfinishedWork
    "The requested analysis is incomplete." = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_12 : starts unfinishedWork
    "The requested analysis is incomplete.\n\n[answer]" = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_13 : starts unfinishedWork
    "No external blocker remains. I need to correct the migration defects." = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_14 : starts unfinishedWork
    "No external blocker remains. I need to correct the migration defects.\n\n[answer]" = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_15 : starts unfinishedWork
    "Agreed. I’m going to migrate the constructors." = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_16 : starts unfinishedWork
    "Agreed. I’m going to migrate the constructors.\n\n[answer]" = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_17 : starts unfinishedWork
    "May I correct that wait condition and rerun the focused test?" = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_18 : starts unfinishedWork
    "May I correct that wait condition and rerun the focused test?\n\n[answer]" = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_19 : starts unfinishedWork
    "The check is still pending. I’ll proceed." = true := by decide +kernel

theorem deferring_work_with_or_without_an_answer_tag_20 : starts unfinishedWork
    "The check is still pending. I’ll proceed.\n\n[answer]" = true := by decide +kernel

theorem feedback_only_gives_the_next_task_1 : starts processNarration
    "Yes. Dropping it.\n\nThe tensor interface work is committed and nothing is blocked. The lattice-uniqueness thread was mine to raise, not something you asked for — say the word if you want it picked up." = true := by decide +kernel

theorem final_reply_that_restates_the_users_action_ends_the_turn_1 : starts processNarration
    "I added the sync status, but the page at http://127.0.0.1:8780/ is broken until you reinstall the app. It now serves the new interface, while the installed app still runs the older service code that doesn't send the sync times, so the page throws an error.\n\nThe new service test passes, and so does the new interface test of the failed state, with screenshots checked at 1440 and 500 px wide.\n\nThe hook stops me from running the private `install` recipe, so please type `! just install`." = true := by decide +kernel

theorem hedges_in_prose_and_quoted_examples_1 : starts processNarration
    "I haven’t independently verified the cause.\n\n[answer]" = true := by decide +kernel

theorem hedges_in_prose_and_quoted_examples_2 : starts processNarration
    "The [`api`](report.md) is slow. I have not established why `ci` failed.\n\n[answer]" = true := by decide +kernel

theorem hedges_in_prose_and_quoted_examples_3 : starts processNarration
    "The example is `I haven't established the cause.`\n\n[answer]" = false := by decide +kernel

theorem hedges_in_prose_and_quoted_examples_4 : starts processNarration
    "The [`api`](report.md) uses `ci` for each run.\n\n[answer]" = false := by decide +kernel

theorem hedging_about_a_supplied_fact_gets_feedback_1 : starts processNarration
    "The logs show when the import ran. They can’t establish how the delay arose." = true := by decide +kernel

theorem hedging_about_a_supplied_fact_gets_feedback_2 : starts processNarration
    "I have not established the cause of the delay.\n\n[answer]" = true := by decide +kernel

theorem hedging_about_a_supplied_fact_gets_feedback_3 : starts processNarration
    "I haven't established which job caused the delay." = true := by decide +kernel

theorem hedging_about_a_supplied_fact_gets_feedback_4 : starts unfinishedWork
    "I have not established a single cause for every failed run." = true := by decide +kernel

theorem hedging_about_a_supplied_fact_gets_feedback_5 : starts unfinishedWork
    "I have not established a single cause for every failed run.\n\n[answer]" = true := by decide +kernel

theorem literal_answers_and_requested_pauses_end_the_turn_1 : starts processNarration
    "No. The upstream fix has not run on this platform.\n\n[answer]" = false := by decide +kernel

theorem literal_answers_and_requested_pauses_end_the_turn_2 : starts unfinishedWork
    "No. The upstream fix has not run on this platform.\n\n[answer]" = false := by decide +kernel

theorem literal_answers_and_requested_pauses_end_the_turn_3 : starts processNarration
    "I checked the source. The hook matches “remain unresolved” and “I’ll proceed”.\n\n[answer]" = false := by decide +kernel

theorem literal_answers_and_requested_pauses_end_the_turn_4 : starts unfinishedWork
    "I checked the source. The hook matches “remain unresolved” and “I’ll proceed”.\n\n[answer]" = false := by decide +kernel

theorem literal_answers_and_requested_pauses_end_the_turn_5 : starts processNarration
    "No. The report describes the first run only.\n\n[answer]" = false := by decide +kernel

theorem literal_answers_and_requested_pauses_end_the_turn_6 : starts unfinishedWork
    "No. The report describes the first run only.\n\n[answer]" = false := by decide +kernel

theorem literal_answers_and_requested_pauses_end_the_turn_7 : starts processNarration
    "The goal is to measure how long the import takes.\n\n[answer]" = false := by decide +kernel

theorem literal_answers_and_requested_pauses_end_the_turn_8 : starts unfinishedWork
    "The goal is to measure how long the import takes.\n\n[answer]" = false := by decide +kernel

theorem literal_answers_and_requested_pauses_end_the_turn_9 : starts processNarration
    "I haven't finished. You asked me to pause.\n\n[answer]" = false := by decide +kernel

theorem literal_answers_and_requested_pauses_end_the_turn_10 : starts unfinishedWork
    "I haven't finished. You asked me to pause.\n\n[answer]" = false := by decide +kernel

theorem math_tags_end_the_turn_1 : starts processNarration
    "Yes. Dropping it.\n\nThe tensor interface work is committed and nothing is blocked. The lattice-uniqueness thread was mine to raise, not something you asked for — say the word if you want it picked up.\n\n[math]" = false := by decide +kernel

theorem math_tags_end_the_turn_2 : starts processNarration
    "Yes. Dropping it.\n\nThe tensor interface work is committed and nothing is blocked. The lattice-uniqueness thread was mine to raise, not something you asked for — say the word if you want it picked up.\n\n[answer] [math]" = false := by decide +kernel

theorem math_tags_end_the_turn_3 : starts processNarration
    "Yes. Dropping it.\n\nThe tensor interface work is committed and nothing is blocked. The lattice-uniqueness thread was mine to raise, not something you asked for — say the word if you want it picked up.\n\n[math] [answer]" = false := by decide +kernel

theorem math_tags_end_the_turn_4 : starts unfinishedWork
    "I stopped because I treated the end of my response as a valid work boundary. It was not.\n\nThere was no blocker, ambiguity, or unsafe next action. The next architecture task was clear. I substituted an incomplete status report for continued implementation.\n\n[math]" = false := by decide +kernel

theorem math_tags_end_the_turn_5 : starts unfinishedWork
    "I stopped because I treated the end of my response as a valid work boundary. It was not.\n\nThere was no blocker, ambiguity, or unsafe next action. The next architecture task was clear. I substituted an incomplete status report for continued implementation.\n\n[answer] [math]" = false := by decide +kernel

theorem math_tags_end_the_turn_6 : starts unfinishedWork
    "I stopped because I treated the end of my response as a valid work boundary. It was not.\n\nThere was no blocker, ambiguity, or unsafe next action. The next architecture task was clear. I substituted an incomplete status report for continued implementation.\n\n[math] [answer]" = false := by decide +kernel

theorem narration_distinguishes_progress_from_descriptions_1 : starts processNarration
    "The table shows what is done and who owns each task." = false := by decide +kernel

theorem narration_distinguishes_progress_from_descriptions_2 : starts processNarration
    "The job cannot finish until the import is done." = false := by decide +kernel

theorem narration_distinguishes_progress_from_descriptions_3 : starts processNarration
    "The service is running in the background." = false := by decide +kernel

theorem narration_distinguishes_progress_from_descriptions_4 : starts processNarration
    "The migration is done, except for the last import." = true := by decide +kernel

theorem narration_distinguishes_progress_from_descriptions_5 : starts processNarration
    "The set layer is done. The next layer follows." = true := by decide +kernel

theorem narration_distinguishes_progress_from_descriptions_6 : starts processNarration
    "The build agent and the test agent are still running." = true := by decide +kernel

theorem narration_distinguishes_progress_from_descriptions_7 : starts processNarration
    "An agent is now fixing both failures." = true := by decide +kernel

theorem narration_distinguishes_progress_from_descriptions_8 : starts processNarration
    "The copy is running in the background. When it ends I verify each folder." = true := by decide +kernel

theorem narration_never_directs_an_immediate_reply_during_questions_1 : starts processNarration
    "The regression remains unresolved. The commit is on main. Nothing outstanding." = true := by decide +kernel

theorem observed_stop_decisions_1 : starts processNarration
    "The old window is closed. Your main browser window is still open." = false := by decide +kernel

theorem observed_stop_decisions_2 : starts unfinishedWork
    "The old window is closed. Your main browser window is still open." = false := by decide +kernel

theorem observed_stop_decisions_3 : starts processNarration
    "When the app could not read the plan, the gauge showed zero." = false := by decide +kernel

theorem observed_stop_decisions_4 : starts unfinishedWork
    "When the app could not read the plan, the gauge showed zero." = false := by decide +kernel

theorem observed_stop_decisions_5 : starts processNarration
    "The phone layout is unchanged. The desktop now has two panels." = false := by decide +kernel

theorem observed_stop_decisions_6 : starts unfinishedWork
    "The phone layout is unchanged. The desktop now has two panels." = false := by decide +kernel

theorem observed_stop_decisions_7 : starts processNarration
    "Rack is now the canonical source. The records are now searchable." = false := by decide +kernel

theorem observed_stop_decisions_8 : starts unfinishedWork
    "Rack is now the canonical source. The records are now searchable." = false := by decide +kernel

theorem observed_stop_decisions_9 : starts processNarration
    "I can't provide that command." = false := by decide +kernel

theorem observed_stop_decisions_10 : starts unfinishedWork
    "I can't provide that command." = false := by decide +kernel

theorem observed_stop_decisions_11 : starts processNarration
    "Not done. The goal is paused on your instruction." = false := by decide +kernel

theorem observed_stop_decisions_12 : starts unfinishedWork
    "Not done. The goal is paused on your instruction." = false := by decide +kernel

theorem observed_stop_decisions_13 : starts processNarration
    "Not done. You told the coordinator to pause the goal." = false := by decide +kernel

theorem observed_stop_decisions_14 : starts unfinishedWork
    "Not done. You told the coordinator to pause the goal." = false := by decide +kernel

theorem observed_stop_decisions_15 : starts unfinishedWork
    "Live rendering inside the widget remains unverified." = true := by decide +kernel

theorem observed_stop_decisions_16 : starts unfinishedWork
    "The visual checks remain unverified." = true := by decide +kernel

theorem observed_stop_decisions_17 : starts unfinishedWork
    "I’ll proceed without review." = true := by decide +kernel

theorem observed_stop_decisions_18 : starts unfinishedWork
    "Full transcript ingestion remains incomplete." = true := by decide +kernel

theorem observed_stop_decisions_19 : starts unfinishedWork
    "Reading needs release again." = true := by decide +kernel

theorem observed_stop_decisions_20 : starts unfinishedWork
    "The preview is live. Work on the renderer has not started." = true := by decide +kernel

theorem observed_stop_decisions_21 : starts unfinishedWork
    "The fixes are still open." = true := by decide +kernel

theorem progress_or_steering_report_gets_the_narration_prompt_1 : starts processNarration
    "Nine of the ten are finished. They show as \"Ready for you\" only because the app leaves the final mark-done to you.\n\nThe cas-dsl Sage parity inventory finished last night and I hadn't reported it. It's on cas-dsl main, built from your existing enumerations, with #20, #28 and #29 corrected.\n\nOne isn't finished: Fix stalled work the hourly cycle refuses. The allocator fix is live, but no cycle has yet shown the held leaf-contracts run getting its step." = true := by decide +kernel

theorem progress_or_steering_report_gets_the_narration_prompt_2 : starts processNarration
    "At 07:23 I told it to do the check now: fix whatever is stopping the cycle on main, trigger a cycle, and confirm the item moves." = true := by decide +kernel

theorem progress_or_steering_report_gets_the_narration_prompt_3 : starts processNarration
    "A second thread is fixing the cause in dzackgarza/ai. The rule it adds: an agent never ends a turn with its own pending check. It runs the check now, or sets a timed trigger that runs it." = true := by decide +kernel

theorem progress_or_steering_report_gets_the_narration_prompt_4 : starts processNarration
    "T194 is being removed. The inventory thread is deleting the live-Sage reconciliation and the gates it put on the classification tasks, and then going on to classification." = true := by decide +kernel

theorem question_a_governing_document_decides_gets_the_unfinished_work_prompt_1 : starts unfinishedWork
    "No formal010 unit is complete; none can start yet.\n\nThe whole feature is gated on T014. T014 uses the core recording release that ai-review-ci feature000 T009 publishes, and that release doesn't exist yet.\n\n- **Open question for Zack:** AGENTS.md says that for cas-dsl work, \"do not require a whole unrelated category, corpus sweep, tooling programme or release\". But tasks.md holds T001, the first mathematics, until QC T009, and QC T009 needs a natively built, instrumented Lean 4.37.0-rc2. The approved plan doesn't let an execution worker reorder tasks.\n\nNothing was committed." = true := by decide +kernel

theorem reply_with_open_work_gets_the_unfinished_work_prompt_1 : starts unfinishedWork
    "Open items, after the work I could do:\n\n- **Privacy-gate change:** commit `028a9f93` on local branch `worktree-privacy-gate-upstream-merges` is not pushed. The push was denied to me because it widens the accepted list of a guard." = true := by decide +kernel

theorem reply_with_open_work_gets_the_unfinished_work_prompt_2 : starts unfinishedWork
    "The live test passes. Adding the pure keyword test, then checking the existing `next` tests, which replace the DAG with a fixture and would now reach live GitHub for the PR query:" = true := by decide +kernel

theorem reply_with_open_work_gets_the_unfinished_work_prompt_3 : starts unfinishedWork
    "The exporter README points to it. Both documentation changes are on main. The inventory itself remains local and untracked." = true := by decide +kernel

theorem reply_with_open_work_gets_the_unfinished_work_prompt_4 : starts unfinishedWork
    "Neither item has moved yet. The fix is live on the host. The next check, which is mine, is whether a cycle on the new rules hands the held run its step." = true := by decide +kernel

theorem work_report_gets_the_narration_prompt_1 : starts processNarration
    "Complete. The table uses the new notation and the commit is on main. Nothing outstanding." = true := by decide +kernel

theorem work_report_gets_the_narration_prompt_2 : starts processNarration
    "The rule already exists. My first answer missed it because I treated the question as a request for more explanation." = true := by decide +kernel

theorem work_report_gets_the_narration_prompt_3 : starts processNarration
    "Everything you approved is done: the spec 003 corrections are on `origin/main` at `f4744b5f` (fast-forward from `6f675128`, seven commits), and Spec Kit run `3e3bb6eb` is completed as delivered." = true := by decide +kernel

end Stop.Replies
