import json
import sys
from pathlib import Path


def prompt_on_match(rules_file: str) -> None:
    rules = json.loads(Path(__file__).with_name(rules_file).read_text(encoding="utf-8"))
    message = json.load(sys.stdin).get("last_assistant_message") or ""
    output = message.casefold().replace("’", "'")
    if not any(snippet in output for snippet in rules["snippets"]):
        return
    final_reply = Path(__file__).with_name("final-reply.txt").read_text(encoding="utf-8")
    prompt = rules["prompt"] + "\n\n" + final_reply
    if "--codex" in sys.argv[1:]:
        print(json.dumps({"decision": "block", "reason": prompt}))
    else:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "Stop",
            "additionalContext": prompt,
        }}))
