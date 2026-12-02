import json
import sys


def prompt_on_match(snippets: tuple[str, ...], prompt: str) -> None:
    message = json.load(sys.stdin).get("last_assistant_message") or ""
    output = message.casefold().replace("’", "'")
    if not any(snippet in output for snippet in snippets):
        return
    if "--codex" in sys.argv[1:]:
        print(json.dumps({"decision": "block", "reason": prompt}))
    else:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "Stop",
            "additionalContext": prompt,
        }}))
