from stop_feedback import prompt_on_match

prompt_on_match(
    (
        "landed this turn", "done this session", "rows completed this session",
        "done since your question", "what i changed", "what i restored", "last fixes",
        "other edits", "parallel tracks landed", "coordinated surfaces",
        "committed across both repos", "both repositories are clean and pushed",
        "the result i care about most", "that is the right direction",
        "genuinely small and self-contained", "one genuine gap found and closed",
        "fault in the first run", "one thing i broke and fixed",
        "one correction to what i told you earlier", "what you caught, in order",
        "here is an honest accounting", "one thing worth surfacing", "one thing worth knowing",
        "two things to note", "one distinction worth keeping", "two side effects",
        "two scope decisions i made", "the other gates", "passed on the last head",
        "gates green", "the plan state is pushed back", "the open items of my last report",
        "the scratch files are in the trash",
    ),
    "Review the original request. Finish the work it calls for, including loose ends you "
    "can resolve yourself or with a subagent. Put implementation history in Git commit "
    "messages and durable lessons in agent memory or repository docs. "
    "For a genuine bug or feature request too far outside the task to address, file a "
    "GitHub issue in the current repository only if it is the user's own repository or fork. "
    "Never file upstream or in someone else's repository. "
    "Keep the final reply to a concise completion status. Identify any intended work "
    "that genuinely could not be completed and any actual loose ends. Keep newly "
    "discovered tasks out of that accounting. Add other details only if the user needs "
    "them and cannot get them from Git history, docs, memory, or issues.",
)
