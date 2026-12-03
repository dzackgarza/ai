import json
import sys
from pathlib import Path


def prompt_on_match(rules_file: str) -> None:
    rules = json.loads(Path(__file__).with_name(rules_file).read_text(encoding="utf-8"))
    stop = json.load(sys.stdin)
    if stop.get("stop_hook_active"):
        return
    message = stop.get("last_assistant_message") or ""
    output = message.casefold().replace("’", "'")
    if "[math]" in output or not any(snippet in output for snippet in rules["snippets"]):
        return
    prompt = rules["prompt"]
    if "--codex" in sys.argv[1:]:
        print(json.dumps({"decision": "block", "reason": prompt}))
    else:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "Stop",
            "additionalContext": prompt,
        }}))
