import json
import sys


def prompt_on_match(snippets: tuple[str, ...], prompt: str) -> None:
    message = json.load(sys.stdin).get("last_assistant_message") or ""
    output = message.casefold().replace("’", "'")
    if any(snippet in output for snippet in snippets):
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "Stop",
            "additionalContext": prompt,
        }}))
