import json
import sys

snippets = (
    "i stopped", "i've stopped", "i have stopped", "stopping here", "i paused", "i halted",
    "did not finish", "didn't finish", "did not do", "didn't do",
    "did not complete", "didn't complete", "i have not", "i haven't", "i've not",
    "not yet", "never got to", "not fixed", "not repaired", "not resolved",
    "left unfixed", "left unresolved", "loose end", "still open", "left open", "open item",
    "remaining work", "work remains", "still outstanding", "left to do", "unfinished",
    "flagged", "worth flagging", "i'd flag", "i would flag", "i'd fix", "i would fix",
    "needs fixing", "needs updating", "still unrun", "did not run", "didn't run",
    "nothing has run", "not tested", "not checked", "not verified",
    "remain unverified", "remains unverified", "skipped", "for later", "left for",
    "deferred", "for a fresh session", "for the next session", "in a separate pass",
    "did not chase", "didn't chase", "did not pursue", "didn't pursue",
    "left it alone", "left it in place", "left it as is", "left it untouched",
    "did not restart it", "didn't restart it",
)

output = (json.load(sys.stdin).get("last_assistant_message") or "").casefold().replace("’", "'")
if any(snippet in output for snippet in snippets):
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "Stop",
        "additionalContext": (
            "It looks like you ended your turn with work you know you should finish. "
            "Continue working until the requested task is complete. "
            "Do not stop to narrate progress or list unfinished tasks."
        ),
    }}))
