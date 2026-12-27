import json
import re
import sys
import tempfile
from pathlib import Path


def normalized(text: str) -> str:
    words = re.findall(r"[a-z']+", text.casefold().replace("’", "'"))
    return f" {' '.join(words)} "


def continue_turn(prompt: str) -> None:
    if "--codex" in sys.argv[1:]:
        print(json.dumps({"decision": "block", "reason": prompt}))
    else:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "Stop",
            "additionalContext": prompt,
        }}))


def prompt_on_match(rules_file: str) -> None:
    rules = json.loads(Path(__file__).with_name(rules_file).read_text(encoding="utf-8"))
    stop = json.load(sys.stdin)
    message = stop.get("last_assistant_message") or ""
    output = normalized(message)
    if any(phrase in output for phrase in (
        " paused on your instruction ",
        " paused at your request ",
        " you told me to pause ",
        " you told the coordinator to pause ",
        " you asked the coordinator to pause ",
        " you asked me to pause ",
    )):
        return
    matched_reply = Path(tempfile.gettempdir()) / f"stop-feedback-{stop['session_id']}.txt"
    if stop.get("stop_hook_active"):
        if "repeat_prompt" in rules and matched_reply.exists():
            earlier = matched_reply.read_text(encoding="utf-8")
            matched_reply.unlink()
            if message == earlier:
                continue_turn(rules["repeat_prompt"])
        return
    tagged = any(tag in message.casefold() for tag in ("[math]", "[answer]"))
    if tagged or not any(snippet in output for snippet in rules["snippets"]):
        return
    matched_reply.write_text(message, encoding="utf-8")
    continue_turn(rules["prompt"])
